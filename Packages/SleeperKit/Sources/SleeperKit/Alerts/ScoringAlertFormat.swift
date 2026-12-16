import Foundation

/// Texto de la tarjeta de aviso: `+6.4 Hurts`, `−2.0 Okafor`. Sin idioma (no hay palabras): lo localizable, como
/// «+N más» o las etiquetas de VoiceOver, vive en la app. Lógica pura, probada con nombres reales de los fixtures.
public enum ScoringAlertFormat {
    /// Signo menos real (U+2212), no el guion ASCII.
    private static let minus = "\u{2212}"

    /// Sufijos que no son apellido. Se comparan sin mayúsculas y sin punto final.
    private static let suffixes: Set<String> = ["jr", "sr", "ii", "iii", "iv"]

    /// Partículas que forman parte del apellido (`St. Brown`, `Van Dyke`).
    private static let particles: Set<String> = ["st.", "st", "van", "von", "de", "del", "der", "di", "du", "la", "le"]

    /// `+6.4` o `−2.0`, con un decimal y sin depender del locale. El signo sale del valor **ya redondeado**: un
    /// `-0.04` es `0.0`, nunca `−0.0`.
    public static func delta(_ value: Double) -> String {
        let tenths = Int((value * 10).rounded())
        guard tenths != 0 else { return "0.0" }
        let magnitude = abs(tenths)
        return "\(tenths < 0 ? minus : "+")\(magnitude / 10).\(magnitude % 10)"
    }

    /// Apellido para la tarjeta. Las defensas (`position == "DEF"`) salen por su código de equipo. Sin sufijos
    /// (`Jr.`, `Sr.`, `II`, `III`, `IV`); un nombre vacío cae al ID del jugador.
    public static func surname(name: String, position: String, playerId: String) -> String {
        if position == "DEF" { return playerId }
        var tokens = name
            .split(whereSeparator: { $0.isWhitespace })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ",")) }
            .filter { !$0.isEmpty }
        while tokens.count > 1, isSuffix(tokens[tokens.count - 1]) { tokens.removeLast() }
        guard let last = tokens.last, !isSuffix(last) else { return playerId }
        if tokens.count >= 3, particles.contains(tokens[tokens.count - 2].lowercased()) {
            return "\(tokens[tokens.count - 2]) \(last)"
        }
        return last
    }

    /// `true` si el cambio me favorece: gana un titular mío o pierde uno del rival. Decide el color de la tarjeta
    /// (verde o rojo); el signo y el avatar siempre acompañan, así que el color no es la única señal.
    public static func favoursMe(_ event: ScoringEvent) -> Bool {
        (event.side == .mine) == (event.delta >= 0)
    }

    /// Texto de la tarjeta: `+6.4 Hurts`.
    public static func text(for event: ScoringEvent) -> String {
        "\(delta(event.delta)) \(surname(name: event.name, position: event.position, playerId: event.playerId))"
    }

    private static func isSuffix(_ token: String) -> Bool {
        suffixes.contains(token.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")))
    }
}
