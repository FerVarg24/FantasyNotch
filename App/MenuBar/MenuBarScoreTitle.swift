import SleeperKit

/// Título del `MenuBarExtra` en el idioma del sistema. Con notch el marcador ya está junto al notch y la barra solo
/// muestra el icono (`nil`); sin notch (o con un monitor externo como principal) el marcador va en la barra.
///
/// Con un aviso de puntos en curso y sin notch, el título es el texto de la tarjeta (el mismo que el notch) y, al
/// acabar sus 3 s, vuelve el marcador (spec 002 §Presentación).
enum MenuBarScoreTitle {
    static func text(for snapshot: MatchupSnapshot?, hasNotch: Bool, alert: ScoringAlertCard? = nil) -> String? {
        guard !hasNotch else { return nil }
        if let alert { return alert.displayText }
        guard let snapshot else { return nil }
        let text = NotchText.compact(for: snapshot)
        // El gris de «desactualizado» no es la única señal (DESIGN.md §Colores).
        return snapshot.isStale ? "⚠︎ \(text)" : text
    }
}
