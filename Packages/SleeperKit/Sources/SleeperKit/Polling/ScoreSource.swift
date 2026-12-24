/// De dónde sale el marcador de cada ciclo (ADR 0008). La fuente sabe **qué** consultar; `MatchupPoller`, **cuándo**.
///
/// Cada ciclo son dos pasos, porque el poller necesita la semana para consultar `GameWindowProviding` antes de
/// gastar el turno de 60 s del marcador: `prepare()` → ventana de juego → mínimo de 60 s → `fetch(week:teamStates:)`.
///
/// Reglas para quien la implemente:
/// - Un error **transitorio** (red, 429, 5xx) se **lanza** en cualquiera de los dos pasos: el poller aplica su backoff.
/// - Un resultado **terminal**, que reintentar no arregla, se **devuelve** como `.halted`: el poller se para.
/// - La fuente no reintenta ni espera por su cuenta.
/// - Dos ciclos pueden solaparse tras `pause()` + `resume()`: la implementación debe tolerarlo (p. ej. un `actor`).
public protocol ScoreSource: Sendable {
    /// Semana en curso y datos que cambian despacio. El poller la llama en cada ciclo **sin** el mínimo de 60 s:
    /// la fuente debe guardar el resultado y no ir a la red cada vez (`PollingPolicy.slowRefreshInterval`).
    func prepare() async throws -> ScorePreparation

    /// Consulta el marcador de `week`, la semana que devolvió `prepare()`. El poller garantiza 60 s entre llamadas.
    /// - Parameter teamStates: estados de partido de la última `GameWindow`, por código de equipo NFL.
    func fetch(week: Int, teamStates: [String: TeamPlayState]) async throws -> ScoreFetchOutcome
}

/// Resultado de `ScoreSource.prepare()`.
public enum ScorePreparation: Sendable, Equatable {
    case ready(week: Int)
    case halted(ScoreHaltReason)
}

/// Resultado de `ScoreSource.fetch(week:teamStates:)`.
public enum ScoreFetchOutcome: Sendable, Equatable {
    /// `fetchedAt` e `isStale` se **ignoran**: los fija el poller con su reloj.
    /// Una semana de descanso con datos del usuario también es un snapshot, con `opponent` en `nil` («Sin matchup»).
    case snapshot(MatchupSnapshot)
    /// El usuario no tiene ningún dato esta semana: no es un fallo, no se emite nada y no hay backoff.
    case noMatchup(week: Int)
    case halted(ScoreHaltReason)
}

/// Por qué se para el poller. Son estados que solo cambian si la persona o una versión nueva de la app hacen algo.
public enum ScoreHaltReason: Sendable, Equatable {
    /// La plataforma rechazó la sesión guardada (caducada o revocada).
    case sessionRejected
    /// La respuesta no se entiende: la API cambió.
    case unrecognizedResponse
}

/// Lo que publica `MatchupPoller.statuses`.
public enum PollerStatus: Sendable, Equatable {
    /// Se levantó una parada y se vuelve a consultar. El arranque normal no lo publica.
    case polling
    /// No habrá más consultas hasta `resume(afterHalt: true)` o un poller nuevo.
    case halted(ScoreHaltReason)
}
