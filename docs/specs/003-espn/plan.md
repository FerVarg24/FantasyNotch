# Plan 003 · ESPN Fantasy Football como segunda plataforma

Spec: [`spec.md`](spec.md) (aprobada, fer, 2026-12-23) · ADR [0007](../../adr/0007-espn-session-pasted-keychain.md) (sesión pegada, en el Llavero) · ADR [0008](../../adr/0008-espnkit-score-source-settings-v2.md) (`ESPNKit`, `ScoreSource`, ajustes por plataforma).

> **Lo que este plan no fija:** endpoints, hosts, vistas (`view=`) ni modelos de la API de ESPN. Se conocen solo de memoria y sin verificar (AGENTS §1.6). Los fija el spike FN-035 con una liga real, y FN-037 los convierte en contrato. Aquí solo va lo neutral: la frontera `ScoreSource`, el esquema de ajustes, la API del Llavero y el mecanismo de lista de hosts.

## Design

### Componentes
```text
App/ (SwiftUI)
  OnboardingView ── elige plataforma ──┬─ flujo Sleeper (OnboardingViewModel, sin cambios)
                                       └─ ESPNOnboardingView → ESPNOnboardingViewModel (ESPNKit)
  AppModel ── según settings.platform ──┬─ MatchupPoller(init actual, Sleeper)
                                        └─ MatchupPoller(source: ESPNScoreSource)
           ── snapshots / estado ──→ NotchModel, MenuBar, ScoringAlertPresenter (sin saber la plataforma)

Packages/SleeperKit/
  SleeperKit     ScoreSource, ScoreFetchOutcome, MatchupPoller (dos init), SleeperScoreSource,
                 SettingsStore (platform, settingsVersion 1|2), AppPhase (estados de parada)
  ESPNKit        ESPNAPI + LiveESPNAPI + ESPNHosts, ESPNCredentials + ESPNSessionStoring
                 (Llavero / memoria), ESPNMatchupMapper, ESPNScoreSource, ESPNOnboardingViewModel
  ESPNKitMocks   MockESPNAPI, fixtures anonimizados
```

### Flujo de un ciclo con ESPN
1. El poller decide **cuándo** con los modos de ADR 0003 y un `GameWindowProviding`. De dónde sale el estado de los partidos lo decide FN-035: datos propios de ESPN o los `teamStates` públicos de Sleeper.
2. `ESPNScoreSource.fetch` lee la sesión de `ESPNSessionStoring`, llama a `ESPNAPI` y pasa la respuesta por `ESPNMatchupMapper` hasta un `MatchupSnapshot`.
3. Los errores transitorios (red, 429, 5xx) se **lanzan** y el poller aplica su backoff de siempre. Dos resultados se **devuelven** como terminales y detienen el poller: `sessionRejected` y `unrecognizedResponse`.
4. El snapshot llega a la presentación y a `ScoringAlertPresenter` como hoy. Los avisos (ADR 0005) no cambian.

### Por qué esta opción
- Un `ScoreSource` común frente a un poller propio de ESPN: evita duplicar los modos, el backoff, la pausa al dormir y sus tests (ADR 0008).
- `ESPNKit` como target del paquete actual frente a un paquete aparte: el `Verify` y la cobertura de `PROJECT.md` no cambian (ADR 0008).
- Pegar la sesión frente al login dentro de la app: no toca el login de Disney/ESPN ni pasa una contraseña por la app (ADR 0007, decisión del humano).

### Restricción del refactor
El `init(api: any SleeperAPI, …)` de `MatchupPoller` lo usan los tests actuales, que **no se editan** (AGENTS §4.2). FN-036 lo conserva y por dentro crea `SleeperScoreSource`. La prueba de que el comportamiento de Sleeper no cambió es que `MatchupPollerTests` pase **sin ningún cambio**.

## Data and migrations
Solo se amplía el esquema (expand). No hay paso de migrar ni de contraer en v0.3.0 (ADR 0008):

| Clave (`UserDefaults`) | Sleeper | ESPN | Notas |
|---|---|---|---|
| `platform` | `sleeper` o ausente | `espn` | Si no está, vale `sleeper` (configuraciones de v0.1/v0.2) |
| `sleeperUserId`, `sleeperUsername`, `leagueId` | sí | no se tocan | Igual que hoy |
| `espnLeagueId`, `espnTeamId`, `espnSeason` | — | sí | Nunca se reutiliza `leagueId` |
| `settingsVersion` | **1** | **2** | La v0.3.0 acepta 1 y 2; `isConfigured` se evalúa por plataforma |

- **Llavero:** un ítem de contraseña genérica por liga de ESPN, con servicio propio de la app y la cuenta igual a `espnLeagueId`. Accesible con el Mac desbloqueado, solo en este dispositivo y sin iCloud (ADR 0007).
- **Al arrancar**, si `platform` no es `espn`, se borra cualquier ítem de ESPN del Llavero, para limpiar lo que deja un downgrade.
- **Downgrade a v0.2.0:** una configuración de Sleeper (versión 1) sigue funcionando. Una de ESPN (versión 2) manda al onboarding. FN-041 lo comprueba **de verdad** con el `.zip` publicado de v0.2.0: escribe una configuración de versión 2 con `defaults` y confirma que esa versión abre el onboarding sin fallar.
- **Caché de jugadores:** ESPN no la necesita si su respuesta trae los nombres. Lo confirma FN-035; si no los trae, se abre una tarea aparte.

## Contracts
Contratos de la primera ola, publicados con mocks antes de quien los consume:

| Contrato | Tarea | Forma (la firma exacta la fija la tarea) | Consumidores |
|---|---|---|---|
| `ScoreSource` + `ScoreFetchOutcome` | FN-036 | `fetch(...) async throws -> ScoreFetchOutcome`. Devuelve `.snapshot(MatchupSnapshot)`, `.noMatchup(week:)` o `.halted(.sessionRejected \| .unrecognizedResponse)`; los errores transitorios se lanzan | `MatchupPoller`, `SleeperScoreSource`, `ESPNScoreSource`, `AppModel` |
| Estado de parada del poller | FN-036 | El poller publica `halted(reason)` y deja de consultar hasta `resume()` o un poller nuevo | `AppPhase`, `AppModel`, menú, notch |
| `ESPNAPI` + modelos + `ESPNAPIError` | FN-037 | Sale del spike. `ESPNAPIError` distingue al menos: sesión necesaria, sesión rechazada, liga no encontrada, liga no soportada, 429, 5xx, decodificación, red, host inesperado, demasiado grande | `LiveESPNAPI`, `ESPNMatchupMapper`, `ESPNScoreSource`, `ESPNOnboardingViewModel` |
| `ESPNCredentials` + `ESPNSessionStoring` | FN-039 | `ESPNCredentials(espnS2:swid:)` falla con valores inválidos. `ESPNSessionStoring` tiene `load(leagueId:)`, `save(_:leagueId:)` y `delete(leagueId:)`/`deleteAll()`. Un ítem ilegible se lee como `nil` | `ESPNScoreSource`, onboarding, `AppModel` |
| Esquema de ajustes | FN-041 | Tabla de *Data and migrations* | Onboarding de las dos plataformas, `AppModel` |

## Threat model (STRIDE)
Es un área sensible por el secreto y las llamadas externas: `security-reviewer` es obligatorio en FN-038, FN-039, FN-043 y FN-044.

| Threat | Vector | Mitigation | Test |
|---|---|---|---|
| Spoofing | Un servidor que se hace pasar por ESPN (MITM, DNS) recibe las cookies | Solo `https`, validación de certificados por defecto (sin `URLSessionDelegate` de confianza propio), lista fija de hosts de ESPN en `ESPNHosts` | Una petición a un host fuera de la lista no sale; una respuesta de otro host da `invalidRequest` (FN-038) |
| Spoofing / Information disclosure | **Un redirect** de ESPN a otro host se lleva la cabecera `Cookie` puesta a mano. `LiveSleeperAPI` comprueba el host *después* de la respuesta; ese patrón no se copia | `willPerformHTTPRedirection` devuelve `nil` si el destino no está en la lista; sesión efímera con `httpCookieStorage = nil` y `httpShouldSetCookies = false` | Un stub de `URLProtocol` responde 302 hacia otro host y se comprueba que **no sale ninguna segunda petición** y que ninguna petición registrada lleva `Cookie` hacia ese host (FN-038) |
| Tampering | Lo que se pega mete cabeceras: CR/LF o `;` en `espn_s2` | `ESPNCredentials` valida en la entrada: `SWID` con forma `{GUID}`, `espn_s2` solo con caracteres seguros para URL; un valor inválido no se guarda ni se envía | Tabla de entradas válidas e inválidas, con CR, LF, `;`, `,`, espacios, vacío y largo excesivo (FN-039) |
| Tampering | Una respuesta de ESPN cambiada o maliciosa: JSON inesperado, tamaños enormes, URLs de logo hacia otros hosts | Decodificación con errores tipados y sin `!`; límite de 20 MB; logo solo si su host está en la lista, si no el avatar genérico | Fixtures con campos de más o de menos, cuerpo de más de 20 MB y logo de otro host (FN-037, FN-038, FN-040) |
| Repudiation | — | Sin servidor ni varios usuarios: no aplica. Los logs solo cuentan peticiones y estados | — |
| Information disclosure | La sesión, el ID de liga o los nombres acaban en logs, `UserDefaults`, cachés, informes de fallo o fixtures del repo | La sesión solo en el Llavero (ADR 0007). `os_log` sin IDs, nombres ni cookies, ni en Debug. Fixtures anonimizados. El hook de escaneo de secretos ya bloquea los commits | Un test recorre los fixtures de ESPN y falla si aparece algo con forma de `espn_s2`, de un `SWID` distinto del de ejemplo o de un nombre real de la lista de anonimización (FN-037). Un test verifica que `UserDefaults` no contiene la sesión después del onboarding (FN-043) |
| Information disclosure | Un ítem del Llavero huérfano tras un downgrade o un cambio de liga | Se borra al cambiar a Sleeper, al quitar la liga, con «Olvidar sesión» y al arrancar con una configuración que no es de ESPN | Tests con `InMemoryESPNSessionStore` para cada camino (FN-041, FN-044) |
| Denial of service | ESPN limita o bloquea por exceso de llamadas; la app reintenta en bucle | ≤ 1 consulta de marcador cada 60 s por liga en vivo, backoff ×2 con tope de 5 min, y **parada** ante sesión rechazada o respuesta que no se entiende | Con un reloj falso y un `MockESPNAPI` que cuenta llamadas: ≤ 1 por minuto en vivo, ninguna después de una parada (FN-042) |
| Elevation of privilege | Entitlements nuevos para el Llavero o la red | Ninguno nuevo: el sandbox sigue con solo `network.client`. FN-035 mide que el Llavero propio de la app funciona así | `App/FantasyNotch.entitlements` no cambia en ningún PR de ESPN; lo revisa `security-reviewer` |

## Observability
- Categoría `os_log` nueva, `espn`, con el mismo trato que `api`: en Release solo los fallos, en Debug también los ciclos.
- Se registran contadores y estados (`request ok`, `status 4xx/5xx`, `decoding failed`, `session rejected`, `halted`), **nunca** el ID de liga, nombres de equipo o de jugador, ni las cookies.
- `docs/runbook.md` gana una sección de ESPN (FN-046): síntomas habituales (sesión caducada, la API cambió, el Llavero niega el acceso tras actualizar) y cómo borrar los ítems a mano.

## Rollout and rollback
- **Sin flag:** es una app de escritorio sin servidor. ESPN llega con v0.3.0, como un release normal (runbook §Cortar un release).
- **Promoción:** antes del tag, la prueba de humo del runbook también para ESPN, con la liga del humano: conectar, ver el marcador, renovar y olvidar la sesión.
- **Rollback:** se baja v0.2.0. Sleeper sigue funcionando (`settingsVersion` 1), una configuración de ESPN pasa por el onboarding, y el ítem del Llavero que queda se borra a mano según el runbook.
- **Si la API de ESPN cambia después del release:** la app se detiene con «ESPN cambió su respuesta» (spec), y hace falta una versión nueva. No hay arreglo en remoto.

## Cost
USD 0: sin servidores, como el resto del proyecto. Por cada 1 000 usuarios de ESPN el coste es solo para ESPN: unas 60 consultas por hora por usuario con partidos en vivo, dentro del límite del principio 4.

## Tasks
En `.uak/TASKS.md`, cada una empieza con un test que falla (o con las preguntas medibles, en el spike):

| ID | Qué | Depende de |
|---|---|---|
| FN-035 | Spike: API de ESPN con la liga real del humano (en playoffs), Llavero con dos builds, estado de los partidos | — (necesita la liga del humano) |
| FN-036 | Refactor: `ScoreSource` y parada en `MatchupPoller`, sin cambiar Sleeper | — |
| FN-041 | Ajustes por plataforma (`platform`, `espn*`, `settingsVersion` 1/2) y downgrade comprobado | — |
| FN-037 | Contrato de ESPN: target `ESPNKit`/`ESPNKitMocks`, `ESPNAPI`, modelos, fixtures anonimizados | FN-035 |
| FN-038 | `LiveESPNAPI`: lista de hosts, cookies solo a ESPN, redirects cortados | FN-037 |
| FN-039 | `ESPNCredentials` y sesión en el Llavero | FN-035, FN-037 |
| FN-040 | `ESPNMatchupMapper`: de ESPN a `MatchupSnapshot` | FN-037 |
| FN-042 | `ESPNScoreSource` y ventana de juego de ESPN | FN-036, FN-038, FN-039, FN-040 |
| FN-043 | Lógica del onboarding de ESPN (liga, sesión, equipo) | FN-037, FN-039, FN-041 |
| FN-044 | App: `AppModel` por plataforma, estados de parada, menú de la sesión | FN-042, FN-043 |
| FN-045 | App: pantallas del onboarding de ESPN | FN-044 |
| FN-046 | Documentación: guía de la sesión, README, CHANGELOG 0.3.0, runbook | FN-045 |

Camino crítico: FN-035 → FN-037 → FN-038/FN-039/FN-040 → FN-042 → FN-044 → FN-045 → FN-046. FN-036 y FN-041 no esperan al spike y pueden avanzar mientras se crea la liga.
