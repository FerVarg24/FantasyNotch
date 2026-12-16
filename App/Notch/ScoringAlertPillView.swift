import SleeperKit
import SwiftUI

/// Forma B del aviso (ADR 0006): una píldora bajo el notch. Es el estado `expanded` de DynamicNotchKit con contenido
/// pequeño: el avatar del equipo que anotó y `+6.4 <apellido>`, con los mismos colores, signo y etiqueta de VoiceOver
/// que la forma A (reutiliza sus vistas, así que hereda los contrastes calculados en FN-027).
struct ScoringAlertPillView: View {
    let card: ScoringAlertCard
    let snapshot: MatchupSnapshot?

    var body: some View {
        HStack(spacing: 6) {
            ScoringAlertLeadingView(card: card, snapshot: snapshot)
            ScoringAlertTrailingView(card: card)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NotchText.alertLabel(for: card))
    }
}

/// Contenido del estado `expanded`: la píldora mientras haya un aviso de la forma B y, si no, la vista expandida real.
/// Vive aquí y no en `ExpandedNotchView` para no tocar esa vista.
struct NotchExpandedContainer: View {
    let model: NotchModel
    /// Hover o clic sobre la píldora; `true` si fue hover.
    let onPillInteract: (_ viaHover: Bool) -> Void

    var body: some View {
        Group {
            if let card = model.pillAlert {
                ScoringAlertPillView(card: card, snapshot: model.snapshot)
                    .contentShape(Rectangle())
                    .onHover { if $0 { onPillInteract(true) } }
                    .onTapGesture { onPillInteract(false) }
                    .transition(model.reduceMotion ? .opacity : .scale(scale: 0.7).combined(with: .opacity))
            } else {
                ExpandedNotchView(model: model)
            }
        }
    }
}

#if canImport(SleeperKitMocks)
import SleeperKitMocks

private func pillCard(_ name: String, _ delta: Double, side: ScoringEvent.Side = .mine) -> ScoringAlertCard {
    .event(ScoringEvent(
        leagueId: "preview", week: 7, side: side, playerId: "p", name: name, position: "WR", delta: delta,
        observedAt: Date(timeIntervalSince1970: 0)))
}

private struct PillPreview: View {
    let card: ScoringAlertCard
    var body: some View {
        ScoringAlertPillView(card: card, snapshot: .previewLive)
            .padding(20)
            .background(.black)
            .environment(\.colorScheme, .dark)
    }
}

#Preview("Píldora · anota uno mío") { PillPreview(card: pillCard("Alex Rivera", 6.4)) }
#Preview("Píldora · anota el rival") { PillPreview(card: pillCard("Sam Okafor", 3.0, side: .rival)) }
#Preview("Píldora · corrección") { PillPreview(card: pillCard("Lee Navarro", -2.0)) }
#Preview("Píldora · +N más") { PillPreview(card: .more(2)) }
#endif
