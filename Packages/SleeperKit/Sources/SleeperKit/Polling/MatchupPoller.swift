import Foundation
import os

/// Refresca el matchup del usuario y publica `MatchupSnapshot` con una cadencia adaptativa (ADR 0003).
/// Decide **cuándo** consultar; **qué** se consulta lo sabe su `ScoreSource` (ADR 0008).
///
/// - Cadencia por `PollingMode`; nunca dos consultas del marcador (`ScoreSource.fetch`) con menos de 60 s entre sí.
/// - Ante cualquier error: backoff ×2 con tope de 5 min (sin acortar nunca el intervalo normal) y, tras
///   2 refrescos fallidos seguidos, el último snapshot se reemite con `isStale = true`.
/// - La consulta de `scores` (`GameWindowProviding`) tiene su propio mínimo de 60 s y backoff; tras 3 fallos seguidos `.live` baja a `.gameDay`.
/// - Si la fuente devuelve `.halted`, se para: reemite el último snapshot con `isStale = true`, publica la razón en
///   `statuses` y no consulta más hasta `resume(afterHalt: true)`.
/// - `pause()`/`resume()` los llama quien conozca el sueño y el bloqueo de pantalla (FN-011); el poller no importa AppKit.
/// - `snapshots` conserva solo el último valor sin consumir. Quien lo use debe llamar a `stop()` al terminar.
public actor MatchupPoller {
    private enum State { case idle, running, paused, stopped }

    public nonisolated let snapshots: AsyncStream<MatchupSnapshot>
    private let continuation: AsyncStream<MatchupSnapshot>.Continuation

    /// Paradas y reanudaciones. Como `snapshots`, conserva solo el último valor sin consumir y termina con `stop()`.
    /// Entre los dos streams no hay orden garantizado: mientras el último estado sea `.halted`, manda la parada.
    public nonisolated let statuses: AsyncStream<PollerStatus>
    private let statusContinuation: AsyncStream<PollerStatus>.Continuation

    private let source: any ScoreSource
    private let gameWindow: any GameWindowProviding
    private let clock: any PollingClock

    private var state = State.idle
    /// Independiente de `state`: dormir y despertar el Mac pausa y reanuda, pero no levanta una parada.
    private var haltReason: ScoreHaltReason?
    private var generation = 0
    private var loop: Task<Void, Never>?
    private var delayTask: Task<Void, Error>?

    private var mode = PollingMode.gameDay
    private var teamStates: [String: TeamPlayState] = [:]
    private var lastMatchupsCall: Date?
    private var lastSnapshot: MatchupSnapshot?
    private var consecutiveFailures = 0
    private var lastWindowCall: Date?
    private var windowFailures = 0

    #if DEBUG
        private static let logger = Logger(subsystem: "com.fervarg.FantasyNotch", category: "poller")
    #endif

    /// Poller de cualquier plataforma.
    public init(
        source: any ScoreSource,
        gameWindow: any GameWindowProviding,
        clock: any PollingClock = SystemPollingClock()
    ) {
        (snapshots, continuation) = AsyncStream.makeStream(
            of: MatchupSnapshot.self, bufferingPolicy: .bufferingNewest(1))
        (statuses, statusContinuation) = AsyncStream.makeStream(
            of: PollerStatus.self, bufferingPolicy: .bufferingNewest(1))
        self.source = source
        self.gameWindow = gameWindow
        self.clock = clock
    }

    /// Poller de Sleeper: crea por dentro su `SleeperScoreSource`.
    /// - Parameter players: normalmente `{ try await cache.players(using: api) }` (FN-006: máx. 1 descarga al día).
    public init(
        api: any SleeperAPI,
        leagueId: String,
        userId: String,
        resolver: any MatchupResolving,
        gameWindow: any GameWindowProviding,
        players: @escaping @Sendable () async throws -> [String: Player],
        clock: any PollingClock = SystemPollingClock()
    ) {
        self.init(
            source: SleeperScoreSource(
                api: api, leagueId: leagueId, userId: userId, resolver: resolver, players: players, clock: clock),
            gameWindow: gameWindow,
            clock: clock)
    }

    // MARK: - Ciclo de vida

    /// Empieza a refrescar de inmediato. No hace nada si ya está en marcha o terminó.
    public func start() {
        guard state == .idle else { return }
        state = .running
        launchLoop()
    }

    /// Detiene todas las llamadas hasta `resume()`.
    public func pause() {
        guard state == .running else { return }
        state = .paused
        invalidateLoop()
    }

    /// Termina la pausa y refresca de inmediato (respetando el mínimo de 60 s desde la última consulta del marcador).
    ///
    /// - Parameter afterHalt: `true` levanta además una parada (`.halted`), y solo debe pasarlo quien haya arreglado
    ///   la causa, p. ej. al renovar la sesión. El `resume()` de cada despertar del Mac no la levanta: volvería a
    ///   consultar con una sesión ya rechazada. Si hay una pausa y una parada, `true` solo levanta la parada: la
    ///   consulta espera a que termine la pausa.
    public func resume(afterHalt: Bool = false) {
        if afterHalt, haltReason != nil {
            haltReason = nil
            statusContinuation.yield(.polling)
            if state == .running { launchLoop() }
            return
        }
        guard state == .paused else { return }
        state = .running
        if haltReason == nil { launchLoop() }
    }

    /// Adelanta el próximo refresco. Si ya hay uno en curso, en espera del mínimo de 60 s, o está parado, no hace nada.
    public func refreshNow() {
        guard state == .running else { return }
        delayTask?.cancel()
    }

    /// Termina el stream y cancela el bucle. No se puede reanudar.
    public func stop() {
        guard state != .stopped else { return }
        state = .stopped
        invalidateLoop()
        continuation.finish()
        statusContinuation.finish()
    }

    // MARK: - Bucle

    private func launchLoop() {
        generation += 1
        let id = generation
        loop = Task { [weak self] in
            await self?.run(generation: id)
        }
    }

    private func invalidateLoop() {
        generation += 1
        loop?.cancel()
        loop = nil
        delayTask?.cancel()
        delayTask = nil
    }

    private func isCurrent(_ id: Int) -> Bool {
        state == .running && generation == id && !Task.isCancelled
    }

    private func run(generation id: Int) async {
        while isCurrent(id) {
            await refresh(generation: id)
            guard isCurrent(id) else { return }
            await sleepUntilNextRefresh()
        }
    }

    /// Espera el intervalo del modo actual. `refreshNow()` la corta cancelando solo esta espera.
    private func sleepUntilNextRefresh() async {
        let delay = nextDelay()
        let clock = self.clock
        let task = Task { try await clock.sleep(for: delay) }
        delayTask = task
        // La espera es una `Task` no estructurada: sin el manejador, cancelar el bucle no la cancelaría.
        _ = try? await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
        // Tras `pause()` + `resume()` otro bucle puede haber guardado ya su propia espera: solo se limpia la propia.
        if delayTask == task { delayTask = nil }
    }

    /// Intervalo normal del modo; con fallos, ×2 por fallo con tope de 5 min, sin bajar nunca del intervalo normal.
    private func nextDelay() -> Duration {
        let base = mode.interval.timeInterval
        guard consecutiveFailures > 0 else { return mode.interval }
        let backoff = min(base * pow(2, Double(consecutiveFailures)), PollingPolicy.maxBackoff.timeInterval)
        return .seconds(max(base, backoff))
    }

    // MARK: - Refresco

    /// Tras `pause()` + `resume()` puede haber dos ciclos solapados. El que ya no es el vigente todavía puede traer un
    /// marcador válido, pero no parar el poller (la sesión pudo renovarse entretanto) ni publicar nada si está parado.
    private func refresh(generation id: Int) async {
        do {
            let week: Int
            switch try await source.prepare() {
            case .ready(let current): week = current
            case .halted(let reason): return halt(reason, generation: id)
            }
            try Task.checkCancellation()  // un `pause()` durante la descarga no debe seguir llamando
            await updateGameWindow(week: week)
            try await acquireMatchupSlot()
            try Task.checkCancellation()
            let outcome = try await source.fetch(week: week, teamStates: teamStates)
            guard haltReason == nil else { return }
            switch outcome {
            case .snapshot(let resolved):
                consecutiveFailures = 0
                publish(resolved)
            case .noMatchup:
                consecutiveFailures = 0
            case .halted(let reason):
                halt(reason, generation: id)
            }
        } catch is CancellationError {
            // Pausa o parada: no es un fallo.
        } catch {
            guard haltReason == nil else { return }
            registerFailure()
        }
    }

    private func halt(_ reason: ScoreHaltReason, generation id: Int) {
        guard isCurrent(id) else { return }
        haltReason = reason
        consecutiveFailures = 0
        invalidateLoop()
        republishAsStale()
        statusContinuation.yield(.halted(reason))
    }

    /// Consulta `scores` con su propio mínimo y backoff, aparte del del marcador: un `resume()`, un
    /// `refreshNow()` o un tick no deben multiplicar las llamadas a un host de terceros. Mientras no toque
    /// consultar se reutiliza la última `GameWindow` (`mode` y `teamStates`). Si el proveedor falla se
    /// conserva el modo anterior, salvo que sean 3 fallos seguidos: sin confirmación de `scores` no se
    /// sostiene `.live`, el modo más agresivo, y baja a `.gameDay` hasta que una llamada vuelva a funcionar.
    private func updateGameWindow(week: Int) async {
        let now = clock.now()
        if let last = lastWindowCall, now.timeIntervalSince(last) < windowGap() { return }
        // Se reserva antes de suspender: dos refrescos solapados (p. ej. `pause()` + `resume()`) no pueden llamar a la vez.
        lastWindowCall = now
        do {
            let window = try await gameWindow.window(forWeek: week)
            windowFailures = 0
            mode = window.mode
            teamStates = window.teamStates
        } catch is CancellationError {
            // Pausa o parada: no es un fallo del proveedor.
        } catch {
            windowFailures += 1
            if windowFailures >= PollingPolicy.downgradeAfterWindowFailures, mode == .live {
                mode = .gameDay
            }
        }
    }

    /// Espera mínima entre consultas a `scores`: 60 s, y ×2 por fallo seguido con tope de 5 min.
    private func windowGap() -> TimeInterval {
        let base = PollingPolicy.minimumWindowGap.timeInterval
        guard windowFailures > 0 else { return base }
        return min(base * pow(2, Double(windowFailures)), PollingPolicy.maxBackoff.timeInterval)
    }

    /// Reserva el derecho a consultar el marcador. Comprobar y reservar ocurren sin suspensión de por medio,
    /// así que dos refrescos solapados (p. ej. tras `pause()` + `resume()`) no pueden llamar a la vez.
    private func acquireMatchupSlot() async throws {
        let gap = PollingPolicy.minimumMatchupGap.timeInterval
        while true {
            let now = clock.now()
            if let last = lastMatchupsCall {
                let remaining = last.addingTimeInterval(gap).timeIntervalSince(now)
                if remaining > 0 {
                    try await clock.sleep(for: .seconds(remaining))
                    continue
                }
            }
            lastMatchupsCall = now
            return
        }
    }

    private func publish(_ resolved: MatchupSnapshot) {
        let snapshot = MatchupSnapshot(
            week: resolved.week, me: resolved.me, opponent: resolved.opponent,
            fetchedAt: clock.now(), isStale: false)
        logPointChange(from: lastSnapshot, to: snapshot)
        lastSnapshot = snapshot
        continuation.yield(snapshot)
    }

    private func registerFailure() {
        consecutiveFailures += 1
        if consecutiveFailures == PollingPolicy.staleAfterFailures { republishAsStale() }
    }

    private func republishAsStale() {
        guard let last = lastSnapshot else { return }
        let stale = MatchupSnapshot(
            week: last.week, me: last.me, opponent: last.opponent, fetchedAt: last.fetchedAt, isStale: true)
        lastSnapshot = stale
        continuation.yield(stale)
    }

    /// Mide la frescura real: el instante en que cambian los puntos respecto al snapshot anterior (solo en debug).
    private func logPointChange(from previous: MatchupSnapshot?, to current: MatchupSnapshot) {
        #if DEBUG
            guard let previous else { return }
            let mine = previous.me.points != current.me.points
            let theirs = previous.opponent?.points != current.opponent?.points
            guard mine || theirs else { return }
            Self.logger.debug(
                "points changed at \(self.clock.now().timeIntervalSince1970, privacy: .public) mine=\(mine, privacy: .public) opponent=\(theirs, privacy: .public)"
            )
        #endif
    }
}
