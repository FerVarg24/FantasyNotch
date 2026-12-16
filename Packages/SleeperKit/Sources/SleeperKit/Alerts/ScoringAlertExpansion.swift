/// Quién abrió el estado `expanded` del notch, para la forma B del aviso (la píldora, ADR 0006).
///
/// La píldora y la vista expandida comparten el único estado `expanded` de DynamicNotchKit, así que hay que saber
/// **por qué** está expandido: si lo abrió el aviso, al acabar se cierra; si lo abrió la persona (hover o clic), el
/// aviso no lo cierra ni lo reemplaza. Lógica pura: no cambia `NotchPresentationMachine`; cada evento devuelve la
/// acción que el controlador debe ejecutar.
public struct ScoringAlertExpansion: Sendable, Equatable {
    public enum Owner: Sendable, Equatable {
        /// Nadie: compacto u oculto.
        case none
        /// Lo abrió una tarjeta de aviso (la píldora).
        case alert
        /// Lo abrió la persona con hover o clic (la vista grande).
        case user
    }

    public enum Action: Sendable, Equatable {
        /// No hacer nada.
        case none
        /// No mostrar la tarjeta: con la vista de la persona abierta, o sin notch, no se muestra ningún aviso.
        case ignore
        /// Expandir el notch para mostrar la píldora.
        case expandForAlert
        /// Ya está expandido por aviso: solo cambiar el contenido de la píldora.
        case swapContent
        /// Volver a compacto: el aviso abrió el estado y ya no quedan tarjetas.
        case collapse
        /// Cambiar la píldora por la vista expandida real, sin cambiar de estado.
        case showFullView
    }

    public private(set) var owner: Owner = .none

    public init() {}

    /// Una tarjeta de la forma B quiere mostrarse con el notch en `presentation`.
    public mutating func alertWillShow(presentation: NotchPresentation) -> Action {
        switch presentation {
        case .hidden:
            // Sin notch, `expand()` dibuja un panel flotante (spike FN-004): la píldora no existe ahí.
            return .ignore
        case .compact:
            owner = .alert
            return .expandForAlert
        case .expanded:
            return owner == .alert ? .swapContent : .ignore
        }
    }

    /// Se acabaron las tarjetas (o se pidió limpiarlas). Colapsa solo si el aviso abrió el estado.
    public mutating func alertsFinished() -> Action {
        guard owner == .alert else { return .none }
        owner = .none
        return .collapse
    }

    /// Hover o clic sobre la píldora: la persona quiere la vista grande. Desde ese momento el estado es suyo.
    public mutating func userInteractedWithPill() -> Action {
        guard owner == .alert else { return .none }
        owner = .user
        return .showFullView
    }

    /// La persona expandió con hover o clic sobre las zonas compactas, sin aviso en pantalla.
    public mutating func userExpanded() {
        owner = .user
    }

    /// El controlador cambió de presentación. Volver a compacto u ocultar olvida al dueño; expandir no lo cambia
    /// (lo decide quien expande).
    public mutating func presentationDidChange(to presentation: NotchPresentation) {
        if presentation != .expanded { owner = .none }
    }

    /// El puntero salió del notch expandido. Con la píldora abierta no se programa el colapso (se cerrará sola al
    /// acabar la última tarjeta); con la vista de la persona, o sin píldora, sí.
    public func shouldCollapseOnPointerExit() -> Bool {
        owner != .alert
    }

    /// Cierre del controlador.
    public mutating func reset() {
        owner = .none
    }
}
