import Foundation

/// Forma en que se muestra la tarjeta de un aviso de puntos (ADR 0006).
///
/// El valor de texto es el que se guarda en `UserDefaults`, así que es estable: no renombrar los casos.
public enum AlertForm: String, CaseIterable, Sendable {
    /// Forma A: texto en las zonas compactas a los lados del notch.
    case zones
    /// Forma B: píldora bajo el notch.
    case pill

    /// Forma cuando no hay nada guardado, o lo guardado no se reconoce. Es A por propuesta del agente en el ADR 0006,
    /// pendiente de que el humano la confirme; si cambia, es solo esta línea.
    public static let `default`: AlertForm = .zones
}

/// Interruptores de los avisos de puntos (`docs/specs/002-scoring-alerts`).
///
/// Las claves son aditivas: no tocan `settingsVersion` ni las de `SettingsKeys`, y una versión anterior de la app
/// simplemente las ignora. Los menús las leen con `@AppStorage` usando estas mismas claves y el mismo valor por
/// defecto (`true`); el resto del código las lee en cada evento, así que un cambio se aplica sin reiniciar.
public enum AlertSettings {
    public static let enabledKey = "scoringAlertsEnabled"
    public static let includeRivalKey = "scoringAlertsIncludeOpponent"

    public static let formKey = "scoringAlertForm"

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

    /// «Forma del aviso». Se lee en cada tarjeta, sin caché; un valor desconocido cae a `AlertForm.default`, nunca a
    /// apagado.
    public static func form(in defaults: UserDefaults = .standard) -> AlertForm {
        (defaults.object(forKey: formKey) as? String).flatMap(AlertForm.init(rawValue:)) ?? AlertForm.default
    }

    /// Leer no escribe: `object(forKey:)` no registra el valor por defecto en `UserDefaults`.
    private static func value(forKey key: String, in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }
}
