import Foundation
import Testing

@testable import SleeperKit
@testable import SleeperKitMocks

@Suite("ScoringEventDetector: diferencias de puntos entre snapshots consecutivos")
struct ScoringEventDetectorTests {
    private static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Ayudas

    private static func line(_ id: String, _ points: Double, name: String? = nil, position: String = "RB")
        -> StarterLine
    {
        StarterLine(playerId: id, name: name ?? "Jugador \(id)", position: position, points: points, status: .playing)
    }

    private static func team(_ id: Int, _ lines: [StarterLine]) -> TeamScore {
        TeamScore(
            rosterId: id, teamName: "Equipo \(id)", avatarURL: nil,
            points: lines.reduce(0) { $0 + $1.points }, starters: lines)
    }

    private static func snapshot(
        week: Int = 12, at seconds: TimeInterval = 0, stale: Bool = false,
        mine: [StarterLine], rival: [StarterLine]? = []
    ) -> MatchupSnapshot {
        MatchupSnapshot(
            week: week, me: team(1, mine), opponent: rival.map { team(2, $0) },
            fetchedAt: t0.addingTimeInterval(seconds), isStale: stale)
    }

    private static func detector() -> ScoringEventDetector { ScoringEventDetector(leagueId: "L1") }

    // MARK: - Eventos

    @Test("Un titular propio pasa de 0.0 a 6.0: un evento .mine con diferencia 6.0 y todos sus campos")
    func ownStarterScores() throws {
        var d = Self.detector()
        #expect(d.ingest(Self.snapshot(mine: [Self.line("A", 0, name: "Ana Pérez", position: "WR")])).isEmpty)
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 6, name: "Ana Pérez", position: "WR")]))
        let event = try #require(events.first)
        #expect(events.count == 1)
        #expect(event.side == .mine)
        #expect(event.delta == 6.0)
        #expect(event.leagueId == "L1")
        #expect(event.week == 12)
        #expect(event.playerId == "A")
        #expect(event.name == "Ana Pérez")
        #expect(event.position == "WR")
        #expect(event.observedAt == Self.t0.addingTimeInterval(60))
    }

    @Test("El rival y las diferencias negativas funcionan igual (correcciones de estadísticas)")
    func rivalAndNegativeDeltas() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 10)], rival: [Self.line("R", 4)]))
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 8)], rival: [Self.line("R", 10.4)]))
        #expect(events.map(\.side) == [.mine, .rival])
        #expect(events.map(\.delta) == [-2.0, 6.4])
    }

    @Test("Varias jugadas entre consultas salen en un solo evento, con la suma")
    func severalPlaysAreSummed() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 1.2)]))
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 1.2 + 6 + 2.5 + 0.3)]))
        #expect(events.count == 1)
        #expect(events.first?.delta == 8.8)
    }

    @Test("Varios titulares a la vez: un evento por titular, primero los míos y en el orden de la alineación")
    func severalPlayersKeepLineupOrder() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(
            mine: [Self.line("A", 0), Self.line("B", 0)], rival: [Self.line("R1", 0), Self.line("R2", 0)]))
        let events = d.ingest(Self.snapshot(
            at: 60, mine: [Self.line("A", 1), Self.line("B", 2)], rival: [Self.line("R1", 3), Self.line("R2", 0)]))
        #expect(events.map(\.playerId) == ["A", "B", "R1"])
    }

    @Test("Umbral de 0.1: menos no es evento, 0.1 exacto sí, también con ruido de coma flotante")
    func threshold() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 5.0), Self.line("B", 5.1), Self.line("C", 5.0)]))
        let events = d.ingest(Self.snapshot(
            at: 60, mine: [Self.line("A", 5.09), Self.line("B", 5.2), Self.line("C", 5.1)]))
        // 5.2 − 5.1 = 0.0999999999999996 en coma flotante: sigue siendo 0.1.
        #expect(events.map(\.playerId) == ["B", "C"])
        #expect(events.map(\.delta) == [0.1, 0.1])
    }

    @Test("Sin cambios no hay eventos")
    func noChange() {
        var d = Self.detector()
        let s = Self.snapshot(mine: [Self.line("A", 3)], rival: [Self.line("R", 2)])
        _ = d.ingest(s)
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 3)], rival: [Self.line("R", 2)])).isEmpty)
    }

    // MARK: - Línea base

    @Test("Sin snapshot previo no hay eventos y el entrante es la base")
    func firstSnapshotIsBaseline() {
        var d = Self.detector()
        #expect(d.ingest(Self.snapshot(mine: [Self.line("A", 20)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 22)])).count == 1)
    }

    @Test("Cambio de semana: sin eventos y la nueva semana es la base")
    func weekChange() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(week: 12, mine: [Self.line("A", 20)]))
        #expect(d.ingest(Self.snapshot(week: 13, at: 60, mine: [Self.line("A", 0)])).isEmpty)
        #expect(d.ingest(Self.snapshot(week: 13, at: 120, mine: [Self.line("A", 7)])).first?.delta == 7)
    }

    @Test("reset() (cambio de liga): el siguiente snapshot es la base, aunque la semana y la hora coincidan")
    func resetTakesNextAsBaseline() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 20)]))
        d.reset()
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 30)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 120, mine: [Self.line("A", 31)])).count == 1)
    }

    @Test("Más de 10 minutos entre snapshots: sin eventos y el entrante es la nueva base; 10 minutos exactos sí cuentan")
    func gapRule() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 0)]))
        #expect(d.ingest(Self.snapshot(at: 600, mine: [Self.line("A", 6)])).count == 1, "600 s exactos")
        #expect(d.ingest(Self.snapshot(at: 600 + 601, mine: [Self.line("A", 12)])).isEmpty, "601 s")
        #expect(d.ingest(Self.snapshot(at: 600 + 601 + 60, mine: [Self.line("A", 14)])).first?.delta == 2)
    }

    @Test("Si el reloj retrocede (fetchedAt anterior al previo) se toma como nueva base, sin eventos")
    func clockGoingBackwards() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(at: 300, mine: [Self.line("A", 0)]))
        #expect(d.ingest(Self.snapshot(at: 100, mine: [Self.line("A", 6)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 160, mine: [Self.line("A", 8)])).first?.delta == 2)
    }

    // MARK: - Alineación

    @Test("Un titular que entra o sale de la alineación no genera evento; los demás siguen igual")
    func lineupChange() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 5), Self.line("OUT", 9)], rival: [Self.line("R", 1)]))
        let events = d.ingest(Self.snapshot(
            at: 60, mine: [Self.line("A", 8), Self.line("IN", 14)], rival: [Self.line("R", 1)]))
        #expect(events.map(\.playerId) == ["A"])
    }

    @Test("Un jugador que cambia de lado no genera evento")
    func sameSideOnly() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("X", 5)], rival: [Self.line("Y", 5)]))
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("Y", 12)], rival: [Self.line("X", 12)]))
        #expect(events.isEmpty)
    }

    @Test("Semana de bye: sin rival no hay eventos del rival y mis jugadores siguen funcionando")
    func byeWeek() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 0)], rival: nil))
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 3)], rival: nil))
        #expect(events.map(\.side) == [.mine])
    }

    // MARK: - isStale

    @Test("Un snapshot isStale es la reemisión del último y se ignora: ni eventos ni cambio de base")
    func staleSnapshotIsIgnored() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 0)]))
        let stale = Self.snapshot(at: 0, stale: true, mine: [Self.line("A", 99)])
        #expect(d.ingest(stale).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 6)])).first?.delta == 6, "la base sigue siendo la fresca")
    }

    @Test("Un snapshot isStale sin base previa no la crea")
    func staleWithoutBaseline() {
        var d = Self.detector()
        #expect(d.ingest(Self.snapshot(stale: true, mine: [Self.line("A", 0)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("A", 6)])).isEmpty, "este es la base")
    }

    // MARK: - Valores raros

    @Test("nan, infinitos y diferencias absurdas (±1000 o más) se ignoran; los demás titulares no se afectan",
        arguments: [Double.nan, .infinity, -.infinity, 1000, -1000, 5000, -5000])
    func weirdValues(value: Double) {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("WEIRD", 0), Self.line("OK", 0)]))
        let events = d.ingest(Self.snapshot(at: 60, mine: [Self.line("WEIRD", value), Self.line("OK", 4)]))
        #expect(events.map(\.playerId) == ["OK"])
    }

    @Test("Un valor raro en el previo tampoco produce evento ni rompe el siguiente")
    func weirdPreviousValue() {
        var d = Self.detector()
        _ = d.ingest(Self.snapshot(mine: [Self.line("W", .nan)]))
        #expect(d.ingest(Self.snapshot(at: 60, mine: [Self.line("W", 5)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 120, mine: [Self.line("W", 8)])).first?.delta == 3)
    }

    @Test("Parámetros propios: umbral y hueco máximo configurables")
    func customParameters() {
        var d = ScoringEventDetector(leagueId: "L9", minDelta: 1, maxGap: 30)
        _ = d.ingest(Self.snapshot(mine: [Self.line("A", 0)]))
        #expect(d.ingest(Self.snapshot(at: 10, mine: [Self.line("A", 0.5)])).isEmpty)
        #expect(d.ingest(Self.snapshot(at: 20, mine: [Self.line("A", 1.5)])).count == 1)
        #expect(d.ingest(Self.snapshot(at: 51, mine: [Self.line("A", 9)])).isEmpty, "31 s > 30 s")
    }

    // MARK: - Secuencia real grabada (FN-023)

    private struct Recorded {
        let snapshots: [MatchupSnapshot]
        let matchups: [[Matchup]]
    }

    /// Construye snapshots con la grabación real: «mine» y «rival» salen del manifest; no hay nombres, así que el
    /// nombre del titular es su ID.
    private static func recorded(_ sequence: String) throws -> Recorded {
        let manifest = try #require(
            try JSONSerialization.jsonObject(with: MockFixtures.data(named: "matchups_rec_manifest")) as? [String: Any])
        let mineId = try #require(manifest["mine"] as? Int)
        let rivalId = try #require(manifest["rival"] as? Int)
        let steps = try #require((manifest["sequences"] as? [String: Any])?[sequence] as? [[String: Any]])
        var snapshots: [MatchupSnapshot] = []
        var all: [[Matchup]] = []
        for step in steps {
            let file = try #require(step["file"] as? String)
            let seconds = try #require((step["t"] as? NSNumber)?.doubleValue)
            let matchups = try SleeperDecoder.decode([Matchup].self, from: MockFixtures.data(named: file))
            func side(_ rosterId: Int) throws -> TeamScore {
                let m = try #require(matchups.first { $0.rosterId == rosterId })
                let lines = zip(m.starters, m.startersPoints).filter { $0.0 != "0" }.map {
                    StarterLine(playerId: $0.0, name: $0.0, position: "?", points: $0.1, status: .playing)
                }
                return TeamScore(rosterId: rosterId, teamName: "Equipo \(rosterId)", avatarURL: nil, points: m.points, starters: lines)
            }
            snapshots.append(MatchupSnapshot(
                week: 12, me: try side(mineId), opponent: try side(rivalId),
                fetchedAt: t0.addingTimeInterval(seconds), isStale: false))
            all.append(matchups)
        }
        return Recorded(snapshots: snapshots, matchups: all)
    }

    @Test("Secuencia real: la suma de los eventos de cada lado coincide con el cambio de su total (±0.05)")
    func recordedLiveSequenceSumsMatchTotals() throws {
        let rec = try Self.recorded("live")
        var d = Self.detector()
        _ = d.ingest(rec.snapshots[0])
        var mine = 0, rival = 0, negatives = 0, severalInOneStep = 0
        for (previous, current) in zip(rec.snapshots, rec.snapshots.dropFirst()) {
            // Hueco entre archivos: hasta 9 minutos, dentro de los 10 permitidos.
            #expect(current.fetchedAt.timeIntervalSince(previous.fetchedAt) <= 600)
            let events = d.ingest(current)
            let mineSum = events.filter { $0.side == .mine }.map(\.delta).reduce(0, +)
            let rivalSum = events.filter { $0.side == .rival }.map(\.delta).reduce(0, +)
            #expect(abs(mineSum - (current.me.points - previous.me.points)) <= 0.05)
            #expect(abs(rivalSum - ((current.opponent?.points ?? 0) - (previous.opponent?.points ?? 0))) <= 0.05)
            mine += events.filter { $0.side == .mine }.count
            rival += events.filter { $0.side == .rival }.count
            negatives += events.filter { $0.delta < 0 }.count
            if events.count > 1 { severalInOneStep += 1 }
        }
        #expect(mine >= 1, "al menos una anotación de un titular propio")
        #expect(rival >= 1, "al menos una de un titular del rival")
        #expect(negatives >= 1, "al menos una diferencia negativa")
        #expect(severalInOneStep >= 1, "al menos un paso con varios jugadores")
    }

    @Test("Secuencia real con hueco de ~58 min: sin eventos y el segundo archivo es la nueva base")
    func recordedGapSequence() throws {
        let rec = try Self.recorded("gap")
        #expect(rec.snapshots.count == 2)
        #expect(rec.snapshots[1].fetchedAt.timeIntervalSince(rec.snapshots[0].fetchedAt) > 600)
        var d = Self.detector()
        _ = d.ingest(rec.snapshots[0])
        #expect(d.ingest(rec.snapshots[1]).isEmpty)
    }
}
