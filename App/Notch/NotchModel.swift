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
    /// «Reducir movimiento»: lo fija el controlador al mostrar cada tarjeta. Con él las vistas cambian con un
    /// fundido, sin deslizar ni rebotar.
    var reduceMotion = false
}
