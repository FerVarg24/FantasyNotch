import Observation
import SleeperKit

/// Estado que leen las vistas. DynamicNotch evalúa sus closures una sola vez, así que las
/// vistas observan este modelo en lugar de recibir el snapshot por parámetro.
@MainActor
@Observable
final class NotchModel {
    var snapshot: MatchupSnapshot?
    /// Tarjeta de aviso que sustituye al marcador en las zonas compactas; `nil` = marcador.
    var alert: ScoringAlertCard?
    /// Tarjeta de aviso de la forma B (la píldora, ADR 0006): contenido del estado `expanded`. Aparte de `alert`
    /// a propósito: `CompactNotchView` pinta la forma A siempre que `alert != nil`, y con la píldora saldría
    /// también durante la transición y al colapsar.
    var pillAlert: ScoringAlertCard?
    /// «Reducir movimiento»: lo fija el controlador al mostrar cada tarjeta. Con él las vistas cambian con un
    /// fundido, sin deslizar ni rebotar.
    var reduceMotion = false
}
