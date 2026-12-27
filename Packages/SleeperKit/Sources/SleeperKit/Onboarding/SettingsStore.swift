import Foundation

/// Plataforma de la liga activa. El valor crudo es el que se guarda en `SettingsKeys.platform`.
public enum FantasyPlatform: String, Sendable, CaseIterable {
    case sleeper
    case espn
}

/// Claves de `UserDefaults` de `plan.md` §Data (specs 001 y 003). Las usan tanto `UserDefaultsSettingsStore` como
/// los `@AppStorage` de las vistas, así que ambos lados leen y escriben lo mismo (IDs como `String`, versión como `Int`).
public enum SettingsKeys {
    public static let userId = "sleeperUserId"
    public static let username = "sleeperUsername"
    public static let leagueId = "leagueId"
    public static let settingsVersion = "settingsVersion"
    /// Si no está, la plataforma es Sleeper: v0.1 y v0.2 no la escriben.
    public static let platform = "platform"
    public static let espnLeagueId = "espnLeagueId"
    public static let espnTeamId = "espnTeamId"
    public static let espnSeason = "espnSeason"

    /// Versión con la que se guarda Sleeper. Sigue en 1 para que v0.2.0 la lea si alguien baja de versión.
    public static let currentVersion = 1
    /// Versión con la que se guarda ESPN. v0.2.0 no la conoce, así que la ignora y muestra el onboarding (ADR 0008).
    public static let espnVersion = 2
}

/// Dónde se guarda lo que el onboarding elige. Un protocolo para probar el flujo sin tocar `UserDefaults` reales.
@MainActor
public protocol SettingsStoring: AnyObject {
    var userId: String? { get set }
    var username: String? { get set }
    var leagueId: String? { get set }
    var settingsVersion: Int? { get set }
    /// Lo que hay en disco, tal cual. Para saber qué plataforma está activa se usa `platform`.
    var platformRawValue: String? { get set }
    var espnLeagueId: String? { get set }
    var espnTeamId: String? { get set }
    var espnSeason: String? { get set }
}

extension SettingsStoring {
    /// Plataforma activa, o `nil` si en disco hay una que esta versión no conoce.
    ///
    /// Con la versión 1 siempre es Sleeper, diga lo que diga la clave: ESPN solo se guarda con la 2. Pasa cuando
    /// alguien con ESPN baja a v0.2.0 y configura Sleeper, porque esa versión no conoce `platform` y la deja como estaba.
    public var platform: FantasyPlatform? {
        guard settingsVersion != SettingsKeys.currentVersion, let raw = platformRawValue else { return .sleeper }
        return FantasyPlatform(rawValue: raw)
    }

    /// La plataforma activa tiene todo lo que necesita, guardado con una versión conocida: el onboarding se salta al
    /// arrancar. No dice de qué plataforma: quien use sus claves debe mirar antes `platform`.
    /// `espnSeason` no se exige: que falte o sea de otro año no deja sin liga a la persona.
    public var isConfigured: Bool {
        guard settingsVersion == SettingsKeys.currentVersion || settingsVersion == SettingsKeys.espnVersion else {
            return false
        }
        switch platform {
        case .sleeper: return Self.isFilled(userId) && Self.isFilled(leagueId)
        case .espn: return Self.isFilled(espnLeagueId) && Self.isFilled(espnTeamId)
        case nil: return false
        }
    }

    /// Guarda una liga de Sleeper y la deja activa, sin borrar la de ESPN. La versión va al final: es la que hace
    /// que cuente.
    public func save(userId: String, username: String, leagueId: String) {
        self.userId = userId
        self.username = username
        self.leagueId = leagueId
        platformRawValue = FantasyPlatform.sleeper.rawValue
        settingsVersion = SettingsKeys.currentVersion
    }

    /// Guarda una liga de ESPN y la deja activa, sin borrar la de Sleeper. La sesión no va aquí, sino en el Llavero
    /// (ADR 0007).
    public func saveESPN(leagueId: String, teamId: String, season: String) {
        espnLeagueId = leagueId
        espnTeamId = teamId
        espnSeason = season
        platformRawValue = FantasyPlatform.espn.rawValue
        settingsVersion = SettingsKeys.espnVersion
    }

    private static func isFilled(_ value: String?) -> Bool { !(value ?? "").isEmpty }
}

/// Persistencia real: `UserDefaults`, con las mismas claves que leen los `@AppStorage`.
@MainActor
public final class UserDefaultsSettingsStore: SettingsStoring {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var userId: String? {
        get { defaults.string(forKey: SettingsKeys.userId) }
        set { set(newValue, forKey: SettingsKeys.userId) }
    }

    public var username: String? {
        get { defaults.string(forKey: SettingsKeys.username) }
        set { set(newValue, forKey: SettingsKeys.username) }
    }

    public var leagueId: String? {
        get { defaults.string(forKey: SettingsKeys.leagueId) }
        set { set(newValue, forKey: SettingsKeys.leagueId) }
    }

    public var settingsVersion: Int? {
        get { defaults.object(forKey: SettingsKeys.settingsVersion) as? Int }
        set { set(newValue, forKey: SettingsKeys.settingsVersion) }
    }

    public var platformRawValue: String? {
        get { defaults.string(forKey: SettingsKeys.platform) }
        set { set(newValue, forKey: SettingsKeys.platform) }
    }

    public var espnLeagueId: String? {
        get { defaults.string(forKey: SettingsKeys.espnLeagueId) }
        set { set(newValue, forKey: SettingsKeys.espnLeagueId) }
    }

    public var espnTeamId: String? {
        get { defaults.string(forKey: SettingsKeys.espnTeamId) }
        set { set(newValue, forKey: SettingsKeys.espnTeamId) }
    }

    public var espnSeason: String? {
        get { defaults.string(forKey: SettingsKeys.espnSeason) }
        set { set(newValue, forKey: SettingsKeys.espnSeason) }
    }

    private func set(_ value: Any?, forKey key: String) {
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

/// Almacén en memoria para tests y previews.
@MainActor
public final class InMemorySettingsStore: SettingsStoring {
    public var userId: String?
    public var username: String?
    public var leagueId: String?
    public var settingsVersion: Int?
    public var platformRawValue: String?
    public var espnLeagueId: String?
    public var espnTeamId: String?
    public var espnSeason: String?

    public init() {}
}
