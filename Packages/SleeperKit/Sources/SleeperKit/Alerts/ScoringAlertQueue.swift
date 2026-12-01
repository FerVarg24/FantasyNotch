import Foundation

/// Lo que se muestra en el carrusel: la anotación de un titular o el resumen «+N más».
public enum ScoringAlertCard: Sendable, Equatable {
    case event(ScoringEvent)
    /// `N` tarjetas que no cupieron (por el tope de la consulta o el de la cola).
    case more(Int)
}

/// Cola de tarjetas del carrusel de avisos (spec 002 §Presentación). Lógica pura, sin reloj ni UI: quien la use
/// (`ScoringAlertPresenter`, FN-028) llama a `next()` cada 3 s.
///
/// - `next()` entrega las tarjetas por diferencia absoluta, de mayor a menor, con orden estable en empates
///   (el que llegó antes sale antes), y al final la `.more(N)` si hubo tarjetas ocultas.
/// - De cada `enqueue` (una consulta) solo entran `cardsPerPoll` tarjetas nuevas; el resto va a `.more`.
/// - Un evento del mismo jugador, lado, liga y semana que una tarjeta en cola se combina con ella (suma de
///   diferencias). Una tarjeta cuya diferencia se mostraría como «0.0» (por ejemplo, una jugada y su corrección) se
///   descarta: no es noticia.
/// - Nunca hay más de `maxQueued` tarjetas en cola: sobran las de menor diferencia, que pasan a `.more`.
///   Así la memoria está acotada aunque lleguen miles de eventos.
public struct ScoringAlertQueue: Sendable {
    private struct Entry {
        var event: ScoringEvent
        /// Orden de llegada, para desempatar de forma estable.
        let arrival: Int
    }

    private struct Key: Hashable {
        let leagueId: String
        let week: Int
        let side: ScoringEvent.Side
        let playerId: String

        init(_ event: ScoringEvent) {
            leagueId = event.leagueId
            week = event.week
            side = event.side
            playerId = event.playerId
        }
    }

    private let cardsPerPoll: Int
    private let maxQueued: Int
    private var entries: [Entry] = []
    private var hidden = 0
    private var arrivals = 0

    /// Parámetros menores que 1 se tratan como 1: con 0 la cola se tragaría todos los eventos sin avisar.
    public init(cardsPerPoll: Int = 4, maxQueued: Int = 8) {
        self.cardsPerPoll = max(1, cardsPerPoll)
        self.maxQueued = max(1, maxQueued)
    }

    public var isEmpty: Bool { entries.isEmpty && hidden == 0 }

    /// Tarjetas pendientes, contando la `.more` como una.
    public var count: Int { entries.count + (hidden > 0 ? 1 : 0) }

    /// Añade los eventos de una consulta. Con `includeRival == false` se descartan los del rival.
    public mutating func enqueue(_ events: [ScoringEvent], includeRival: Bool) {
        var queuedIndex: [Key: Int] = [:]
        for (index, entry) in entries.enumerated() { queuedIndex[Key(entry.event)] = index }

        var fresh: [Entry] = []
        var freshIndex: [Key: Int] = [:]
        for event in events where includeRival || event.side == .mine {
            let key = Key(event)
            if let index = queuedIndex[key] {
                entries[index].event = Self.merged(entries[index].event, with: event)
            } else if let index = freshIndex[key] {
                fresh[index].event = Self.merged(fresh[index].event, with: event)
            } else {
                freshIndex[key] = fresh.count
                fresh.append(Entry(event: event, arrival: arrivals))
                arrivals += 1
            }
        }

        entries.removeAll { Self.isNegligible($0.event.delta) }
        fresh.removeAll { Self.isNegligible($0.event.delta) }

        let ranked = Self.ranked(fresh)
        entries += ranked.prefix(cardsPerPoll)
        hidden += max(0, ranked.count - cardsPerPoll)

        entries = Self.ranked(entries)
        if entries.count > maxQueued {
            hidden += entries.count - maxQueued
            entries.removeLast(entries.count - maxQueued)
        }
    }

    /// La siguiente tarjeta, o `nil` si no queda ninguna. La `.more` sale la última.
    public mutating func next() -> ScoringAlertCard? {
        if !entries.isEmpty { return .event(entries.removeFirst().event) }
        guard hidden > 0 else { return nil }
        defer { hidden = 0 }
        return .more(hidden)
    }

    /// Vacía la cola (el usuario expandió el notch, cambió de liga, apagó los avisos…).
    public mutating func discard() {
        entries = []
        hidden = 0
    }

    // MARK: - Piezas

    /// Mayor diferencia absoluta primero; a igualdad, el que llegó antes.
    private static func ranked(_ entries: [Entry]) -> [Entry] {
        entries.sorted {
            let a = abs($0.event.delta), b = abs($1.event.delta)
            return a != b ? a > b : $0.arrival < $1.arrival
        }
    }

    private static func merged(_ queued: ScoringEvent, with new: ScoringEvent) -> ScoringEvent {
        ScoringEvent(
            leagueId: queued.leagueId, week: queued.week, side: queued.side, playerId: queued.playerId,
            name: queued.name, position: queued.position,
            delta: ((queued.delta + new.delta) * 1e6).rounded() / 1e6,
            observedAt: max(queued.observedAt, new.observedAt))
    }

    /// Menos de 0.05 se muestra como «0.0». El detector ya filtra por 0.1, así que solo afecta a sumas combinadas.
    private static func isNegligible(_ delta: Double) -> Bool { abs(delta) < 0.05 }
}
