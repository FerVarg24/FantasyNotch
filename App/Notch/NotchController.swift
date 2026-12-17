import AppKit
import Combine
import DynamicNotchKit
import SleeperKit
import SwiftUI

/// Muestra, actualiza y cierra la notch con DynamicNotchKit (docs/spikes/004-dynamicnotchkit.md).
///
/// - Una sola instancia de `DynamicNotch`: cada una escucha cambios de pantalla y nunca se libera.
/// - Pantalla de la barra de menús (`screens[0]`), nunca `NSScreen.main`.
/// - La librería no expande por hover/clic: las vistas llaman a `expand()` y al salir el puntero se
///   vuelve a compacto.
/// - Sin notch `compact()` no muestra nada (fallback en la barra de menús: FN-011).
/// - Avisos de puntos (forma A, ADR 0006): `showAlert(_:)` cambia las zonas compactas por una tarjeta y
///   `clearAlert()` las devuelve al marcador. Quién decide qué tarjeta y cuándo es el presentador (FN-028).
@MainActor
final class NotchController {
    var presentation: NotchPresentation { machine.presentation }

    private var machine = NotchPresentationMachine()

    private let model = NotchModel()
    private let screen: @MainActor () -> NSScreen
    private var notch: DynamicNotch<AnyView, AnyView, AnyView>?
    private var collapseTask: Task<Void, Never>?
    private var transition: Task<Void, Never>?
    private var hoverObserver: AnyCancellable?
    /// Posición del puntero cuando salió la tarjeta, para no tomar como hover el crecimiento de la zona bajo un
    /// puntero quieto (la zona derecha pasa de ~67 a ~140 pt).
    private var pointerWhenAlertShown: NSPoint?

    /// Se llama tras cada cambio de presentación (mostrar, expandir, colapsar, cerrar). El presentador de avisos
    /// (FN-028) lo usa para saber que el usuario expandió y descartar la cola.
    var onPresentationChange: ((NotchPresentation) -> Void)?

    /// Hover o clic de la persona descartó el aviso que había en pantalla (forma A o B): el presentador de avisos
    /// (FN-028) descarta la cola. No se llama cuando el aviso se cierra solo.
    var onAlertDismissedByUser: (() -> Void)?

    var isShowingAlert: Bool { model.alert != nil || model.pillAlert != nil }

    /// Quién abrió el estado `expanded`: el aviso (la píldora) o la persona. Ver `ScoringAlertExpansion`.
    private var expansion = ScoringAlertExpansion()
    /// Sube cada vez que cambia el contenido de la píldora. El `pillAlert = nil` que se aplaza hasta que acaba el
    /// colapso solo vale si no llegó otra tarjeta mientras tanto: si no, borraría la nueva y quedaría la vista grande.
    private var pillGeneration = 0

    init(screen: @escaping @MainActor () -> NSScreen = { NSScreen.screens[0] }) {
        self.screen = screen
    }

    /// Muestra el snapshot en compacto o, si ya está visible, solo actualiza los valores.
    func show(_ snapshot: MatchupSnapshot) {
        model.snapshot = snapshot
        if let target = machine.show() {
            move(to: target)
            onPresentationChange?(target)
        }
    }

    /// Muestra la tarjeta en la forma pedida (la elige el presentador, FN-028). Devuelve `false` y no hace nada si no
    /// se puede: con la vista expandida de la persona abierta, o sin notch, no se muestra ningún aviso (spec 002).
    ///
    /// - `.zones`: cambia las zonas compactas por la tarjeta, al instante.
    /// - `.pill`: expande el notch con la píldora; la tarjeta es visible unos 0,43 s **después** (animación de la
    ///   librería). Los 3 s por tarjeta los cuenta el presentador desde que es visible.
    @discardableResult
    func showAlert(_ card: ScoringAlertCard, form: AlertForm = .zones) -> Bool {
        switch form {
        case .zones: return showZonesAlert(card)
        case .pill: return showPillAlert(card)
        }
    }

    /// Como `showAlert`, pero vuelve cuando la tarjeta **ya es visible**: con la píldora, al acabar la transición de
    /// la librería (~0,43 s; ~0,05 s con «Reducir movimiento»). Es lo que usa el presentador para contar los 3 s.
    func showAlertWhenVisible(_ card: ScoringAlertCard, form: AlertForm) async -> Bool {
        guard showAlert(card, form: form) else { return false }
        if form == .pill { await transition?.value }
        return true
    }

    private func showZonesAlert(_ card: ScoringAlertCard) -> Bool {
        // Cambio de forma B a A a mitad de un carrusel (la forma se lee en cada tarjeta): se cierra la píldora, que
        // deja la máquina en compacto al instante, y la tarjeta sale en las zonas.
        if expansion.owner == .alert { clearAlert() }
        guard machine.presentation == .compact else { return false }
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        pointerWhenAlertShown = NSEvent.mouseLocation
        withAnimation(Self.alertAnimation(reduceMotion: model.reduceMotion)) { model.alert = card }
        return true
    }

    private func showPillAlert(_ card: ScoringAlertCard) -> Bool {
        var next = expansion
        let action = next.alertWillShow(presentation: machine.presentation)
        guard action != .ignore else { return false }
        expansion = next
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        pointerWhenAlertShown = NSEvent.mouseLocation
        if model.alert != nil { clearZonesAlert() }
        pillGeneration += 1
        switch action {
        case .expandForAlert:
            // El contenido va antes que la expansión; la expansión la abre el aviso, no la persona, así que no se
            // avisa por `onPresentationChange`: el presentador descartaría su propio carrusel.
            model.pillAlert = card
            collapseTask?.cancel()
            if let target = machine.expand(viaHover: false, now: Date()) { move(to: target) }
        case .swapContent:
            withAnimation(Self.alertAnimation(reduceMotion: model.reduceMotion)) { model.pillAlert = card }
        default:
            break
        }
        return true
    }

    /// Devuelve el notch al marcador. Con la forma B, colapsa solo si el estado `expanded` lo abrió el aviso.
    func clearAlert() {
        clearZonesAlert()
        // Se mira el dueño y no solo `pillAlert`: con el estado abierto por el aviso y sin tarjeta (un `clearAlert()`
        // anterior ya la borró) hay que colapsar igual, o el notch se queda expandido.
        guard model.pillAlert != nil || expansion.owner == .alert else { return }
        switch expansion.alertsFinished() {
        case .collapse:
            // Se colapsa primero y se quita la tarjeta después: si no, la vista grande se vería un instante.
            if let target = machine.collapse(now: Date()) { move(to: target) }
            let finished = transition
            let generation = pillGeneration
            Task { [weak self] in
                await finished?.value
                guard let self, self.pillGeneration == generation else { return }
                self.model.pillAlert = nil
            }
        default:
            withAnimation(Self.alertAnimation(reduceMotion: model.reduceMotion)) { model.pillAlert = nil }
        }
    }

    private func clearZonesAlert() {
        guard model.alert != nil else { return }
        withAnimation(Self.alertAnimation(reduceMotion: model.reduceMotion)) { model.alert = nil }
    }

    /// Hover o clic de la persona sobre la píldora: pasa a la vista expandida real sin cambiar de estado.
    private func pillInteracted(viaHover: Bool) {
        if viaHover, pointerHasNotMovedSinceAlert() { return }
        guard expansion.userInteractedWithPill() == .showFullView else { return }
        // Sin animación a propósito: quitar la píldora con la transición `.scale`/`.opacity` mientras el puntero está
        // encima hace que SwiftUI no entregue la siguiente salida del puntero (`isHovering` se queda en `true` y el
        // notch no vuelve a compacto, así que el presentador de avisos sigue suprimido). Medido en el arnés de FN-028:
        // sin animación, la primera salida colapsa; con ella, solo la segunda.
        model.pillAlert = nil
        onAlertDismissedByUser?()
    }

    /// Resorte suave al estilo de macOS (`.smooth`, elegido en el spike FN-022). Con «Reducir movimiento» no hay
    /// animación propia: la tarjeta cambia con un fundido. La librería sigue animando el ancho de las zonas por su
    /// cuenta (`NotchView.swift:76`) y no consulta ese ajuste.
    private static func alertAnimation(reduceMotion: Bool) -> Animation? { reduceMotion ? nil : .smooth }

    /// Consume el flujo del poller hasta que se cancele la tarea o termine el stream.
    func run(_ snapshots: AsyncStream<MatchupSnapshot>) async {
        for await snapshot in snapshots { show(snapshot) }
    }

    /// El clic siempre expande; el hover se ignora justo después de colapsar.
    func expand(viaHover: Bool = false) {
        if viaHover, model.alert != nil, pointerHasNotMovedSinceAlert() { return }
        collapseTask?.cancel()
        if let target = machine.expand(viaHover: viaHover, now: Date()) {
            let hadAlert = model.alert != nil
            clearZonesAlert()
            expansion.userExpanded()
            move(to: target)
            onPresentationChange?(target)
            if hadAlert { onAlertDismissedByUser?() }
        }
    }

    func collapse() {
        collapseTask?.cancel()
        if let target = machine.collapse(now: Date()) {
            expansion.presentationDidChange(to: target)
            move(to: target)
            onPresentationChange?(target)
        }
    }

    func close() {
        collapseTask?.cancel()
        if let target = machine.close() {
            model.alert = nil
            model.pillAlert = nil
            expansion.reset()
            move(to: target)
            onPresentationChange?(target)
        }
    }

    /// Un hover sin que el puntero se haya movido desde que salió la tarjeta es la zona creciendo bajo él, no una
    /// persona que quiere expandir: no se descarta el aviso. Un clic siempre expande.
    private func pointerHasNotMovedSinceAlert() -> Bool {
        guard let start = pointerWhenAlertShown else { return false }
        let now = NSEvent.mouseLocation
        return hypot(now.x - start.x, now.y - start.y) < 2
    }

    private func hoverChanged(_ inside: Bool) {
        // Todo clic va precedido de un hover: si la librería recreó el panel fuera de `move()` (cambio de pantallas,
        // riesgo 1 del spike FN-004), el panel nuevo recupera aquí la política de foco antes de recibir el clic.
        if inside, let notch { Self.keepFocusInOtherApps(notch) }
        collapseTask?.cancel()
        guard machine.shouldCollapseOnHoverChange(inside: inside), expansion.shouldCollapseOnPointerExit() else { return }
        // Pequeña espera para no cerrar si el puntero solo cruza un borde.
        collapseTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.collapse()
        }
    }

    /// Encadena las transiciones: cada `await` de DynamicNotchKit tarda ~0.4 s.
    private func move(to target: NotchPresentation) {
        let previous = transition
        transition = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            let notch = self.makeNotchIfNeeded()
            let screen = self.screen()
            notch.transitionConfiguration = Self.transitionConfiguration()
            Self.keepFocusInOtherApps(notch)
            switch target {
            case .compact: await notch.compact(on: screen)
            case .expanded: await notch.expand(on: screen)
            case .hidden: await notch.hide()
            }
            // `compact()` y `expand()` crean la ventana si no existía (tras un `hide()` se destruye): se reaplica.
            Self.keepFocusInOtherApps(notch)
        }
    }

    /// El panel de DynamicNotchKit declara `canBecomeKey = true`: con el valor por defecto, un clic en el notch lo
    /// vuelve ventana clave y activa la app, y lo que la persona escriba después en otra app llega aquí y se pierde
    /// (medido en FN-027: 3 de 3 teclas desviadas; con `becomesKeyOnlyIfNeeded`, 0 y 10 de 10 clics sin activar la
    /// app). El panel solo pasa a ser clave si una vista lo necesita, y el notch no tiene campos de texto.
    private static func keepFocusInOtherApps(_ notch: DynamicNotch<AnyView, AnyView, AnyView>) {
        (notch.windowController?.window as? NSPanel)?.becomesKeyOnlyIfNeeded = true
    }

    /// Con «Reducir movimiento» las transiciones son instantáneas (DESIGN.md §Accesibilidad). Se lee en cada
    /// transición, así que un cambio en Ajustes del Sistema se aplica sin reiniciar la app.
    private static func transitionConfiguration() -> DynamicNotchTransitionConfiguration {
        guard NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            return DynamicNotchTransitionConfiguration()
        }
        let instant = Animation.linear(duration: 0.001)
        return DynamicNotchTransitionConfiguration(
            openingAnimation: instant, closingAnimation: instant, conversionAnimation: instant,
            skipIntermediateHides: true)
    }

    private func makeNotchIfNeeded() -> DynamicNotch<AnyView, AnyView, AnyView> {
        if let notch { return notch }
        let model = model
        let notch = DynamicNotch<AnyView, AnyView, AnyView>(hoverBehavior: .all) {
            AnyView(
                NotchExpandedContainer(model: model) { [weak self] in self?.pillInteracted(viaHover: $0) }
                    .environment(\.colorScheme, .dark))
        } compactLeading: {
            AnyView(
                CompactLeadingView(model: model) { [weak self] in self?.expand(viaHover: $0) }
                    .environment(\.colorScheme, .dark))
        } compactTrailing: {
            AnyView(
                CompactTrailingView(model: model) { [weak self] in self?.expand(viaHover: $0) }
                    .environment(\.colorScheme, .dark))
        }
        // `isHovering` cubre todo el contenedor en cualquier estado (spike FN-004).
        hoverObserver = notch.$isHovering.removeDuplicates().sink { [weak self] inside in
            MainActor.assumeIsolated { self?.hoverChanged(inside) }
        }
        self.notch = notch
        return notch
    }
}
