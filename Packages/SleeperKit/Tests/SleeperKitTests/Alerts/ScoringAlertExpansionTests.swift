import Testing

@testable import SleeperKit

@Suite("ScoringAlertExpansion: quién abrió el estado expandido en la forma B")
struct ScoringAlertExpansionTests {
    // MARK: - Abrir la píldora

    @Test("Con el notch en compacto, una tarjeta de B expande por aviso")
    func alertFromCompactExpands() {
        var e = ScoringAlertExpansion()
        #expect(e.alertWillShow(presentation: .compact) == .expandForAlert)
        #expect(e.owner == .alert)
    }

    @Test("Las tarjetas siguientes, con la píldora abierta, solo cambian el contenido: no vuelven a expandir")
    func nextCardOnlySwapsContent() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        #expect(e.alertWillShow(presentation: .expanded) == .swapContent)
        #expect(e.alertWillShow(presentation: .expanded) == .swapContent)
        #expect(e.owner == .alert)
    }

    @Test("Sin notch (presentación oculta) la píldora se rechaza: saldría un panel flotante (spike FN-004)")
    func hiddenRejectsPill() {
        var e = ScoringAlertExpansion()
        #expect(e.alertWillShow(presentation: .hidden) == .ignore)
        #expect(e.owner == .none)
    }

    // MARK: - El usuario ya había expandido

    @Test("Si el usuario ya expandió, el aviso no lo cierra ni lo reemplaza: se ignora")
    func userAlreadyExpandedIgnoresAlert() {
        var e = ScoringAlertExpansion()
        e.userExpanded()
        #expect(e.alertWillShow(presentation: .expanded) == .ignore)
        #expect(e.owner == .user)
    }

    @Test("Un estado expandido sin dueño conocido tampoco se pisa")
    func expandedWithoutOwnerIsNotReplaced() {
        var e = ScoringAlertExpansion()
        #expect(e.alertWillShow(presentation: .expanded) == .ignore)
    }

    // MARK: - Hover o clic durante una tarjeta

    @Test("Un hover sobre la píldora descarta el aviso y deja la vista expandida real; ya es del usuario")
    func hoverOnPillShowsFullView() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        #expect(e.userInteractedWithPill() == .showFullView)
        #expect(e.owner == .user)
    }

    @Test("Después de ese hover, acabar los avisos no cierra la vista que abrió el usuario")
    func finishingAfterUserInteractionDoesNotCollapse() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        _ = e.userInteractedWithPill()
        #expect(e.alertsFinished() == .none)
        #expect(e.owner == .user)
    }

    @Test("Un hover sin píldora (nadie abrió por aviso) no hace nada")
    func interactionWithoutPillDoesNothing() {
        var e = ScoringAlertExpansion()
        #expect(e.userInteractedWithPill() == .none)
        e.userExpanded()
        #expect(e.userInteractedWithPill() == .none)
    }

    @Test("Hover durante los ~0,43 s en que la píldora se abre: pasa a vista grande y las tarjetas siguientes se ignoran")
    func hoverWhileOpening() {
        var e = ScoringAlertExpansion()
        #expect(e.alertWillShow(presentation: .compact) == .expandForAlert)
        #expect(e.userInteractedWithPill() == .showFullView)
        #expect(e.alertWillShow(presentation: .expanded) == .ignore)
    }

    // MARK: - Acabar los avisos

    @Test("Al acabar la última tarjeta vuelve a compacto solo si lo abrió el aviso")
    func collapseOnlyIfAlertOpenedIt() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        #expect(e.alertsFinished() == .collapse)
        #expect(e.owner == .none)

        var u = ScoringAlertExpansion()
        u.userExpanded()
        #expect(u.alertsFinished() == .none)
        #expect(u.owner == .user)
    }

    @Test("Limpiar el aviso mientras la píldora aún se abre también colapsa (el aviso era suyo)")
    func clearWhileOpeningCollapses() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        #expect(e.alertsFinished() == .collapse)
    }

    @Test("Acabar sin haber mostrado nada no hace nada")
    func finishingWithNothingShown() {
        var e = ScoringAlertExpansion()
        #expect(e.alertsFinished() == .none)
    }

    // MARK: - Salida del puntero

    @Test("Con la píldora abierta, sacar el puntero no programa el colapso; con la vista del usuario, sí")
    func pointerExitPolicy() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        #expect(!e.shouldCollapseOnPointerExit())
        _ = e.userInteractedWithPill()
        #expect(e.shouldCollapseOnPointerExit())

        var none = ScoringAlertExpansion()
        #expect(none.shouldCollapseOnPointerExit(), "sin píldora, el comportamiento de siempre")
        none.userExpanded()
        #expect(none.shouldCollapseOnPointerExit())
    }

    // MARK: - Reinicio

    @Test("Volver a compacto u ocultar el notch olvida al dueño; después un aviso vuelve a expandir")
    func presentationChangeResets() {
        var e = ScoringAlertExpansion()
        e.userExpanded()
        e.presentationDidChange(to: .compact)
        #expect(e.owner == .none)
        #expect(e.alertWillShow(presentation: .compact) == .expandForAlert)

        e.presentationDidChange(to: .hidden)
        #expect(e.owner == .none)
    }

    @Test("Pasar a expandido no cambia el dueño (lo decide quien expande)")
    func expandedKeepsOwner() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        e.presentationDidChange(to: .expanded)
        #expect(e.owner == .alert)
    }

    @Test("reset() (close del controlador) olvida al dueño")
    func resetForgetsOwner() {
        var e = ScoringAlertExpansion()
        _ = e.alertWillShow(presentation: .compact)
        e.reset()
        #expect(e.owner == .none)
        #expect(e.alertWillShow(presentation: .compact) == .expandForAlert)
    }
}
