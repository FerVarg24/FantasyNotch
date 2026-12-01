import Foundation

/// Un cambio de puntos de un titular entre dos consultas consecutivas (ADR 0005).
///
/// No dice *qué* pasó (touchdown, gol de campo): solo cuántos puntos y de quién. Vive solo en memoria.
public struct ScoringEvent: Sendable, Equatable {
    public enum Side: Sendable, Equatable {
        case mine
        case rival
    }

    public let leagueId: String
    public let week: Int
    public let side: Side
    public let playerId: String
    public let name: String
    public let position: String
    /// Con signo: las correcciones de estadísticas de Sleeper salen como diferencias negativas. `|delta| >= 0.1`.
    public let delta: Double
    /// `fetchedAt` del snapshot que trajo el cambio.
    public let observedAt: Date

    public init(
        leagueId: String, week: Int, side: Side, playerId: String, name: String, position: String,
        delta: Double, observedAt: Date
    ) {
        self.leagueId = leagueId
        self.week = week
        self.side = side
        self.playerId = playerId
        self.name = name
        self.position = position
        self.delta = delta
        self.observedAt = observedAt
    }
}
