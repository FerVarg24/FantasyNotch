import Foundation
import Testing

@testable import SleeperKit

/// Ajustes por plataforma (ADR 0008): qué cuenta como configurado y qué no se pierde al cambiar de plataforma,
/// actualizar desde v0.2.0 o bajar a ella.
@Suite("SettingsStore por plataforma")
@MainActor
struct SettingsStoreTests {
    /// Corre `body` con el almacén real (sobre un `UserDefaults` temporal) y con el de memoria.
    private func withStores(_ body: (any SettingsStoring) throws -> Void) throws {
        try withDefaults { try body(UserDefaultsSettingsStore(defaults: $0)) }
        try body(InMemorySettingsStore())
    }

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "SettingsStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    /// Lo que escribe el onboarding de v0.2.0, con los nombres de clave literales de esa versión.
    private func writeAsV020(_ defaults: UserDefaults, userId: String = "U1", leagueId: String = "L1") {
        defaults.set(userId, forKey: "sleeperUserId")
        defaults.set("manager_1", forKey: "sleeperUsername")
        defaults.set(leagueId, forKey: "leagueId")
        defaults.set(1, forKey: "settingsVersion")
    }

    /// `isConfigured` tal como lo evalúa v0.2.0, para comprobar qué hará esa versión con lo que escribe esta.
    private func isConfiguredForV020(_ defaults: UserDefaults) -> Bool {
        defaults.object(forKey: "settingsVersion") as? Int == 1
            && !(defaults.string(forKey: "sleeperUserId") ?? "").isEmpty
            && !(defaults.string(forKey: "leagueId") ?? "").isEmpty
    }

    // MARK: - Formato en disco

    @Test("Las claves y las versiones son exactamente las del plan")
    func exactKeysAndVersions() {
        #expect(SettingsKeys.platform == "platform")
        #expect(SettingsKeys.espnLeagueId == "espnLeagueId")
        #expect(SettingsKeys.espnTeamId == "espnTeamId")
        #expect(SettingsKeys.espnSeason == "espnSeason")
        #expect(SettingsKeys.currentVersion == 1)
        #expect(SettingsKeys.espnVersion == 2)
        #expect(FantasyPlatform.sleeper.rawValue == "sleeper")
        #expect(FantasyPlatform.espn.rawValue == "espn")
    }

    @Test("Guardar ESPN escribe sus claves con la versión 2 y no toca leagueId")
    func savingESPNWritesItsKeys() throws {
        try withDefaults { defaults in
            UserDefaultsSettingsStore(defaults: defaults).saveESPN(leagueId: "123", teamId: "4", season: "2026")
            #expect(defaults.string(forKey: "platform") == "espn")
            #expect(defaults.string(forKey: "espnLeagueId") == "123")
            #expect(defaults.string(forKey: "espnTeamId") == "4")
            #expect(defaults.string(forKey: "espnSeason") == "2026")
            #expect(defaults.object(forKey: "settingsVersion") as? Int == 2)
            #expect(defaults.object(forKey: "leagueId") == nil)
        }
    }

    // MARK: - isConfigured por plataforma

    @Test("ESPN con liga, equipo y versión 2 cuenta como configurada")
    func espnIsConfigured() throws {
        try withDefaults { defaults in
            defaults.set("espn", forKey: "platform")
            defaults.set("123", forKey: "espnLeagueId")
            defaults.set("4", forKey: "espnTeamId")
            defaults.set(2, forKey: "settingsVersion")
            let store = UserDefaultsSettingsStore(defaults: defaults)
            #expect(store.isConfigured)
            #expect(store.platform == .espn)
        }
    }

    @Test("ESPN sin liga o sin equipo no está configurada, aunque queden las claves de Sleeper",
        arguments: [(nil, "4"), ("", "4"), ("123", nil), ("123", "")] as [(String?, String?)])
    func espnNeedsLeagueAndTeam(leagueId: String?, teamId: String?) throws {
        try withStores { store in
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            store.espnLeagueId = leagueId
            store.espnTeamId = teamId
            #expect(!store.isConfigured)
        }
    }

    @Test("Sleeper sin usuario o sin liga no está configurado, aunque queden las claves de ESPN")
    func sleeperNeedsUserAndLeague() throws {
        try withStores { store in
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            store.leagueId = ""
            #expect(!store.isConfigured)
            store.leagueId = "L1"
            #expect(store.isConfigured)
            store.userId = nil
            #expect(!store.isConfigured)
        }
    }

    @Test("Sleeper vale con la versión 1 o la 2; sin versión o con otra, ninguna plataforma está configurada")
    func acceptedVersions() throws {
        try withStores { store in
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            store.settingsVersion = 2
            #expect(store.isConfigured)
            for version in [nil, 0, 3, 99] as [Int?] {
                store.settingsVersion = version
                #expect(!store.isConfigured)
            }
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            for version in [nil, 0, 3, 99] as [Int?] {
                store.settingsVersion = version
                #expect(!store.isConfigured)
            }
        }
    }

    @Test("Una plataforma desconocida no se confunde con Sleeper: manda al onboarding")
    func unknownPlatform() throws {
        try withDefaults { defaults in
            let store = UserDefaultsSettingsStore(defaults: defaults)
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            defaults.set("yahoo", forKey: "platform")
            defaults.set(2, forKey: "settingsVersion")
            #expect(store.platform == nil)
            #expect(!store.isConfigured)
        }
    }

    @Test("Sin nada guardado la plataforma es Sleeper y no hay configuración")
    func emptyStore() throws {
        try withStores { store in
            #expect(store.platform == .sleeper)
            #expect(!store.isConfigured)
        }
    }

    // MARK: - Cambio de plataforma

    @Test("Pasar de Sleeper a ESPN y volver no borra las claves de la otra plataforma")
    func switchingKeepsTheOtherPlatform() throws {
        try withStores { store in
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            #expect(store.platform == .espn)
            #expect(store.isConfigured)
            #expect(store.userId == "U1")
            #expect(store.username == "manager_1")
            #expect(store.leagueId == "L1")

            store.save(userId: "U2", username: "manager_2", leagueId: "L2")
            #expect(store.platform == .sleeper)
            #expect(store.isConfigured)
            #expect(store.settingsVersion == 1)
            #expect(store.espnLeagueId == "123")
            #expect(store.espnTeamId == "4")
            #expect(store.espnSeason == "2026")
        }
    }

    // MARK: - Actualizar desde v0.2.0 y volver a ella

    @Test("Una configuración escrita por v0.2.0 sigue configurada, sin onboarding")
    func upgradeFromV020() throws {
        try withDefaults { defaults in
            writeAsV020(defaults)
            let store = UserDefaultsSettingsStore(defaults: defaults)
            #expect(store.platform == .sleeper)
            #expect(AppPhase(store: store) == .running(userId: "U1", leagueId: "L1"))
        }
    }

    @Test("Bajar a v0.2.0: lee la configuración de Sleeper e ignora la de ESPN")
    func downgradeToV020() throws {
        try withDefaults { defaults in
            let store = UserDefaultsSettingsStore(defaults: defaults)
            store.save(userId: "U1", username: "manager_1", leagueId: "L1")
            #expect(isConfiguredForV020(defaults))
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            #expect(!isConfiguredForV020(defaults))
        }
    }

    @Test("ESPN → bajar a v0.2.0 y configurar Sleeper → actualizar: manda Sleeper, lo último que se eligió")
    func sleeperChosenDuringDowngradeWins() throws {
        try withDefaults { defaults in
            let store = UserDefaultsSettingsStore(defaults: defaults)
            store.saveESPN(leagueId: "123", teamId: "4", season: "2026")
            writeAsV020(defaults, userId: "U9", leagueId: "L9")  // no conoce `platform` y la deja en `espn`
            #expect(store.platform == .sleeper)
            #expect(AppPhase(store: store) == .running(userId: "U9", leagueId: "L9"))
        }
    }
}
