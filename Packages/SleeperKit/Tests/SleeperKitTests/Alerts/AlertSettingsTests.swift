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

    // MARK: - Forma del aviso (ADR 0006)

    @Test("Con UserDefaults vacío la forma es zonas (A)")
    func formDefaultsToZones() throws {
        try withDefaults { defaults in
            #expect(AlertSettings.form(in: defaults) == .zones)
            #expect(AlertForm.default == .zones)
        }
    }

    @Test("La clave y los valores de texto son estables")
    func formKeyAndRawValuesAreStable() {
        #expect(AlertSettings.formKey == "scoringAlertForm")
        #expect(AlertForm.zones.rawValue == "zones")
        #expect(AlertForm.pill.rawValue == "pill")
        #expect(Set(AlertForm.allCases) == [.zones, .pill])
    }

    @Test("Un valor guardado se lee de vuelta, y cambiarlo se aplica en la siguiente lectura, sin caché")
    func formChangesApplyOnNextRead() throws {
        try withDefaults { defaults in
            defaults.set(AlertForm.pill.rawValue, forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .pill)
            defaults.set(AlertForm.zones.rawValue, forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .zones)
        }
    }

    @Test("Un valor desconocido o de otro tipo cae a zonas: nunca a píldora ni a apagado")
    func unknownFormFallsBackToZones() throws {
        try withDefaults { defaults in
            defaults.set("banner", forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .zones)
            defaults.set("", forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .zones)
            defaults.set(7, forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .zones)
            defaults.set(["pill"], forKey: AlertSettings.formKey)
            #expect(AlertSettings.form(in: defaults) == .zones)
            #expect(AlertSettings.isEnabled(in: defaults))
        }
    }

    @Test("La clave de la forma es distinta de las demás y leerla no escribe ni toca settingsVersion")
    func formKeyIsIndependentAndReadingDoesNotWrite() throws {
        let others = [
            AlertSettings.enabledKey, AlertSettings.includeRivalKey, SettingsKeys.userId, SettingsKeys.username,
            SettingsKeys.leagueId, SettingsKeys.settingsVersion,
        ]
        #expect(!others.contains(AlertSettings.formKey))
        try withDefaults { defaults in
            _ = AlertSettings.form(in: defaults)
            #expect(defaults.object(forKey: AlertSettings.formKey) == nil)
            #expect(defaults.object(forKey: SettingsKeys.settingsVersion) == nil)
        }
    }
}
