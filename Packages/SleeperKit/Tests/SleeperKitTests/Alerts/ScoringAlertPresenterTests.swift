import Foundation
import Testing

@testable import SleeperKit

/// Reloj falso: cada `sleep` espera a que el test dé un «tic», o se cancela con la tarea. Sin esperas reales.
@MainActor
final class FakeAlertClock {
    private(set) var requested: [Duration] = []
    private var permits = 0
    /// Con `auto` cada `sleep` vuelve enseguida (para recorrer secuencias enteras).
    var auto = false

    func sleep(_ duration: Duration) async throws {
        requested.append(duration)
        if auto { return }
        while permits == 0 {
            try Task.checkCancellation()
            await Task.yield()
        }
        permits -= 1
        try Task.checkCancellation()
    }

    func tick() { permits += 1 }
}

/// Sumidero falso del presentador: anota lo que se mostró y cuántas veces se terminó.
@MainActor
final class FakeAlertSink {
    private(set) var shown: [(card: ScoringAlertCard, form: AlertForm)] = []
    private(set) var finished = 0
    var accepts = true

    func reset() {
        shown = []
        finished = 0
    }

    func show(_ card: ScoringAlertCard, _ form: AlertForm) async -> Bool {
        guard accepts else { return false }
        shown.append((card, form))
        return true
    }

    func finish() { finished += 1 }
}

@MainActor
@Suite("ScoringAlertPresenter: tarjeta cada 3 s, descartes y ajustes")
struct ScoringAlertPresenterTests {
    private static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private let clock = FakeAlertClock()
    private let sink = FakeAlertSink()
    private let preferences = ScoringAlertPresenter.Preferences(enabled: true, includeRival: true, form: .zones)

    // MARK: - Ayudas

    private static func line(_ id: String, _ points: Double) -> StarterLine {
        StarterLine(playerId: id, name: "Jugador \(id)", position: "WR", points: points, status: .playing)
    }

    private static func team(_ id: Int, _ lines: [StarterLine]) -> TeamScore {
        TeamScore(
            rosterId: id, teamName: "Equipo \(id)", avatarURL: nil,
            points: lines.reduce(0) { $0 + $1.points }, starters: lines)
    }

    private static func snapshot(at seconds: TimeInterval, mine: [StarterLine], rival: [StarterLine] = []) -> MatchupSnapshot {
        MatchupSnapshot(
            week: 12, me: team(1, mine), opponent: team(2, rival),
            fetchedAt: t0.addingTimeInterval(seconds), isStale: false)
    }

    /// Preferencias vivas: el test las cambia y el presentador las lee en cada evento y en cada tarjeta.
    private final class Box { var value: ScoringAlertPresenter.Preferences; init(_ v: ScoringAlertPresenter.Preferences) { value = v } }

    private func makePresenter(_ box: Box) -> ScoringAlertPresenter {
        ScoringAlertPresenter(
            leagueId: "L1",
            preferences: { box.value },
            show: { [sink] card, form in await sink.show(card, form) },
            finish: { [sink] in sink.finish() },
            sleep: { [clock] in try await clock.sleep($0) })
    }

    /// Cede el turno hasta que se cumple la condición (con tope, para que un fallo no cuelgue la suite).
    private func settle(_ condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() { await Task.yield() }
    }

    private func texts() -> [String] {
        sink.shown.map {
            switch $0.card {
            case .event(let e): return "\(e.playerId):\(e.delta)"
            case .more(let n): return "+\(n)"
            }
        }
    }

    /// Base y luego un cambio de la titular A (+6) y B (+2).
    private func feedTwoEvents(_ p: ScoringAlertPresenter) {
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0), Self.line("B", 0)]))
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 6), Self.line("B", 2)]))
    }

    // MARK: - Tiempos

    @Test("El primer snapshot es la base: ninguna tarjeta")
    func firstSnapshotShowsNothing() async {
        let p = makePresenter(Box(preferences))
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 3)]))
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty)
        #expect(sink.finished == 0)
    }

    @Test("Una tarjeta se muestra 3 s y luego el presentador termina una sola vez")
    func oneCardThreeSeconds() async {
        let p = makePresenter(Box(preferences))
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0)]))
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 6)]))
        await settle { clock.requested.count == 1 }
        #expect(texts() == ["A:6.0"])
        #expect(clock.requested == [.seconds(3)])
        #expect(sink.finished == 0)
        clock.tick()
        await p.waitUntilIdle()
        #expect(sink.finished == 1)
    }

    @Test("Varias tarjetas: de mayor a menor diferencia, una cada 3 s, y se termina al final")
    func severalCardsOneEveryThreeSeconds() async {
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        #expect(texts() == ["A:6.0"])
        clock.tick()
        await settle { clock.requested.count == 2 }
        #expect(texts() == ["A:6.0", "B:2.0"])
        #expect(sink.finished == 0)
        clock.tick()
        await p.waitUntilIdle()
        #expect(clock.requested == [.seconds(3), .seconds(3)])
        #expect(sink.finished == 1)
    }

    @Test("Eventos que llegan con el carrusel en marcha se suman a la cola")
    func eventsDuringCarousel() async {
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        p.receive(Self.snapshot(at: 120, mine: [Self.line("A", 6), Self.line("B", 2), Self.line("C", 0)]))
        p.receive(Self.snapshot(at: 180, mine: [Self.line("A", 6), Self.line("B", 2), Self.line("C", 4)]))
        for _ in 0..<3 {
            clock.tick()
            await Task.yield()
        }
        await p.waitUntilIdle()
        #expect(texts() == ["A:6.0", "C:4.0", "B:2.0"])
        #expect(sink.finished == 1)
    }

    // MARK: - Interrupciones

    @Test("Si la persona expande, se descarta la cola: no sale ninguna tarjeta más y no se llama a finish")
    func userExpandedDiscardsQueue() async {
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        p.userExpanded()
        clock.tick()
        clock.tick()
        await p.waitUntilIdle()
        #expect(texts() == ["A:6.0"])
        #expect(sink.finished == 0)
    }

    @Test("Con la vista expandida abierta no se muestra nada y los eventos se tiran, no se acumulan")
    func nothingWhileExpanded() async {
        let p = makePresenter(Box(preferences))
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0)]))
        p.userExpanded()
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 6)]))
        p.userCollapsed()
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty, "al colapsar no sale la ráfaga vieja")
    }

    @Test("Al colapsar vuelven los avisos, y el cambio se calcula contra el último snapshot (la base no se pierde)")
    func alertsResumeAfterCollapse() async {
        let p = makePresenter(Box(preferences))
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0)]))
        p.userExpanded()
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 6)]))
        p.userCollapsed()
        p.receive(Self.snapshot(at: 120, mine: [Self.line("A", 8)]))
        await settle { clock.requested.count == 1 }
        #expect(texts() == ["A:2.0"])
    }

    @Test("Una tarea cancelada no pierde ni saca tarjetas: tras descartar, solo salen las nuevas")
    func cancelledTaskDoesNotTakeCards() async {
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        p.userExpanded()
        await p.waitUntilIdle()
        p.userCollapsed()
        p.receive(Self.snapshot(at: 120, mine: [Self.line("A", 6), Self.line("B", 5)]))
        await settle { clock.requested.count == 2 }
        #expect(texts() == ["A:6.0", "B:3.0"])
    }

    @Test("Si el sumidero rechaza la tarjeta (no se puede mostrar), se descarta la cola")
    func rejectedCardDiscardsQueue() async {
        sink.accepts = false
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty)
        #expect(clock.requested.isEmpty)
    }

    @Test("stop() corta el carrusel, descarta la cola y termina el sumidero")
    func stopFinishes() async {
        let p = makePresenter(Box(preferences))
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        p.stop()
        clock.tick()
        await p.waitUntilIdle()
        #expect(texts() == ["A:6.0"])
        #expect(sink.finished == 1)
    }

    // MARK: - Ajustes, leídos en cada evento y cada tarjeta

    @Test("Con los avisos apagados no sale nada, pero la base sigue al día: al encender solo sale lo nuevo")
    func disabledKeepsBaseline() async {
        let box = Box(.init(enabled: false, includeRival: true, form: .zones))
        let p = makePresenter(box)
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0)]))
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 6)]))
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty)
        box.value.enabled = true
        p.receive(Self.snapshot(at: 120, mine: [Self.line("A", 7)]))
        await settle { clock.requested.count == 1 }
        #expect(texts() == ["A:1.0"])
    }

    @Test("Apagar los avisos con el carrusel en marcha detiene las tarjetas siguientes y termina")
    func disablingMidCarousel() async {
        let box = Box(preferences)
        let p = makePresenter(box)
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        box.value.enabled = false
        clock.tick()
        await p.waitUntilIdle()
        #expect(texts() == ["A:6.0"])
        #expect(sink.finished == 1)
    }

    @Test("Sin avisos del rival no sale ninguna tarjeta del rival; el interruptor se lee en cada evento")
    func rivalToggle() async {
        let box = Box(.init(enabled: true, includeRival: false, form: .zones))
        let p = makePresenter(box)
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0)], rival: [Self.line("R", 0)]))
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 1)], rival: [Self.line("R", 9)]))
        await settle { clock.requested.count == 1 }
        #expect(texts() == ["A:1.0"])
        clock.tick()
        await p.waitUntilIdle()
        box.value.includeRival = true
        p.receive(Self.snapshot(at: 120, mine: [Self.line("A", 1)], rival: [Self.line("R", 12)]))
        await settle { clock.requested.count == 2 }
        #expect(texts() == ["A:1.0", "R:3.0"])
    }

    @Test("Apagar el rival con tarjetas suyas ya en cola las salta")
    func rivalToggledOffSkipsQueuedRivalCards() async {
        let box = Box(preferences)
        let p = makePresenter(box)
        p.receive(Self.snapshot(at: 0, mine: [Self.line("A", 0), Self.line("B", 0)], rival: [Self.line("R", 0)]))
        p.receive(Self.snapshot(at: 60, mine: [Self.line("A", 9), Self.line("B", 1)], rival: [Self.line("R", 5)]))
        await settle { clock.requested.count == 1 }
        box.value.includeRival = false
        clock.tick()
        await settle { clock.requested.count == 2 }
        #expect(texts() == ["A:9.0", "B:1.0"], "R (5.0) quedó entre las dos y se saltó")
    }

    @Test("La forma se lee en cada tarjeta, así que cambiarla a mitad de carrusel aplica a la siguiente")
    func formReadPerCard() async {
        let box = Box(.init(enabled: true, includeRival: true, form: .pill))
        let p = makePresenter(box)
        feedTwoEvents(p)
        await settle { clock.requested.count == 1 }
        box.value.form = .zones
        clock.tick()
        await settle { clock.requested.count == 2 }
        #expect(sink.shown.map(\.form) == [.pill, .zones])
    }
}
