# PROJECT · FantasyNotch (marathon mode)

> The project constitution. Humans change it by reviewed PR. uak reads the last block from the remote `main`.

## Purpose
Para jugadores de Fantasy Football en **Sleeper** o **ESPN** que usan una MacBook con notch: ver el marcador de su matchup de la semana **en vivo, en el notch**, sin abrir el navegador ni la app del teléfono.
Resultado medible: el marcador del notch refleja un cambio de puntos de Sleeper en ≤ 60 s en el caso típico y ≤ 120 s en el peor (Sleeper cachea `/matchups` 60 s; más su latencia propia), con impacto de energía "bajo" en el Monitor de Actividad. Para ESPN el objetivo es el mismo, pero la cifra no vale hasta que el spike de ESPN mida su caché y su latencia.

## Non-negotiable principles
1. **Privado por diseño:** sin backend, sin cuentas propias de FantasyNotch, sin telemetría. Los datos del usuario viven solo en su Mac: su username de Sleeper (público) o el ID de su liga de ESPN. El único secreto es la sesión de ESPN del usuario (`espn_s2` y `SWID`), necesaria solo para ligas privadas: se guarda únicamente en el Llavero de macOS, solo se envía a los hosts de ESPN, nunca se escribe en logs, cachés ni ajustes, y se borra al quitar la liga. No hay secretos en el repositorio: los fixtures de ESPN van anonimizados.
2. Nothing reaches `main` without green CI and human CODEOWNERS approval.
3. Every decision that is costly to reverse has an ADR (`docs/adr/`): target de macOS, dependencias nuevas, formato de caché, estrategia de polling.
4. **Buen ciudadano de las APIs de Sleeper y ESPN:** ≤ 1 llamada a `/matchups` cada 60 s por liga con partidos en vivo, polling largo o pausado fuera de juego, `/players/nfl` como máximo 1 vez al día, backoff exponencial ante 429/5xx. Con ESPN, igual: ≤ 1 consulta de marcador cada 60 s por liga en vivo y el mismo backoff. Su API no es pública ni está documentada: si cambia, rechaza la sesión o bloquea las llamadas, la app lo dice y deja de consultar en vez de reintentar en bucle.
5. **Respetuosa:** nunca roba el foco ni bloquea clics hacia otras apps, y en Macs sin notch cae a la barra de menú. Dentro del notch puede ser vistosa: animaciones cuidadas al estilo de macOS, siempre respetando «Reducir movimiento».
6. **MIT y código limpio:** no se copia código de proyectos GPL (MenuScores, boring.notch); solo se usan como referencia de arquitectura.

## Stack
| Capa | Elección |
|---|---|
| Lenguaje | Swift 6 (strict concurrency) |
| UI | SwiftUI + AppKit donde haga falta; `MenuBarExtra`, `LSUIElement` (sin ícono en el Dock) |
| Notch | DynamicNotchKit (SPM, MIT) |
| Red | `URLSession` async/await + `Codable`, sin dependencias |
| Persistencia | `@AppStorage` (ajustes) + JSON en Application Support (caché de jugadores) + Llavero (solo la sesión de ESPN) |
| Arranque | `SMAppService` (abrir al iniciar sesión) |
| Proyecto | XcodeGen (`project.yml`); el `.xcodeproj` no se versiona |
| Tests | Swift Testing + fixtures JSON reales de Sleeper y de ESPN, anonimizados (sin red en los tests) |
| Formato | `swift-format` |
| CI | GitHub Actions, runner macOS |
| Target mínimo | macOS 14 Sonoma, Apple Silicon |

## Estructura
```text
project.yml                 # XcodeGen
App/                        # target de la app: SwiftUI, notch, menu bar, ajustes
Packages/SleeperKit/        # Swift Package sin UI
  Sources/SleeperKit/API/       # cliente Sleeper, endpoints, modelos Codable
  Sources/SleeperKit/Domain/    # matchup, puntajes, proyecciones
  Sources/SleeperKit/Polling/   # scheduler adaptativo (actor)
  Tests/SleeperKitTests/Fixtures/
docs/adr/
```

## Verify
```bash
swift test --package-path Packages/SleeperKit
xcodegen generate && xcodebuild -scheme FantasyNotch -destination 'platform=macOS' build
```

## Alcance del MVP
- Onboarding: el usuario escribe su username de Sleeper y elige una liga.
- Vista compacta en el notch: avatar + marcador propio vs rival, en verde si va ganando y en rojo si va perdiendo.
- Vista expandida (hover/clic): ambos equipos, puntos y proyección, jugadores pendientes de jugar.
- Polling adaptativo: 60 s en vivo, minutos entre partidos, 30–60 min sin juegos, pausa al dormir la Mac.
- Menú en la barra: cambiar de liga, refrescar, abrir al iniciar sesión, salir.

## Alcance de ESPN (v0.3.0)
- Onboarding: elegir Sleeper o ESPN. En ESPN, el usuario da el ID de su liga (de la URL) y, si la liga es privada, su sesión de ESPN. Cómo se obtiene la sesión lo decide un ADR.
- Con ESPN, las mismas vistas compacta y expandida, el mismo polling adaptativo y los mismos avisos de puntos que con Sleeper.
- Si la sesión caduca o la API de ESPN deja de responder como se espera, la app lo dice en el notch y en el menú, y deja de consultar hasta que el usuario la renueve.

**Fuera de alcance (por ahora):** otras plataformas (Yahoo, NFL.com, etc.), varias ligas a la vez en el notch (una liga activa, de Sleeper o de ESPN), notificaciones del sistema (Centro de notificaciones; los avisos dentro del notch no lo son), iOS/widgets, firma y notarización, Sparkle.

## Non-functional requirements (measurable)
| Attribute | Target | Measured by |
|---|---|---|
| Frescura | cambio visible ≤ 60 s típico y ≤ 120 s en el peor caso tras la actualización en Sleeper | log con timestamp de respuesta vs cambio de `points` |
| CPU | < 1 % promedio con polling en vivo | Instruments / Monitor de Actividad |
| Memoria | < 100 MB residentes | Instruments |
| Energía | impacto "bajo" en Monitor de Actividad | revisión manual en un día de juegos |
| Red | ≤ 4 llamadas/min por liga en vivo; `/players/nfl` ≤ 1/día; ESPN ≤ 1 consulta de marcador/min por liga en vivo | contador de requests en logs de debug |
| Arranque | < 2 s hasta mostrar el último marcador en caché | medición manual / `os_signpost` |
| Coverage | ≥ 80 % en `SleeperKit` y en el código de ESPN sin UI | `swift test --enable-code-coverage` |
| Cost | USD 0 (sin servidores) | — |

## Environments and ownership
| Env | URL | Deploys | Secrets in |
|---|---|---|---|
| dev | local (Xcode) | build local | ninguno |
| release | GitHub Releases (`.zip` sin firmar) | a human, via a semver tag | ninguno en el proyecto; la sesión de ESPN de cada usuario, en su Llavero |

CODEOWNERS: `* → @FerVarg24` · Mantenedor: @FerVarg24 · Runbook: `docs/runbook.md` (pendiente).

## Executable config
```text
Mode: marathon
Backlog-Proposed-Epoch: 0
Backlog-Approved: yes
Autonomy: yes
Auto-Merge: no
Review-Mode: claims
Plan-Channel: main
Freeze-Epoch: 0
Lease-Seconds: 14400
Review-Lease-Seconds: 86400
Events-Per-Session: 150
Checkpoint-Percent: 60
Merge-Lease-Seconds: 1800
Merge-Wait-Seconds: 180
Max-Parallel-Subagents: 3
Opus-Subagents-Per-Session: 4
Pace: auto
Subagent-Hard-Cap: 4
Strong-Hard-Cap: 4
Subagents-Per-Session: 30
Subagents-Per-Machine: 6
Subagent-Burst-Per-Minute: 6
Max-Worktree-Agents: 4
Blackbox: on
Additive-Paths: -
```
