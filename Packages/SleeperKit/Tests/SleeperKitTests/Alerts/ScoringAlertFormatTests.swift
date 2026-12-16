import Foundation
import Testing

@testable import SleeperKit
@testable import SleeperKitMocks

@Suite("ScoringAlertFormat: texto de la tarjeta")
struct ScoringAlertFormatTests {
    private static let minus = "\u{2212}"

    private static func event(_ name: String, _ delta: Double, position: String = "WR", id: String = "1") -> ScoringEvent {
        ScoringEvent(
            leagueId: "L1", week: 12, side: .mine, playerId: id, name: name, position: position, delta: delta,
            observedAt: Date(timeIntervalSince1970: 0))
    }

    // MARK: - Diferencia con signo

    @Test("+6.4 y −2.0: un decimal y signo menos real (U+2212), sin depender del locale")
    func signedDelta() {
        #expect(ScoringAlertFormat.delta(6.4) == "+6.4")
        #expect(ScoringAlertFormat.delta(-2.0) == "\(Self.minus)2.0")
        #expect(ScoringAlertFormat.delta(14.5) == "+14.5")
        #expect(ScoringAlertFormat.delta(100) == "+100.0")
        #expect(!ScoringAlertFormat.delta(-2.0).contains("-"), "no es el guion ASCII")
    }

    @Test("Redondea a un decimal y el signo sale del valor ya redondeado: nunca «−0.0»")
    func neverMinusZero() {
        #expect(ScoringAlertFormat.delta(-0.04) == "0.0")
        #expect(ScoringAlertFormat.delta(0.04) == "0.0")
        #expect(ScoringAlertFormat.delta(0) == "0.0")
        #expect(ScoringAlertFormat.delta(-0.05) == "\(Self.minus)0.1")
        #expect(ScoringAlertFormat.delta(6.44) == "+6.4")
        #expect(ScoringAlertFormat.delta(6.46) == "+6.5")
        #expect(ScoringAlertFormat.delta(-1.26) == "\(Self.minus)1.3")
    }

    // MARK: - Apellido

    @Test("Apellido sin sufijos Jr., Sr., II, III, IV, con nombres reales de los fixtures")
    func surnameWithRealFixtureNames() async throws {
        let players = try await MockSleeperAPI().players()
        let byName = Dictionary(players.values.compactMap { p in p.fullName.map { ($0, p) } }, uniquingKeysWith: { a, _ in a })
        for (full, expected) in [
            ("Odell Beckham Jr.", "Beckham"), ("Chris Godwin Jr.", "Godwin"), ("Aaron Jones Sr.", "Jones"),
        ] {
            let player = try #require(byName[full], "\(full) debe existir en los fixtures")
            #expect(ScoringAlertFormat.surname(name: full, position: player.position ?? "", playerId: player.playerId) == expected)
        }
    }

    @Test("Todos los jugadores de los fixtures dan un apellido no vacío, sin sufijo ni espacios")
    func everyFixturePlayerHasASurname() async throws {
        let players = try await MockSleeperAPI().players()
        for player in players.values {
            let label = ScoringAlertFormat.surname(
                name: player.fullName ?? player.playerId, position: player.position ?? "", playerId: player.playerId)
            #expect(!label.isEmpty)
            #expect(!label.hasSuffix("."), "\(label) conserva un sufijo con punto: \(player.fullName ?? "")")
            #expect(label != "Jr" && label != "Sr" && label != "II" && label != "III")
        }
    }

    @Test("Las defensas salen por su código (el nombre de un DEF no es un apellido)")
    func defenseUsesTeamCode() async throws {
        let players = try await MockSleeperAPI().players()
        let defenses = players.values.filter { $0.position == "DEF" }
        #expect(!defenses.isEmpty, "los fixtures traen defensas")
        for d in defenses {
            #expect(ScoringAlertFormat.surname(name: d.fullName ?? d.playerId, position: "DEF", playerId: d.playerId) == d.playerId)
        }
        #expect(ScoringAlertFormat.surname(name: "Pittsburgh Steelers", position: "DEF", playerId: "PIT") == "PIT")
    }

    @Test("Sintéticos: sufijos romanos, partículas, una sola palabra, espacios y nombre vacío",
        arguments: [
            ("Kenneth Walker III", "Walker"), ("Marvin Harrison II", "Harrison"), ("Patrick Surtain IV", "Surtain"),
            ("Michael Pittman Jr", "Pittman"), ("Amon-Ra St. Brown", "St. Brown"), ("Ja'Marr Chase", "Chase"),
            ("Justin Fitzgerald-Smithson", "Fitzgerald-Smithson"), ("Hurts", "Hurts"),
            ("  Alex   Rivera  ", "Rivera"), ("Beckham, Jr.", "Beckham"), ("Joe Van Dyke", "Van Dyke"),
        ])
    func syntheticSurnames(name: String, expected: String) {
        #expect(ScoringAlertFormat.surname(name: name, position: "WR", playerId: "X") == expected)
    }

    @Test("Un nombre vacío cae al ID del jugador, no a una cadena vacía")
    func emptyNameFallsBackToId() {
        #expect(ScoringAlertFormat.surname(name: "", position: "RB", playerId: "4046") == "4046")
        #expect(ScoringAlertFormat.surname(name: "   ", position: "RB", playerId: "4046") == "4046")
    }

    @Test("Un nombre que es solo un sufijo («Jr.», «III») tampoco es un apellido: cae al ID")
    func suffixOnlyNameFallsBackToId() {
        #expect(ScoringAlertFormat.surname(name: "Jr.", position: "WR", playerId: "9") == "9")
        #expect(ScoringAlertFormat.surname(name: "III", position: "WR", playerId: "9") == "9")
    }

    // MARK: - Texto de la tarjeta

    @Test("Texto de la tarjeta: «+6.4 Hurts», «−2.0 Okafor» y las defensas por código")
    func cardText() {
        #expect(ScoringAlertFormat.text(for: Self.event("Jalen Hurts", 6.4, position: "QB")) == "+6.4 Hurts")
        #expect(ScoringAlertFormat.text(for: Self.event("Sam Okafor Jr.", -2.0)) == "\(Self.minus)2.0 Okafor")
        #expect(ScoringAlertFormat.text(for: Self.event("Pittsburgh Steelers", 3.0, position: "DEF", id: "PIT")) == "+3.0 PIT")
    }

    // MARK: - A quién favorece

    @Test("Verde si favorece al usuario (gana uno mío o pierde uno del rival); rojo si favorece al rival")
    func favoursMe() {
        func e(_ side: ScoringEvent.Side, _ delta: Double) -> ScoringEvent {
            ScoringEvent(leagueId: "L", week: 1, side: side, playerId: "p", name: "N", position: "WR", delta: delta, observedAt: Date(timeIntervalSince1970: 0))
        }
        #expect(ScoringAlertFormat.favoursMe(e(.mine, 6.4)))
        #expect(!ScoringAlertFormat.favoursMe(e(.mine, -2)), "mi jugador pierde puntos")
        #expect(!ScoringAlertFormat.favoursMe(e(.rival, 3)), "anota uno del rival")
        #expect(ScoringAlertFormat.favoursMe(e(.rival, -3)), "al rival le corrigen puntos")
    }
}
