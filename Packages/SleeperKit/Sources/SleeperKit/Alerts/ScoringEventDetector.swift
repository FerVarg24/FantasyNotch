import Foundation

/// Compara cada `MatchupSnapshot` con el anterior y devuelve un `ScoringEvent` por titular cuyos puntos cambiaron.
/// Lógica pura y con estado mínimo (el snapshot anterior): no usa red, reloj ni UI. Ver ADR 0005.
///
/// Reglas (spec 002 §Detección):
/// - Mismo lado en los dos snapshots y diferencia de al menos `minDelta`; varias jugadas entre consultas salen sumadas.
/// - Sin base (arranque, cambio de semana, `reset()`), con un hueco de más de `maxGap` o si el reloj retrocede,
///   no hay eventos y el entrante es la nueva base.
/// - Un titular que entra o sale de la alineación, o que cambia de lado, no genera evento.
/// - Un snapshot `isStale` es la reemisión del último y se ignora: ni eventos ni cambio de base.
/// - Valores no finitos o diferencias de `absurdDelta` puntos o más se ignoran (datos corruptos).
public struct ScoringEventDetector: Sendable {
    /// Ninguna jugada real suma ni resta tanto en una consulta; por encima se trata como dato corrupto.
    static let absurdDelta: Double = 1000

    public let leagueId: String
    private let minDelta: Double
    private let maxGap: TimeInterval
    private var previous: MatchupSnapshot?

    public init(leagueId: String, minDelta: Double = 0.1, maxGap: TimeInterval = 600) {
        self.leagueId = leagueId
        self.minDelta = minDelta
        self.maxGap = maxGap
    }

    public mutating func ingest(_ snapshot: MatchupSnapshot) -> [ScoringEvent] {
        guard !snapshot.isStale else { return [] }
        defer { previous = snapshot }
        guard let previous, previous.week == snapshot.week else { return [] }
        let gap = snapshot.fetchedAt.timeIntervalSince(previous.fetchedAt)
        guard gap >= 0, gap <= maxGap else { return [] }

        var events = events(side: .mine, from: previous.me, to: snapshot.me, snapshot: snapshot)
        if let before = previous.opponent, let now = snapshot.opponent {
            events += self.events(side: .rival, from: before, to: now, snapshot: snapshot)
        }
        return events
    }

    /// Cambio de liga: el siguiente snapshot es la base.
    public mutating func reset() {
        previous = nil
    }

    private func events(side: ScoringEvent.Side, from before: TeamScore, to now: TeamScore, snapshot: MatchupSnapshot)
        -> [ScoringEvent]
    {
        let earlier = Dictionary(before.starters.map { ($0.playerId, $0.points) }, uniquingKeysWith: { _, last in last })
        return now.starters.compactMap { starter in
            guard let old = earlier[starter.playerId] else { return nil }  // entra a la alineación
            let raw = starter.points - old
            guard raw.isFinite, abs(raw) < Self.absurdDelta else { return nil }
            // Sleeper da hasta 2 decimales; 6 limpian el ruido de coma flotante (5.2 − 5.1 = 0.0999…96) sin perder datos.
            let delta = (raw * 1e6).rounded() / 1e6
            guard abs(delta) >= minDelta else { return nil }
            return ScoringEvent(
                leagueId: leagueId, week: snapshot.week, side: side, playerId: starter.playerId,
                name: starter.name, position: starter.position, delta: delta, observedAt: snapshot.fetchedAt)
        }
    }
}
