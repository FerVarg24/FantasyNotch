import Foundation
import Testing

@testable import SleeperKit

@Suite("AlertSettings: interruptores de los avisos de puntos")
struct AlertSettingsTests {
    /// `UserDefaults` temporal para que ninguna prueba toque las preferencias reales.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "AlertSettingsTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @Test("Con UserDefaults vacío los dos interruptores están activados")
    func bothOnByDefault() throws {
        try withDefaults { defaults in
            #expect(AlertSettings.isEnabled(in: defaults))
            #expect(AlertSettings.includesRival(in: defaults))
        }
    }

    @Test("Las claves son exactamente las del plan, y distintas de las de onboarding")
    func exactKeys() {
        #expect(AlertSettings.enabledKey == "scoringAlertsEnabled")
        #expect(AlertSettings.includeRivalKey == "scoringAlertsIncludeOpponent")
        let onboarding = [
            SettingsKeys.userId, SettingsKeys.username, SettingsKeys.leagueId, SettingsKeys.settingsVersion,
        ]
        #expect(Set(onboarding).isDisjoint(with: [AlertSettings.enabledKey, AlertSettings.includeRivalKey]))
    }

    @Test("Apagar cada interruptor se lee de vuelta, y son independientes")
    func switchesAreIndependent() throws {
        try withDefaults { defaults in
            defaults.set(false, forKey: AlertSettings.enabledKey)
            #expect(!AlertSettings.isEnabled(in: defaults))
            #expect(AlertSettings.includesRival(in: defaults))

            defaults.set(true, forKey: AlertSettings.enabledKey)
            defaults.set(false, forKey: AlertSettings.includeRivalKey)
            #expect(AlertSettings.isEnabled(in: defaults))
            #expect(!AlertSettings.includesRival(in: defaults))
        }
    }

    @Test("Volver a encender un interruptor apagado se aplica en la siguiente lectura, sin reiniciar")
    func changesApplyOnNextRead() throws {
        try withDefaults { defaults in
            defaults.set(false, forKey: AlertSettings.enabledKey)
            #expect(!AlertSettings.isEnabled(in: defaults))
            defaults.set(true, forKey: AlertSettings.enabledKey)
            #expect(AlertSettings.isEnabled(in: defaults))
        }
    }

    @Test("Un valor guardado que no es un Bool (texto, lista, otro número) cae al valor por defecto, nunca a apagado")
    func wrongTypeFallsBackToDefault() throws {
        try withDefaults { defaults in
            defaults.set("no", forKey: AlertSettings.enabledKey)
            defaults.set(["x"], forKey: AlertSettings.includeRivalKey)
            #expect(AlertSettings.isEnabled(in: defaults))
            #expect(AlertSettings.includesRival(in: defaults))

            defaults.set(2, forKey: AlertSettings.enabledKey)
            #expect(AlertSettings.isEnabled(in: defaults))
        }
    }

    @Test("Un 0 o un 1 guardados como número se leen como apagado y encendido (puente de Foundation)")
    func zeroAndOneBridgeToBool() throws {
        try withDefaults { defaults in
            defaults.set(0, forKey: AlertSettings.enabledKey)
            defaults.set(1, forKey: AlertSettings.includeRivalKey)
            #expect(!AlertSettings.isEnabled(in: defaults))
            #expect(AlertSettings.includesRival(in: defaults))
        }
    }

    @Test("Leer no escribe nada ni toca settingsVersion")
    func readingDoesNotWrite() throws {
        try withDefaults { defaults in
            _ = AlertSettings.isEnabled(in: defaults)
            _ = AlertSettings.includesRival(in: defaults)
            #expect(defaults.object(forKey: AlertSettings.enabledKey) == nil)
            #expect(defaults.object(forKey: AlertSettings.includeRivalKey) == nil)
            #expect(defaults.object(forKey: SettingsKeys.settingsVersion) == nil)
        }
    }
}
