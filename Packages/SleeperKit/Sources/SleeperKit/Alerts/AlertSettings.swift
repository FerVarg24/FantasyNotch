import Foundation

/// Interruptores de los avisos de puntos (`docs/specs/002-scoring-alerts`).
///
/// Las claves son aditivas: no tocan `settingsVersion` ni las de `SettingsKeys`, y una versión anterior de la app
/// simplemente las ignora. Los menús las leen con `@AppStorage` usando estas mismas claves y el mismo valor por
/// defecto (`true`); el resto del código las lee en cada evento, así que un cambio se aplica sin reiniciar.
public enum AlertSettings {
    public static let enabledKey = "scoringAlertsEnabled"
    public static let includeRivalKey = "scoringAlertsIncludeOpponent"

    /// Valor de los dos interruptores cuando no hay nada guardado, o hay algo que no es un `Bool`.
    public static let defaultValue = true

    /// «Avisos de puntos».
    public static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        value(forKey: enabledKey, in: defaults)
    }

    /// «Incluir al rival». Solo tiene efecto mientras los avisos están activados.
    public static func includesRival(in defaults: UserDefaults = .standard) -> Bool {
        value(forKey: includeRivalKey, in: defaults)
    }

    /// Leer no escribe: `object(forKey:)` no registra el valor por defecto en `UserDefaults`.
    private static func value(forKey key: String, in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }
}
