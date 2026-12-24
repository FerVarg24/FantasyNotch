import Foundation
import Testing

@testable import SleeperKit
@testable import SleeperKitMocks

/// El poller con una fuente cualquiera: qué hace con cada resultado de `ScoreSource` y cómo se para (ADR 0008).
/// El comportamiento con Sleeper lo cubre `MatchupPollerTests`, que no cambia.
@Suite("MatchupPoller con ScoreSource", .timeLimit(.minutes(1)))
struct ScoreSourcePollerTests {
    struct Harness {
        let clock = FakeClock()
        let source: FakeScoreSource
        let window: FakeGameWindow
        let poller: MatchupPoller
        let origin: Date

        init(
            mode: PollingMode = .live,
            teamStates: [String: TeamPlayState] = [:],
            prepare: @escaping FakeScoreSource.Prepare = { _ in .ready(week: 7) },
            fetch: @escaping FakeScoreSource.Fetch
        ) {
            source = FakeScoreSource(clock: clock, prepare: prepare, fetch: fetch)
            window = FakeGameWindow(mode, teamStates: teamStates)
            origin = clock.now()
            poller = MatchupPoller(source: source, gameWindow: window, clock: clock)
        }

        func tick(_ seconds: TimeInterval) async {
            clock.advance(by: seconds)
            await clock.untilSleeping()
        }

        func startAndSettle() async {
            await poller.start()
            await clock.untilSleeping()
        }

        /// Horas de reloj y todos los empujones que no deben levantar una parada.
        func expectNoMoreCalls(after calls: Int) async throws {
            await poller.refreshNow()
            clock.advance(by: 7200)
            try await Task.sleep(for: .milliseconds(50))
            #expect(source.fetchCalls == calls)
            #expect(clock.sleeperCount == 0, "parado no queda ninguna espera pendiente")
        }
    }

    // MARK: - Parada

    @Test("halted: publica la parada y no vuelve a llamar a la fuente aunque avance el reloj",
        arguments: [ScoreHaltReason.sessionRejected, .unrecognizedResponse])
    func haltPublishesAndStopsCalling(reason: ScoreHaltReason) async throws {
        let h = Harness { _ in .halted(reason) }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(reason))
        try await h.expectNoMoreCalls(after: 1)
        #expect(h.source.prepareCalls == 1)
        await h.poller.stop()
    }

    @Test("halted en prepare(): se para sin consultar la ventana ni el marcador")
    func haltWhilePreparing() async throws {
        let h = Harness(prepare: { _ in .halted(.sessionRejected) }, fetch: { _ in .snapshot(.previewLive) })
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(.sessionRejected))
        try await h.expectNoMoreCalls(after: 0)
        #expect(h.source.prepareCalls == 1)
        #expect(h.window.callCount == 0)
        await h.poller.stop()
    }

    @Test("Al parar se reemite el último marcador como desactualizado")
    func haltMarksLastSnapshotStale() async {
        let h = Harness { $0 == 1 ? .snapshot(.previewLive) : .halted(.unrecognizedResponse) }
        var snapshots = h.poller.snapshots.makeAsyncIterator()
        await h.startAndSettle()
        let good = await snapshots.next()
        #expect(good?.isStale == false)
        h.clock.advance(by: 60)
        let stale = await snapshots.next()
        #expect(stale?.isStale == true)
        #expect(stale?.fetchedAt == good?.fetchedAt)
        #expect(stale?.me == good?.me)
        await h.poller.stop()
    }

    @Test("resume(afterHalt: true) levanta la parada: publica polling y consulta de nuevo, con el mínimo de 60 s")
    func resumeLiftsHalt() async {
        let h = Harness { $0 == 1 ? .halted(.sessionRejected) : .snapshot(.previewLive) }
        var statuses = h.poller.statuses.makeAsyncIterator()
        var snapshots = h.poller.snapshots.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(.sessionRejected))

        h.clock.advance(by: 10)
        await h.poller.resume(afterHalt: true)
        #expect(await statuses.next() == .polling)
        await h.clock.untilSleeping()
        #expect(h.source.fetchCalls == 1, "a 10 s de la última consulta todavía no toca")
        await h.tick(50)
        #expect(h.source.fetchGaps(since: h.origin) == [0, 60])
        #expect(await snapshots.next()?.isStale == false)
        await h.tick(60)
        #expect(h.source.fetchCalls == 3, "vuelve a su cadencia")
        await h.poller.stop()
    }

    @Test("Dormir y despertar el Mac no levanta la parada, aunque pause() y resume() lleguen desordenados")
    func pauseAndResumeKeepHalt() async throws {
        let h = Harness { _ in .halted(.sessionRejected) }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(.sessionRejected))
        for _ in 0..<3 {
            await h.poller.pause()
            h.clock.advance(by: 3600)
            await h.poller.resume()
            await h.poller.resume()
        }
        try await h.expectNoMoreCalls(after: 1)
        await h.poller.stop()
        #expect(await statuses.next() == nil, "tampoco publica polling")
    }

    @Test("Levantar la parada en pausa no consulta hasta que termina la pausa")
    func liftHaltWhilePaused() async throws {
        let h = Harness { $0 == 1 ? .halted(.sessionRejected) : .snapshot(.previewLive) }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(.sessionRejected))
        await h.poller.pause()
        await h.poller.resume(afterHalt: true)
        #expect(await statuses.next() == .polling)
        try await h.expectNoMoreCalls(after: 1)

        await h.poller.resume()
        await h.clock.untilSleeping()
        #expect(h.source.fetchCalls == 2)
        await h.poller.stop()
    }

    @Test("resume(afterHalt: true) sin parada se comporta como resume() y no publica nada")
    func liftWithoutHaltIsPlainResume() async {
        let h = Harness(mode: .gameDay) { _ in .snapshot(.previewLive) }
        await h.startAndSettle()
        await h.poller.resume(afterHalt: true)
        #expect(h.source.fetchCalls == 1, "en marcha no hace nada")
        await h.poller.pause()
        h.clock.advance(by: 60)
        await h.poller.resume(afterHalt: true)
        await h.clock.untilSleeping()
        #expect(h.source.fetchCalls == 2)
        await h.poller.stop()
        var statuses = h.poller.statuses.makeAsyncIterator()
        #expect(await statuses.next() == nil)
    }

    @Test("Fallos anteriores a la parada no dejan backoff al reanudar")
    func haltClearsBackoff() async {
        let h = Harness {
            switch $0 {
            case 1, 2: throw serverError
            case 3: return .halted(.sessionRejected)
            case 4: throw serverError
            default: return .snapshot(.previewLive)
            }
        }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.startAndSettle()
        await h.tick(120)
        h.clock.advance(by: 240)
        #expect(await statuses.next() == .halted(.sessionRejected))
        h.clock.advance(by: 60)
        await h.poller.resume(afterHalt: true)
        await h.clock.untilSleeping()
        await h.tick(120)
        #expect(h.source.fetchGaps(since: h.origin) == [0, 120, 240, 60, 120], "un fallo tras reanudar es el primero")
        await h.poller.stop()
    }

    // MARK: - Resultados tardíos de un ciclo solapado (pause() + resume() con una consulta en vuelo)

    /// Deja la consulta 1 en vuelo y para el poller con la 2. Devuelve el arnés con la parada ya publicada.
    private func haltWithLateFetch(
        _ gate: Gate, late: @escaping @Sendable () throws -> ScoreFetchOutcome
    ) async -> Harness {
        let h = Harness { index in
            switch index {
            case 1:
                await gate.passThrough()
                return try late()
            case 2: return .halted(.sessionRejected)
            default: return .snapshot(.previewLive)
            }
        }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        await gate.waitUntilEntered()
        await h.poller.pause()
        h.clock.advance(by: 60)
        await h.poller.resume()
        #expect(await statuses.next() == .halted(.sessionRejected))
        return h
    }

    @Test("Una parada que llega ya en pausa no publica nada; al despertar se consulta una vez y se para")
    func haltArrivingWhilePaused() async throws {
        let gate = Gate()
        let h = Harness { index in
            if index == 1 { await gate.passThrough() }
            return .halted(.sessionRejected)
        }
        var statuses = h.poller.statuses.makeAsyncIterator()
        await h.poller.start()
        await gate.waitUntilEntered()
        await h.poller.pause()
        await gate.release()
        try await h.expectNoMoreCalls(after: 1)
        await h.poller.resume()
        #expect(await statuses.next() == .halted(.sessionRejected))
        try await h.expectNoMoreCalls(after: 2)
        await h.poller.stop()
    }

    @Test("Un marcador tardío no se publica como fresco con el poller parado")
    func lateSnapshotIsIgnoredWhileHalted() async throws {
        let gate = Gate()
        let h = await haltWithLateFetch(gate) { .snapshot(.previewLive) }
        await gate.release()
        try await h.expectNoMoreCalls(after: 2)
        await h.poller.stop()
        var snapshots = h.poller.snapshots.makeAsyncIterator()
        #expect(await snapshots.next() == nil)
    }

    @Test("Una parada tardía de la sesión vieja no para el poller ya reanudado")
    func lateHaltDoesNotStopTheRenewedLoop() async throws {
        let gate = Gate()
        let h = await haltWithLateFetch(gate) { .halted(.sessionRejected) }
        h.clock.advance(by: 60)
        await h.poller.resume(afterHalt: true)
        await h.clock.untilSleeping()
        await gate.release()
        try await Task.sleep(for: .milliseconds(50))
        // Si el bucle estuviera parado, `tick` esperaría para siempre: primero se comprueba que sigue dormido.
        try #require(h.clock.sleeperCount == 1)
        await h.tick(60)
        #expect(h.source.fetchCalls == 4, "sigue a su cadencia")
        await h.poller.stop()
    }

    @Test("stop() con el poller parado termina los dos streams")
    func stopWhileHaltedFinishesStreams() async {
        let h = Harness { _ in .halted(.sessionRejected) }
        var statuses = h.poller.statuses.makeAsyncIterator()
        var snapshots = h.poller.snapshots.makeAsyncIterator()
        await h.poller.start()
        #expect(await statuses.next() == .halted(.sessionRejected))
        await h.poller.stop()
        #expect(await statuses.next() == nil)
        #expect(await snapshots.next() == nil)
    }

    // MARK: - Errores transitorios

    @Test("Un error transitorio aplica el backoff de siempre y no para el poller")
    func transientErrorBacksOff() async {
        let h = Harness { _ in throw serverError }
        await h.startAndSettle()
        for delay: TimeInterval in [120, 240, 300, 300] { await h.tick(delay) }
        #expect(h.source.fetchGaps(since: h.origin) == [0, 120, 240, 300, 300])
        await h.poller.stop()
        var statuses = h.poller.statuses.makeAsyncIterator()
        #expect(await statuses.next() == nil, "ningún error transitorio publica un estado")
    }

    @Test("Un error en prepare() aplica el mismo backoff sin consultar la ventana ni el marcador")
    func transientErrorWhilePreparing() async {
        let h = Harness(
            prepare: { if $0 == 1 { throw serverError } else { return .ready(week: 7) } },
            fetch: { _ in .snapshot(.previewLive) })
        await h.startAndSettle()
        #expect(h.window.callCount == 0)
        #expect(h.source.fetchCalls == 0)
        // Sin ventana consultada el modo es el inicial, `.gameDay`: 300 s.
        await h.tick(300)
        #expect(h.source.fetchGaps(since: h.origin) == [300])
        await h.poller.stop()
    }

    // MARK: - Semana sin matchup y datos del ciclo

    @Test("noMatchup no emite nada, no cuenta como fallo y sigue a su cadencia")
    func noMatchupIsNotAFailure() async {
        let h = Harness { _ in .noMatchup(week: 7) }
        await h.startAndSettle()
        await h.tick(60)
        await h.tick(60)
        #expect(h.source.fetchGaps(since: h.origin) == [0, 60, 60])
        await h.poller.stop()
        var snapshots = h.poller.snapshots.makeAsyncIterator()
        var statuses = h.poller.statuses.makeAsyncIterator()
        #expect(await snapshots.next() == nil)
        #expect(await statuses.next() == nil)
    }

    @Test("fetch recibe la semana de prepare() y los estados de equipo de la ventana")
    func fetchReceivesWeekAndTeamStates() async {
        let h = Harness(teamStates: ["KC": .inProgress]) { _ in .snapshot(.previewLive) }
        await h.startAndSettle()
        #expect(h.source.lastWeek == 7)
        #expect(h.source.lastTeamStates == ["KC": .inProgress])
        await h.poller.stop()
    }
}

/// Fuente controlable: cuenta llamadas y anota el instante de cada `fetch`.
final class FakeScoreSource: ScoreSource, @unchecked Sendable {
    typealias Prepare = @Sendable (_ callIndex: Int) async throws -> ScorePreparation
    typealias Fetch = @Sendable (_ callIndex: Int) async throws -> ScoreFetchOutcome

    private let lock = NSLock()
    private let clock: FakeClock
    private let onPrepare: Prepare
    private let onFetch: Fetch
    private var prepares = 0
    private var times: [Date] = []
    private var week: Int?
    private var states: [String: TeamPlayState] = [:]

    init(clock: FakeClock, prepare: @escaping Prepare, fetch: @escaping Fetch) {
        self.clock = clock
        onPrepare = prepare
        onFetch = fetch
    }

    var prepareCalls: Int { lock.withLock { prepares } }
    var fetchCalls: Int { lock.withLock { times.count } }
    var lastWeek: Int? { lock.withLock { week } }
    var lastTeamStates: [String: TeamPlayState] { lock.withLock { states } }

    /// Segundos entre llamadas consecutivas a `fetch`, empezando por la primera desde `origin`.
    func fetchGaps(since origin: Date) -> [TimeInterval] {
        let all = lock.withLock { times }
        return zip([origin] + all, all).map { $1.timeIntervalSince($0) }
    }

    func prepare() async throws -> ScorePreparation {
        let index = lock.withLock {
            prepares += 1
            return prepares
        }
        return try await onPrepare(index)
    }

    func fetch(week: Int, teamStates: [String: TeamPlayState]) async throws -> ScoreFetchOutcome {
        let index = lock.withLock {
            times.append(clock.now())
            self.week = week
            states = teamStates
            return times.count
        }
        return try await onFetch(index)
    }
}
