# Plan 002 · Avisos de puntos en el notch

Spec: `docs/specs/002-scoring-alerts/spec.md` (aprobado por fer, 2026-11-28) · ADR 0005 (detección) · ADR 0006 (forma del aviso, lo escribe el spike FN-022).

## Design
Flujo, con lo nuevo marcado con `+`:

```text
MatchupPoller ─► AsyncStream<MatchupSnapshot> ─► AppModel.receive(snapshot)
                                                   ├─ NotchController.show(snapshot)        marcador, como hoy
                                                   └─ + ScoringEventDetector.ingest(snapshot) ─► [ScoringEvent]
                                                          └─ + ScoringAlertPresenter (cola + tiempos)
                                                                 ├─ con notch ─► NotchModel.alert ─► vistas compactas
                                                                 └─ sin notch ─► MenuBarScoreTitle (texto 3 s por tarjeta)
```

**Dónde va cada cosa.** Toda la lógica va en `SleeperKit`, en una carpeta nueva `Alerts/`, porque la app no tiene target de tests y `verify.sh` solo corre los de SleeperKit (misma razón que FN-009 y FN-010; `plan.md` de la spec 001 descarta lógica en el target de la app). La app queda con las vistas y el cableado.

| Pieza | Qué hace | Dónde |
|---|---|---|
| `ScoringEvent` | un cambio de puntos de un titular, con `leagueId` | `SleeperKit/Alerts/` |
| `ScoringEventDetector` | compara dos snapshots consecutivos y devuelve eventos; gestiona la línea base | `SleeperKit/Alerts/` |
| `ScoringAlertQueue` | ordena, limita (4 por consulta, 8 en cola), combina por jugador y añade «+N más» | `SleeperKit/Alerts/` |
| `ScoringAlertPresenter` | muestra una tarjeta cada 3 s con un reloj inyectable; descarta al expandir; respeta los interruptores | `SleeperKit/Alerts/` |
| `ScoringAlertFormat` | texto `+6.4`, `−2.0`, apellido del jugador | `SleeperKit/Alerts/` |
| `AlertSettings` y `AlertForm` | claves y valores por defecto de los dos interruptores y de la forma del aviso (zonas o píldora) | `SleeperKit/Alerts/` |
| `ScoringAlertExpansion` | distingue «expandido por aviso» de «expandido por hover o clic» para la forma B | `SleeperKit/Alerts/` |
| `ScoringAlertView` + cambios en las vistas compactas | la tarjeta animada | `App/Notch/` |
| cableado | `AppModel`, `MenuBarScoreTitle`, `MenuBarContent`, VoiceOver | `App/` |

**Por qué comparar consultas** y no usar jugada a jugada: ADR 0005.

**La forma de la tarjeta ya está decidida (ADR 0006): se ofrecen las dos y cada persona elige.** **A)** las dos zonas del compacto cambian de contenido y crecen hacia los lados (por defecto); **B)** una píldora que baja del notch, que es el estado expandido con contenido pequeño. El spike FN-022 las probó en un Mac con notch: las dos animan sin fotogramas tardíos y no bloquean clics; B tarda unos 0,43 s en aparecer y comparte el estado `expanded` con la vista grande. El detector, la cola y el presentador **no dependen** de la forma: solo cambian las vistas, el controlador y un tercer ajuste (`scoringAlertForm`, FN-032). La píldora se construye aparte (FN-033) para no retrasar la forma A (FN-027).

**Interacciones con lo que ya existe:**
- El presentador recibe del `NotchController` si el usuario expandió (hover o clic): al expandir descarta la cola y mientras esté abierto no muestra nada. La máquina `NotchPresentationMachine` no cambia.
- Con el poller en pausa (sueño, bloqueo) no llegan snapshots, así que no hay eventos. Al reanudar, el hueco de más de 10 minutos pone una línea base nueva y no sale ningún aviso retrasado.
- Un snapshot repetido por `isStale` trae los mismos puntos: no produce eventos.
- Un titular que entra o sale de la alineación entre dos consultas no genera evento; sus puntos pasan a ser la base.
- Con «Reducir movimiento» las tarjetas se cambian sin deslizar (se reutiliza la lectura de `accessibilityDisplayShouldReduceMotion` del controlador).

## Data and migrations
- **Ajustes (expand-only):** tres claves nuevas de `UserDefaults`: `scoringAlertsEnabled` y `scoringAlertsIncludeOpponent` (`Bool`, `true` cuando no existen) y `scoringAlertForm` (texto, `zones` o `pill`, `zones` cuando no existe **o el valor es desconocido**). **No se sube `settingsVersion`**: son claves aditivas; una versión anterior las ignora y una posterior sin ellas usa los valores por defecto. No hay fase de migración ni de contracción.
- **Eventos:** solo en memoria, no se guardan.
- **Fixtures de pruebas:** respuestas reales de `/matchups` grabadas el 2026-11-29, en `SleeperKitMocks/Fixtures/recorded/`. El cuerpo de `/matchups` no contiene el ID de la liga ni datos de usuario (se comprobó con una muestra del 2026-11-28: solo `roster_id`, `matchup_id`, IDs públicos de jugadores de la NFL y puntos), y un test lo vigila.

## Contracts
Interno, en `SleeperKit`. Ninguna API externa nueva y ninguna llamada nueva.

```swift
public struct ScoringEvent: Sendable, Equatable {
    public enum Side: Sendable, Equatable { case mine, rival }
    public let leagueId: String
    public let week: Int
    public let side: Side
    public let playerId: String
    public let name: String
    public let position: String
    public let delta: Double          // con signo; |delta| >= 0.1
    public let observedAt: Date
}

public struct ScoringEventDetector: Sendable {
    public init(leagueId: String, minDelta: Double = 0.1, maxGap: TimeInterval = 600)
    public mutating func ingest(_ snapshot: MatchupSnapshot) -> [ScoringEvent]
    public mutating func reset()      // cambio de liga
}

public enum ScoringAlertCard: Sendable, Equatable {
    case event(ScoringEvent)
    case more(Int)                    // «+N más»
}

public struct ScoringAlertQueue: Sendable {
    public init(cardsPerPoll: Int = 4, maxQueued: Int = 8)
    public mutating func enqueue(_ events: [ScoringEvent], includeRival: Bool)
    public mutating func next() -> ScoringAlertCard?
    public mutating func discard()
}

public enum AlertSettings {                       // FN-026 (integrada)
    public static let enabledKey = "scoringAlertsEnabled"
    public static let includeRivalKey = "scoringAlertsIncludeOpponent"
    public static let defaultValue = true
    public static func isEnabled(in defaults: UserDefaults = .standard) -> Bool
    public static func includesRival(in defaults: UserDefaults = .standard) -> Bool

    // FN-032 (ADR 0006)
    public static let formKey = "scoringAlertForm"
    public static func form(in defaults: UserDefaults = .standard) -> AlertForm   // .zones si no hay nada o es desconocido
}

public enum AlertForm: String, Sendable, CaseIterable {   // FN-032
    case zones    // forma A: las dos zonas junto al notch
    case pill     // forma B: píldora bajo el notch
    public static let `default`: AlertForm = .zones
}
```

- `MatchupSnapshot`, `TeamScore` y `StarterLine` **no cambian**: el `leagueId` lo pone `AppModel`, que ya conoce la liga configurada.
- **Consumidores afectados** (todas tareas ya integradas, cuyos archivos reservan las tareas nuevas): `AppModel` (FN-011), `NotchController` y vistas compactas (FN-009), `MenuBarContent` (FN-010), `MenuBarScoreTitle` (FN-014) y `Localizable.xcstrings` (FN-014). `App/FantasyNotchApp.swift` (de FN-011 en `OWNERS.md`) **no se toca**: los interruptores leen sus claves con `@AppStorage` dentro de `MenuBarContent`, así que no hace falta pasar nada desde ahí.

## Threat model (STRIDE)
La función no toca autenticación, pagos ni datos personales nuevos, y no añade llamadas externas; se incluye una versión reducida por las tres cosas que sí cambian: datos reales en el repositorio, un panel que se muestra solo y texto procedente de Sleeper.

| Threat | Vector | Mitigation | Test |
|---|---|---|---|
| Spoofing | Respuesta falsa de Sleeper con eventos inventados | Sin cambios: host fijado y HTTPS en `LiveSleeperAPI`; los eventos no ejecutan nada, solo se muestran | los tests de `LiveSleeperAPI` ya existentes |
| Tampering | Valores raros en `starters_points` (NaN, infinitos, listas de distinta longitud) que produzcan un aviso absurdo | El detector ignora diferencias no finitas y limita a un máximo plausible por jugador y consulta; el decodificador ya trata listas ausentes como vacías | test del detector con `nan`, `inf`, `±1000` |
| Repudiation | No aplica: sin cuentas ni auditoría | — | — |
| Information disclosure | Fixtures reales con datos de la liga; nombres de jugador en logs | El cuerpo de `/matchups` no lleva ID de liga ni usuario y un test lo comprueba; los archivos crudos de la grabación viven fuera del repositorio; los logs de `alerts` solo llevan contadores | `RecordedFixturesTests`; revisión de logs en el PR |
| Denial of service | Una consulta con cientos de cambios (corrección masiva de estadísticas) llena la pantalla de tarjetas o el temporizador | Tope de 4 tarjetas por consulta y 8 en cola, con «+N más»; una sola espera activa; sin trabajo mientras la cola está vacía | tests de la cola con 100 eventos |
| Elevation of privilege | El panel del aviso roba el foco o bloquea clics a otras apps | Es el panel no activante de DynamicNotchKit. El spike FN-022 midió 13 clics que llegaron a una ventana de debajo, pero en 2 de 140 comprobaciones, tras un clic en la tarjeta de A, el panel pasó a ser ventana clave: FN-027 y FN-028 lo vuelven a probar con una escritura real en otra app y, si se confirma, evitan que la tarjeta reciba el clic o que el panel sea ventana clave | pruebas manuales en un Mac con notch, documentadas en el PR |

## Observability
- Un `Logger` de la categoría `alerts` del subsistema `com.fervarg.FantasyNotch`, en nivel `debug`, con **solo contadores**: eventos detectados, tarjetas encoladas, descartadas y mostradas. Nunca nombres de jugador, de usuario ni de liga.
- Sin métricas ni alertas remotas (principio 1).
- Cómo se ve en pruebas reales: `log stream --level debug --predicate 'subsystem == "com.fervarg.FantasyNotch" AND category == "alerts"'`. A diferencia de `app` y `poller` (solo en Debug), este logger va siempre compilado, como `api`, porque vive en SleeperKit; como solo lleva contadores y es de nivel `debug`, no expone nada.

## Rollout and rollback
- **Interruptor del usuario:** «Avisos de puntos» activado por defecto, y «Incluir al rival» también. Es la bandera de la función.
- **Lanzamiento:** va en la siguiente versión (`0.2.0`) detrás de ese interruptor; no hay porcentajes ni servidor.
- **Criterio de promoción:** el spike elige una forma que no roba el foco ni bloquea clics; las pruebas reales del domingo no muestran tarjetas espurias al despertar el Mac ni al cambiar de semana; CPU media < 1 % con avisos activos.
- **Rollback:** (1) el usuario lo apaga en el menú; (2) un parche de una línea cambia el valor por defecto a `false`; (3) volver al release anterior: las claves nuevas se ignoran y no hay nada que migrar. La función está aislada en `Alerts/`, así que quitarla no toca el poller ni el resolutor. Dejar una sola forma es quitar la clave `scoringAlertForm` y una de las dos vistas (ADR 0006).

## Cost
USD 0. Ninguna llamada nueva a Sleeper (se derivan de las consultas existentes), sin servidores. Coste local: una espera por tarjeta mostrada y ninguna mientras no hay avisos.

## Tasks
Detalle en `.uak/TASKS.md`. Camino crítico: FN-023 → FN-024 → FN-025 → FN-027 → FN-033 → FN-028 → FN-029, con FN-022 (spike, hecho), FN-026 y FN-032 (ajustes) en paralelo o antes.

| ID | Tarea | Depende de |
|---|---|---|
| FN-022 | Spike: forma del aviso en un Mac con notch (A zonas compactas frente a B píldora) y ADR 0006 | — |
| FN-023 | Fixtures reales de `/matchups` consecutivos, con un test que garantiza que no llevan datos personales | — (necesita la grabación del 2026-11-29) |
| FN-024 | `ScoringEvent` y `ScoringEventDetector` | FN-023 |
| FN-025 | `ScoringAlertQueue` (orden, topes, «+N más», combinar) | FN-024 |
| FN-026 | Ajustes: claves, interruptores del menú y textos es/en | — |
| FN-027 | Formato del texto y tarjeta animada en el notch: forma A (zonas) | FN-022, FN-025, FN-026 |
| FN-028 | `ScoringAlertPresenter` y cableado en `AppModel`: las dos formas, con notch, sin notch y VoiceOver, y la comprobación de foco | FN-027, FN-032, FN-033 |
| FN-029 | Documentación: README, CHANGELOG y runbook | FN-028 |
| FN-032 | Ajuste «Forma del aviso»: clave `scoringAlertForm`, `AlertForm` y selector en el menú | FN-026 |
| FN-033 | Tarjeta forma B: píldora bajo el notch y `ScoringAlertExpansion` | FN-027, FN-032 |
