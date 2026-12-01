import Foundation
import Testing

@testable import SleeperKit
@testable import SleeperKitMocks

/// Respuestas reales y consecutivas de `/matchups` grabadas el 2026-11-29 (ver `Fixtures/recorded/README_recorded.md`).
/// Son la base de las pruebas del detector de avisos de puntos.
@Suite("Fixtures grabados de /matchups")
struct RecordedFixturesTests {
    private struct Manifest: Decodable {
        struct Entry: Decodable {
            let file: String
            let t: Int
        }
        let mine: Int
        let rival: Int
        let sequences: [String: [Entry]]
    }

    private func manifest() throws -> Manifest {
        try JSONDecoder().decode(Manifest.self, from: MockFixtures.data(named: "matchups_rec_manifest"))
    }

    private func allEntries(_ m: Manifest) -> [Manifest.Entry] {
        m.sequences.keys.sorted().flatMap { m.sequences[$0] ?? [] }.sorted { $0.file < $1.file }
    }

    /// Titulares de un roster con sus puntos; el slot vacío `"0"` se omite.
    private func starters(_ matchups: [Matchup], roster: Int) throws -> [String: Double] {
        let entry = try #require(matchups.first { $0.rosterId == roster })
        var result: [String: Double] = [:]
        for (id, points) in zip(entry.starters, entry.startersPoints) where id != "0" { result[id] = points }
        return result
    }

    @Test("Hay entre 10 y 20 respuestas, numeradas en orden de consulta")
    func countAndNumbering() throws {
        let entries = allEntries(try manifest())
        #expect((10...20).contains(entries.count))
        #expect(entries.map(\.file) == (1...entries.count).map { String(format: "matchups_rec_%04d", $0) })
    }

    @Test("Cada secuencia avanza en el tiempo")
    func timeIncreasesWithinEachSequence() throws {
        for (name, entries) in try manifest().sequences {
            #expect(entries.first?.t == 0, "la secuencia \(name) empieza en t = 0")
            #expect(zip(entries, entries.dropFirst()).allSatisfy { $0.t < $1.t }, "la secuencia \(name) no avanza")
        }
    }

    @Test("Todas decodifican con SleeperDecoder")
    func allDecode() throws {
        for entry in allEntries(try manifest()) {
            let data = try MockFixtures.data(named: entry.file)
            let matchups = try SleeperDecoder.decode([Matchup].self, from: data)
            #expect(!matchups.isEmpty, "\(entry.file) vacío")
        }
    }

    @Test("Solo llevan las claves del contrato de Matchup y ningún dato de usuario")
    func onlyContractKeys() throws {
        let allowed: Set<String> = [
            "roster_id", "matchup_id", "points", "custom_points", "starters", "starters_points", "players",
            "players_points",
        ]
        for entry in allEntries(try manifest()) {
            let data = try MockFixtures.data(named: entry.file)
            let rows = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
            for row in rows {
                #expect(Set(row.keys).isSubset(of: allowed), "\(entry.file) lleva claves fuera del contrato")
            }
        }
    }

    /// Solo escanea los `matchups_rec_*`. **`scores_rec_live.json` queda fuera a propósito:** es un feed público de la
    /// NFL cuya consulta (`/scores/nfl/regular/{season}/{week}`) no lleva ningún dato del usuario, y trae números
    /// largos legítimos de otros proveedores (marcas de tiempo en milisegundos de 13 dígitos e identificadores de 19),
    /// así que este filtro daría falsos positivos.
    @Test("Ningún número ni texto parece un identificador de usuario o de liga (12 dígitos o más)")
    func noLongIdentifiers() throws {
        let longDigits = try Regex(#"\d{12,}"#)
        for entry in allEntries(try manifest()) {
            let text = String(decoding: try MockFixtures.data(named: entry.file), as: UTF8.self)
            #expect(text.firstMatch(of: longDigits) == nil, "\(entry.file) contiene un identificador largo")
        }
    }

    @Test("La secuencia en vivo trae anotaciones mías, del rival, de varios jugadores y negativas")
    func liveSequenceHasTheCasesTheDetectorNeeds() throws {
        let m = try manifest()
        let live = try #require(m.sequences["live"])
        var mineChanged = false
        var rivalChanged = false
        var manyAtOnce = false
        var negative = false

        for (a, b) in zip(live, live.dropFirst()) {
            let before = try SleeperDecoder.decode([Matchup].self, from: MockFixtures.data(named: a.file))
            let after = try SleeperDecoder.decode([Matchup].self, from: MockFixtures.data(named: b.file))
            var changes = 0
            for (side, roster) in [("mine", m.mine), ("rival", m.rival)] {
                let old = try starters(before, roster: roster)
                let new = try starters(after, roster: roster)
                #expect(Set(old.keys) == Set(new.keys), "la alineación no debe cambiar entre \(a.file) y \(b.file)")
                for (id, points) in new {
                    let delta = ((points - (old[id] ?? points)) * 10).rounded() / 10
                    guard abs(delta) >= 0.1 else { continue }
                    changes += 1
                    if delta < 0 { negative = true }
                    if side == "mine" { mineChanged = true } else { rivalChanged = true }
                }
            }
            if changes >= 2 { manyAtOnce = true }
        }

        #expect(mineChanged, "ningún titular mío cambia")
        #expect(rivalChanged, "ningún titular del rival cambia")
        #expect(manyAtOnce, "ningún paso trae varios jugadores a la vez")
        #expect(negative, "ninguna diferencia negativa")
    }

    @Test("El par «gap» está separado por más de 10 minutos, como una tapa cerrada")
    func gapPairExceedsTenMinutes() throws {
        let gap = try #require(try manifest().sequences["gap"])
        #expect(gap.count == 2)
        #expect((gap.last?.t ?? 0) - (gap.first?.t ?? 0) > 600)
    }

    @Test("La muestra real de scores incluye un partido en juego con status in_game")
    func liveScoresSample() throws {
        let games = try SleeperDecoder.decode([ScoreGame].self, from: MockFixtures.data(named: "scores_rec_live"))
        let live = games.filter { $0.status == "in_game" }
        #expect(!live.isEmpty)
        #expect(live.allSatisfy { $0.metadata?.isInProgress == true })
    }
}
