import SleeperKit
import SwiftUI

/// Transición de las tarjetas de aviso: con «Reducir movimiento», un fundido y nada más.
@MainActor
private func alertTransition(_ model: NotchModel) -> AnyTransition {
    model.reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity)
}

/// Zona izquierda del notch: avatar de mi equipo o, durante un aviso, el del equipo que anotó.
struct CompactLeadingView: View {
    let model: NotchModel
    /// `true` si se pidió por hover, `false` por clic.
    let onExpand: (_ viaHover: Bool) -> Void

    var body: some View {
        Group {
            if let card = model.alert {
                ScoringAlertLeadingView(card: card, snapshot: model.snapshot)
                    .transition(alertTransition(model))
            } else {
                TeamAvatarView(url: model.snapshot?.me.avatarURL)
                    .padding(.horizontal, 4)
            }
        }
        .contentShape(Rectangle())
        .onHover { if $0 { onExpand(true) } }
        .onTapGesture { onExpand(false) }
    }
}

/// Zona derecha del notch: `mis – rival` en el color del estado, o "Sin matchup".
struct CompactTrailingView: View {
    let model: NotchModel
    /// `true` si se pidió por hover, `false` por clic.
    let onExpand: (_ viaHover: Bool) -> Void

    var body: some View {
        Group {
            if let card = model.alert {
                ScoringAlertTrailingView(card: card)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(NotchText.alertLabel(for: card))
                    .transition(alertTransition(model))
            } else if let snapshot = model.snapshot {
                HStack(spacing: 3) {
                    // El color gris no es la única señal de datos viejos (DESIGN.md §Colores).
                    if snapshot.isStale { Image(systemName: "wifi.slash") }
                    Text(NotchText.compact(for: snapshot))
                }
                .foregroundStyle(NotchPalette.color(for: ScoreDisplay.tone(for: snapshot)))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(NotchText.summary(for: snapshot))
            } else {
                Text(NotchText.noMatchup)
                    .foregroundStyle(NotchPalette.secondary)
            }
        }
        .font(.caption.weight(.semibold).monospacedDigit())
        .lineLimit(1)
        .padding(.horizontal, model.alert == nil ? 4 : 0)
        .contentShape(Rectangle())
        .onHover { if $0 { onExpand(true) } }
        .onTapGesture { onExpand(false) }
    }
}

#if canImport(SleeperKitMocks)
import SleeperKitMocks

#Preview("Compacta · ganando") {
    let model = NotchModel()
    model.snapshot = .previewLive
    return HStack {
        CompactLeadingView(model: model, onExpand: { _ in })
        CompactTrailingView(model: model, onExpand: { _ in })
    }
    .padding()
    .background(.black)
}

#Preview("Compacta · bye") {
    let model = NotchModel()
    model.snapshot = .previewBye
    return CompactTrailingView(model: model, onExpand: { _ in }).padding().background(.black)
}

#Preview("Compacta · desactualizado") {
    let model = NotchModel()
    model.snapshot = .previewStale
    return CompactTrailingView(model: model, onExpand: { _ in }).padding().background(.black)
}
#endif
