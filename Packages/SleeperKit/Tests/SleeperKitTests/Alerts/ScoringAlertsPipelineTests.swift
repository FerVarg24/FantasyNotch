import Foundation
import Testing

@testable import SleeperKit
@testable import SleeperKitMocks

/// Extremo a extremo: respuestas reales de `/matchups` (2026-11-29) → detector → cola → presentador, con reloj falso.
@MainActor
@Suite("Avisos de puntos: de los fixtures reales a las tarjetas")
struct ScoringAlertsPipelineTests {
    private static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private let clock = FakeAlertClock()
    private let sink = FakeAlertSink()

    private struct Recorded {
        let snapshots: [MatchupSnapshot]
        /// Puntos de los titulares de cada lado por consulta: `[mine, rival]`, para calcular lo esperado sin el detector.
        let starters: [[[String: Double]]]
    }

    /// Mismo montaje que `ScoringEventDetectorTests.recorded`: el manifest dice qué rosters son el mío y el rival.
    private static func recorded(_ sequence: String) throws -> Recorded {
        let manifest = try #require(
            try JSONSerialization.jsonObject(with: MockFixtures.data(named: "matchups_rec_manifest")) as? [String: Any])
        let mineId = try #require(manifest["mine"] as? Int)
        let rivalId = try #require(manifest["rival"] as? Int)
        let steps = try #require((manifest["sequences"] as? [String: Any])?[sequence] as? [[String: Any]])
        var snapshots: [MatchupSnapshot] = []
        var starters: [[[String: Double]]] = []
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
            let mine = try side(mineId)
            let rival = try side(rivalId)
            snapshots.append(MatchupSnapshot(
                week: 12, me: mine, opponent: rival, fetchedAt: t0.addingTimeInterval(seconds), isStale: false))
            starters.append([mine, rival].map { Dictionary($0.starters.map { ($0.playerId, $0.points) }, uniquingKeysWith: { $1 }) })
        }
        return Recorded(snapshots: snapshots, starters: starters)
    }

    private func makePresenter(leagueId: String = "L1") -> ScoringAlertPresenter {
        clock.auto = true
        return ScoringAlertPresenter(
            leagueId: leagueId,
            preferences: { .init(enabled: true, includeRival: true, form: .zones) },
            show: { [sink] card, form in await sink.show(card, form) },
            finish: { [sink] in sink.finish() },
            sleep: { [clock] in try await clock.sleep($0) })
    }

    /// Cuántos titulares (de los dos lados) cambian ≥ 0.1 entre dos consultas, mirando solo los puntos crudos.
    private static func changedStarters(_ a: [[String: Double]], _ b: [[String: Double]]) -> Int {
        zip(a, b).reduce(0) { total, sides in
            total + sides.1.filter { id, points in sides.0[id].map { abs(points - $0) >= 0.1 - 1e-9 } ?? false }.count
        }
    }

    @Test("El primer snapshot real es la base: no sale ningún aviso")
    func firstRealSnapshotShowsNothing() async throws {
        let rec = try Self.recorded("live")
        let p = makePresenter()
        p.receive(rec.snapshots[0])
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty)
        #expect(sink.finished == 0)
    }

    @Test("Al cambiar de liga (presentador nuevo) el primer snapshot vuelve a ser la base, sin avisos")
    func leagueChangeShowsNothing() async throws {
        let rec = try Self.recorded("live")
        let first = makePresenter(leagueId: "L1")
        first.receive(rec.snapshots[0])
        first.receive(rec.snapshots[1])
        first.stop()
        let shownBefore = sink.shown.count
        let second = makePresenter(leagueId: "L2")
        second.receive(rec.snapshots[2])
        await second.waitUntilIdle()
        #expect(sink.shown.count == shownBefore, "la liga nueva no avisa con su primer snapshot")
    }

    @Test("Tras un hueco de más de 10 minutos no sale ningún aviso retrasado")
    func gapShowsNothing() async throws {
        let rec = try Self.recorded("gap")
        #expect(rec.snapshots[1].fetchedAt.timeIntervalSince(rec.snapshots[0].fetchedAt) > 600)
        let p = makePresenter()
        p.receive(rec.snapshots[0])
        p.receive(rec.snapshots[1])
        await p.waitUntilIdle()
        #expect(sink.shown.isEmpty)
    }

    @Test("Secuencia real: en cada consulta salen las tarjetas que dice el contrato de la cola, de mayor a menor")
    func liveSequenceCards() async throws {
        let rec = try Self.recorded("live")
        let p = makePresenter()
        p.receive(rec.snapshots[0])
        var totalCards = 0
        for index in 1..<rec.snapshots.count {
            sink.reset()
            p.receive(rec.snapshots[index])
            await p.waitUntilIdle()
            let changed = Self.changedStarters(rec.starters[index - 1], rec.starters[index])
            // Contrato de la cola: 4 tarjetas por consulta y una «+N más» si hubo más; las diferencias que suman
            // 0.0 en un mismo jugador no existen aquí (un evento por titular y consulta).
            let expected = changed <= 4 ? changed : 5
            #expect(sink.shown.count == expected, "consulta \(index): \(changed) titulares cambiaron")
            let deltas = sink.shown.compactMap { entry -> Double? in
                if case .event(let e) = entry.card { return abs(e.delta) }
                return nil
            }
            #expect(deltas == deltas.sorted(by: >), "consulta \(index): de mayor a menor diferencia")
            if changed > 4 { #expect(sink.shown.last?.card == .more(changed - 4)) }
            totalCards += sink.shown.count
        }
        #expect(totalCards >= 1, "la secuencia real produce al menos una tarjeta")
        #expect(clock.requested.allSatisfy { $0 == .seconds(3) })
    }
}
