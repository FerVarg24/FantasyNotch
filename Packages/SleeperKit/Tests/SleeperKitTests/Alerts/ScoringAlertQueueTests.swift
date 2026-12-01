import Foundation
import Testing

@testable import SleeperKit

@Suite("ScoringAlertQueue: orden, topes, «+N más» y combinación")
struct ScoringAlertQueueTests {
    private static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private static func event(
        _ id: String, _ delta: Double, side: ScoringEvent.Side = .mine, week: Int = 12, league: String = "L1",
        at seconds: TimeInterval = 0
    ) -> ScoringEvent {
        ScoringEvent(
            leagueId: league, week: week, side: side, playerId: id, name: "Jugador \(id)", position: "RB",
            delta: delta, observedAt: t0.addingTimeInterval(seconds))
    }

    /// Eventos de jugadores distintos `P0…`, con diferencias dadas.
    private static func events(_ deltas: [Double], side: ScoringEvent.Side = .mine, prefix: String = "P")
        -> [ScoringEvent]
    {
        deltas.enumerated().map { event("\(prefix)\($0.offset)", $0.element, side: side) }
    }

    /// Vacía la cola y devuelve las tarjetas en el orden en que salen.
    private static func drain(_ queue: inout ScoringAlertQueue) -> [ScoringAlertCard] {
        var cards: [ScoringAlertCard] = []
        while let card = queue.next() { cards.append(card) }
        return cards
    }

    private static func ids(_ cards: [ScoringAlertCard]) -> [String] {
        cards.map {
            switch $0 {
            case .event(let e): e.playerId
            case .more(let n): "+\(n)"
            }
        }
    }

    // MARK: - Una consulta

    @Test("Con 6 eventos next() da 4 tarjetas y una .more(2)")
    func sixEventsGiveFourCardsAndMore() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([6, 5, 4, 3, 2, 1]), includeRival: true)
        let cards = Self.drain(&q)
        #expect(cards.count == 5)
        #expect(Self.ids(cards) == ["P0", "P1", "P2", "P3", "+2"])
    }

    @Test("Exactamente 4 eventos no llevan .more; con 5 sale .more(1)")
    func moreOnlyAboveTheLimit() {
        var four = ScoringAlertQueue()
        four.enqueue(Self.events([4, 3, 2, 1]), includeRival: true)
        #expect(Self.ids(Self.drain(&four)) == ["P0", "P1", "P2", "P3"])

        var five = ScoringAlertQueue()
        five.enqueue(Self.events([5, 4, 3, 2, 1]), includeRival: true)
        #expect(Self.ids(Self.drain(&five)) == ["P0", "P1", "P2", "P3", "+1"])
    }

    @Test("Orden por diferencia absoluta, de mayor a menor (los negativos cuentan por su valor absoluto)")
    func orderedByAbsoluteDelta() {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 1.5), Self.event("B", -6), Self.event("C", 3), Self.event("D", -0.5)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["B", "C", "A", "D"])
    }

    @Test("Con diferencias iguales el orden es estable: el que llegó antes sale antes")
    func stableOnTies() {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 2), Self.event("B", -2), Self.event("C", 2), Self.event("D", 6)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["D", "A", "B", "C"])
    }

    @Test("Los 4 que se muestran son los de mayor diferencia, no los primeros que llegaron")
    func topFourByMagnitude() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([1, 2, 9, 3, 8, 7]), includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["P2", "P4", "P5", "P3", "+2"])
    }

    // MARK: - Eventos con tarjetas en cola

    @Test("Un evento del mismo jugador y lado se combina con la tarjeta en cola (suma de diferencias)")
    func mergesSamePlayerAndSide() throws {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 6, at: 0)], includeRival: true)
        q.enqueue([Self.event("A", 2.5, at: 60)], includeRival: true)
        let cards = Self.drain(&q)
        #expect(cards.count == 1)
        guard case .event(let merged) = try #require(cards.first) else { Issue.record("no es evento"); return }
        #expect(merged.delta == 8.5)
        #expect(merged.observedAt == Self.t0.addingTimeInterval(60), "queda la hora de la última jugada")
    }

    @Test("El mismo jugador en el otro lado, otra liga u otra semana no se combina")
    func doesNotMergeAcrossSideLeagueOrWeek() {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 6)], includeRival: true)
        q.enqueue([
            Self.event("A", 3, side: .rival), Self.event("A", 2, league: "L2"), Self.event("A", 1, week: 13),
        ], includeRival: true)
        #expect(Self.drain(&q).count == 4)
    }

    @Test("Si al combinar la suma queda en cero (jugada y corrección) la tarjeta desaparece")
    func netZeroDropsTheCard() {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 6), Self.event("B", 3)], includeRival: true)
        q.enqueue([Self.event("A", -6)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["B"])
    }

    @Test("Al combinar, la tarjeta se recoloca por su nueva diferencia")
    func mergedCardIsReordered() {
        var q = ScoringAlertQueue()
        q.enqueue([Self.event("A", 2), Self.event("B", 5)], includeRival: true)
        q.enqueue([Self.event("A", 6)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["A", "B"])
    }

    @Test("Las tarjetas ya mostradas salieron de la cola: lo nuevo no las vuelve a incluir")
    func newEventsAfterPartialDrain() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([5, 4, 3]), includeRival: true)
        _ = q.next()
        q.enqueue([Self.event("N", 6)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["N", "P1", "P2"])
    }

    // MARK: - Tope de 8 en cola

    @Test("Con 8 tarjetas en cola, lo que llega menor se resume en .more; el máximo en cola es 8")
    func cappedAtEightQueued() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([10, 9, 8, 7], prefix: "A"), includeRival: true)
        q.enqueue(Self.events([6, 5, 4, 3], prefix: "B"), includeRival: true)
        q.enqueue(Self.events([2, 1.5, 1, 0.5], prefix: "C"), includeRival: true)
        let cards = Self.drain(&q)
        #expect(cards.count == 9, "8 tarjetas y la .more")
        #expect(Self.ids(cards).last == "+4")
        #expect(Self.ids(cards).prefix(8).allSatisfy { !$0.hasPrefix("C") })
    }

    @Test("Una tarjeta grande nueva desplaza a la más pequeña de la cola, que pasa a .more")
    func biggerCardDisplacesTheSmallest() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([10, 9, 8, 7], prefix: "A"), includeRival: true)
        q.enqueue(Self.events([6, 5, 4, 3], prefix: "B"), includeRival: true)
        q.enqueue([Self.event("BIG", 20)], includeRival: true)
        let ids = Self.ids(Self.drain(&q))
        #expect(ids.first == "BIG")
        #expect(!ids.contains("B3"), "la de 3 puntos es la más pequeña")
        #expect(ids.last == "+1")
        #expect(ids.count == 9)
    }

    @Test("El cupo de 4 es por consulta, no total: dos consultas de 4 caben en la cola")
    func fourPerPollNotInTotal() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([8, 7, 6, 5], prefix: "A"), includeRival: true)
        q.enqueue(Self.events([4, 3, 2, 1], prefix: "B"), includeRival: true)
        #expect(Self.drain(&q).count == 8)
    }

    @Test("La .more va siempre al final, aunque lleguen tarjetas después")
    func moreIsAlwaysLast() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([5, 4, 3, 2, 1, 0.5]), includeRival: true)  // 4 + .more(2)
        q.enqueue([Self.event("LATE", 0.2)], includeRival: true)
        let ids = Self.ids(Self.drain(&q))
        #expect(ids.last == "+2")
        #expect(ids.contains("LATE"))
    }

    @Test("Combinar con una tarjeta en cola no cambia el contador de .more")
    func mergeKeepsMoreCount() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([6, 5, 4, 3, 2, 1]), includeRival: true)  // 4 + .more(2)
        q.enqueue([Self.event("P0", 1)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)).last == "+2")
    }

    // MARK: - Rival, descartar, vacío

    @Test("Con includeRival: false no entra ningún evento del rival")
    func excludesRivalEvents() {
        var q = ScoringAlertQueue()
        q.enqueue(
            Self.events([5, 4], side: .mine, prefix: "M") + Self.events([9, 8], side: .rival, prefix: "R"),
            includeRival: false)
        #expect(Self.ids(Self.drain(&q)) == ["M0", "M1"])
    }

    @Test("Con includeRival: true sí entran, mezclados por diferencia")
    func includesRivalEvents() {
        var q = ScoringAlertQueue()
        q.enqueue(
            Self.events([5], side: .mine, prefix: "M") + Self.events([9], side: .rival, prefix: "R"),
            includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["R0", "M0"])
    }

    @Test("Solo eventos del rival con includeRival: false: cola vacía y no cuenta en .more")
    func onlyRivalExcluded() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([5, 4, 3, 2, 1, 0.5], side: .rival), includeRival: false)
        #expect(q.isEmpty)
        #expect(q.next() == nil)
    }

    @Test("discard() vacía la cola, incluida la .more; después next() devuelve nil")
    func discardEmptiesEverything() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events([6, 5, 4, 3, 2, 1]), includeRival: true)
        q.discard()
        #expect(q.isEmpty)
        #expect(q.next() == nil)
        q.enqueue([Self.event("A", 3)], includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["A"], "la cola sigue usable tras descartar")
    }

    @Test("Sin tarjetas next() devuelve nil, y enqueue de una lista vacía no cambia nada")
    func emptyQueue() {
        var q = ScoringAlertQueue()
        #expect(q.next() == nil)
        q.enqueue([], includeRival: true)
        #expect(q.isEmpty)
        #expect(q.next() == nil)
    }

    // MARK: - Límites

    @Test("Con 100 eventos la cola no crece sin límite, ni repitiendo la consulta")
    func boundedWith100Events() {
        var q = ScoringAlertQueue()
        let hundred = Self.events((1...100).map { Double($0) / 10 })
        q.enqueue(hundred, includeRival: true)
        #expect(q.count <= 9)
        for _ in 0..<50 { q.enqueue(Self.events((1...100).map { Double($0) / 10 }, prefix: "X"), includeRival: true) }
        #expect(q.count <= 9, "8 tarjetas más la .more")
        let cards = Self.drain(&q)
        #expect(cards.count <= 9)
    }

    @Test("El contador de .more con 100 eventos es correcto: 100 − 4")
    func moreCountWith100() {
        var q = ScoringAlertQueue()
        q.enqueue(Self.events((1...100).map { Double($0) }), includeRival: true)
        #expect(Self.ids(Self.drain(&q)).last == "+96")
    }

    @Test("Parámetros propios: cardsPerPoll y maxQueued")
    func customParameters() {
        var q = ScoringAlertQueue(cardsPerPoll: 2, maxQueued: 3)
        q.enqueue(Self.events([5, 4, 3]), includeRival: true)
        q.enqueue(Self.events([2, 1], prefix: "B"), includeRival: true)
        let ids = Self.ids(Self.drain(&q))
        #expect(ids.count == 4, "3 tarjetas y la .more")
        #expect(ids.last == "+2")
    }

    @Test("Un parámetro absurdo (0 o negativo) se trata como 1, para no tragarse todos los eventos")
    func degenerateParameters() {
        var q = ScoringAlertQueue(cardsPerPoll: 0, maxQueued: -3)
        q.enqueue(Self.events([5, 4]), includeRival: true)
        #expect(Self.ids(Self.drain(&q)) == ["P0", "+1"])
    }
}
