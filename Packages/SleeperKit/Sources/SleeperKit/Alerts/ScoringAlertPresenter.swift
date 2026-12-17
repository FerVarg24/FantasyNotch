import Foundation
import os

/// Avisos de puntos de la spec 002: toma cada snapshot, detecta los cambios, los encola y muestra una tarjeta cada
/// 3 s. Quién la dibuja (el notch o el título de la barra de menús) lo decide quien lo crea con `show` y `finish`.
///
/// - Cada snapshot pasa **siempre** por el detector, aunque los avisos estén apagados o la persona tenga la vista
///   expandida: si se saltara alguno, al volver se compararía con una base vieja y saldría una ráfaga de golpe.
///   El filtrado va después, con los eventos ya calculados.
/// - Los ajustes se leen en cada evento (avisos y rival) y en cada tarjeta (avisos, rival y forma), así que un
///   cambio en el menú aplica sin reiniciar.
/// - Un presentador por liga: al cambiar de liga se crea otro, con detector y cola nuevos, y no sale ningún aviso
///   con el primer snapshot.
@MainActor
public final class ScoringAlertPresenter {
    /// Los tres ajustes de los avisos (`AlertSettings`), tal como están en este momento.
    public struct Preferences: Equatable, Sendable {
        public var enabled: Bool
        public var includeRival: Bool
        public var form: AlertForm

        public init(enabled: Bool, includeRival: Bool, form: AlertForm) {
            self.enabled = enabled
            self.includeRival = includeRival
            self.form = form
        }

        /// Lee `UserDefaults` en el momento: no se guarda copia.
        public static func current(in defaults: UserDefaults = .standard) -> Preferences {
            Preferences(
                enabled: AlertSettings.isEnabled(in: defaults),
                includeRival: AlertSettings.includesRival(in: defaults),
                form: AlertSettings.form(in: defaults))
        }
    }

    #if DEBUG
        private static let logger = Logger(subsystem: "com.fervarg.FantasyNotch", category: "alerts")
    #endif

    /// Duración de cada tarjeta (spec 002 §Presentación).
    static let cardDuration: Duration = .seconds(3)

    private var detector: ScoringEventDetector
    private var queue = ScoringAlertQueue()
    private var task: Task<Void, Never>?
    /// La persona tiene la vista expandida abierta: no se muestra nada hasta que colapse.
    private var userHasExpanded = false

    private let preferences: @MainActor () -> Preferences
    private let show: @MainActor (ScoringAlertCard, AlertForm) async -> Bool
    private let finish: @MainActor () -> Void
    private let sleep: @Sendable (Duration) async throws -> Void

    /// - Parameters:
    ///   - preferences: normalmente `Preferences.current`.
    ///   - show: muestra la tarjeta y vuelve cuando **ya es visible** (la píldora tarda ~0,43 s), con `false` si no se
    ///     pudo mostrar (vista expandida abierta, sin notch…). Los 3 s se cuentan desde que vuelve.
    ///   - finish: el carrusel terminó o se cortó: devolver el marcador (`clearAlert()`, quitar el texto de la barra).
    ///   - sleep: el reloj; en pruebas, uno falso.
    public init(
        leagueId: String,
        preferences: @escaping @MainActor () -> Preferences = { Preferences.current() },
        show: @escaping @MainActor (ScoringAlertCard, AlertForm) async -> Bool,
        finish: @escaping @MainActor () -> Void,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        detector = ScoringEventDetector(leagueId: leagueId)
        self.preferences = preferences
        self.show = show
        self.finish = finish
        self.sleep = sleep
    }

    // MARK: - Entrada

    public func receive(_ snapshot: MatchupSnapshot) {
        let events = detector.ingest(snapshot)
        guard !events.isEmpty else { return }
        let current = preferences()
        guard current.enabled, !userHasExpanded else {
            #if DEBUG
                Self.logger.debug("events dropped=\(events.count, privacy: .public) enabled=\(current.enabled, privacy: .public) expanded=\(self.userHasExpanded, privacy: .public)")
            #endif
            return
        }
        queue.enqueue(events, includeRival: current.includeRival)
        #if DEBUG
            Self.logger.debug("events queued=\(events.count, privacy: .public) pending=\(self.queue.count, privacy: .public)")
        #endif
        if task == nil { task = Task { [weak self] in await self?.run() } }
    }

    /// La persona expandió el notch (hover o clic) o descartó el aviso: se tira la cola y no sale nada más hasta que
    /// colapse. No se llama a `finish`: el controlador ya devolvió el notch al estado que pidió la persona.
    public func userExpanded() {
        userHasExpanded = true
        discardCarousel()
    }

    /// La vista expandida se cerró: los avisos vuelven con el siguiente evento.
    public func userCollapsed() {
        userHasExpanded = false
    }

    /// Se acabó con esta liga (cambio de liga, cierre del notch): corta el carrusel y devuelve el marcador.
    public func stop() {
        discardCarousel()
        finish()
    }

    /// Solo para pruebas: espera a que acabe el carrusel en curso.
    func waitUntilIdle() async {
        await task?.value
    }

    // MARK: - Carrusel

    private func discardCarousel() {
        task?.cancel()
        task = nil
        queue.discard()
    }

    private func run() async {
        var shown = 0
        // Una tarea cancelada no debe sacar una tarjeta de la cola: se pierde sin haberse mostrado (FN-027, lección).
        while !Task.isCancelled {
            guard let card = queue.next() else { break }
            let current = preferences()
            guard current.enabled else {
                queue.discard()
                break
            }
            if case .event(let event) = card, event.side == .rival, !current.includeRival { continue }
            let visible = await show(card, current.form)
            guard !Task.isCancelled else { return }
            guard visible else {
                queue.discard()
                break
            }
            shown += 1
            do { try await sleep(Self.cardDuration) } catch { return }
        }
        guard !Task.isCancelled else { return }
        task = nil
        #if DEBUG
            Self.logger.debug("carousel finished shown=\(shown, privacy: .public)")
        #endif
        finish()
    }
}
