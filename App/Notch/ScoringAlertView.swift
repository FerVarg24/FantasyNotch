import AppKit
import SleeperKit
import SwiftUI

/// Tarjeta de aviso de puntos, forma A (ADR 0006): las dos zonas compactas cambian de contenido y la derecha crece
/// hacia el lado. Zona izquierda: avatar del equipo que anotó con un aro del color del cambio. Zona derecha:
/// `+6.4 Apellido` en una cápsula (verde si favorece al usuario, rojo si favorece al rival) o `+N más`.
enum ScoringAlertMetrics {
    /// Tope de ancho del texto de la tarjeta. El espacio libre en la barra de menús cambia con cada Mac (en el spike
    /// FN-022 eran 218 pt con 7 iconos), así que se limita y se trunca el apellido.
    static let maxTextWidth: CGFloat = 140
    static let horizontalPadding: CGFloat = 6

    /// Ancho del texto de una tarjeta: el ideal si cabe, el tope si no. Se mide con la misma fuente de la vista y se
    /// fija con `.frame(width:)`, porque `NotchView` envuelve el compacto en `.fixedSize()` y un `maxWidth` no
    /// trunca: dejaría el texto desbordado en vez de acabar en «…».
    static func textWidth(_ text: String) -> CGFloat { min(idealTextWidth(text), maxTextWidth) }

    /// Ancho que ocuparía el texto sin tope. Si supera `maxTextWidth`, la tarjeta lo trunca con «…».
    static func idealTextWidth(_ text: String) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.preferredFont(forTextStyle: .caption1).pointSize, weight: .bold)
        return ceil(NSAttributedString(string: text, attributes: [.font: font]).size().width) + 2
    }
}

extension ScoringAlertCard {
    /// Texto visible de la tarjeta.
    var displayText: String {
        switch self {
        case .event(let event): ScoringAlertFormat.text(for: event)
        case .more(let n): NotchText.more(n)
        }
    }

    var tone: ScoreTone? {
        guard case .event(let event) = self else { return nil }
        return ScoringAlertFormat.favoursMe(event) ? .winning : .losing
    }
}

struct ScoringAlertLeadingView: View {
    let card: ScoringAlertCard
    let snapshot: MatchupSnapshot?

    private var avatarURL: URL? {
        guard case .event(let event) = card else { return nil }
        return event.side == .mine ? snapshot?.me.avatarURL : snapshot?.opponent?.avatarURL
    }

    var body: some View {
        TeamAvatarView(url: avatarURL, size: 18)
            .overlay(Circle().stroke(card.tone.map { NotchPalette.color(for: $0) } ?? NotchPalette.secondary, lineWidth: 2))
            .padding(.horizontal, 4)
    }
}

struct ScoringAlertTrailingView: View {
    let card: ScoringAlertCard

    var body: some View {
        let color = card.tone.map { NotchPalette.color(for: $0) } ?? NotchPalette.secondary
        let text = card.displayText
        Text(text)
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: ScoringAlertMetrics.textWidth(text), alignment: .leading)
            .padding(.horizontal, ScoringAlertMetrics.horizontalPadding)
            .padding(.vertical, 1)
            .background(Capsule().fill(color.opacity(0.22)))
            .padding(.horizontal, 4)
    }
}

#if canImport(SleeperKitMocks)
import SleeperKitMocks

private func previewEvent(_ name: String, _ delta: Double, side: ScoringEvent.Side = .mine, position: String = "WR") -> ScoringAlertCard {
    .event(ScoringEvent(
        leagueId: "preview", week: 7, side: side, playerId: "p", name: name, position: position, delta: delta,
        observedAt: Date(timeIntervalSince1970: 0)))
}

private struct AlertPreview: View {
    let card: ScoringAlertCard
    var body: some View {
        HStack(spacing: 40) {
            ScoringAlertLeadingView(card: card, snapshot: .previewLive)
            ScoringAlertTrailingView(card: card)
        }
        .padding()
        .background(.black)
        .environment(\.colorScheme, .dark)
    }
}

#Preview("Aviso · anota uno mío") { AlertPreview(card: previewEvent("Alex Rivera", 6.4)) }
#Preview("Aviso · anota el rival") { AlertPreview(card: previewEvent("Sam Okafor", 3.0, side: .rival)) }
#Preview("Aviso · corrección") { AlertPreview(card: previewEvent("Lee Navarro", -2.0)) }
#Preview("Aviso · apellido largo") { AlertPreview(card: previewEvent("Christopher Fitzgerald-Smithson", 14.5)) }
#Preview("Aviso · defensa") { AlertPreview(card: previewEvent("Pittsburgh Steelers", 3.0, position: "DEF")) }
#Preview("Aviso · +N más") { AlertPreview(card: .more(2)) }
#endif
