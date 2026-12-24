# TASKS · stateless backlog

State lives on the `claims` branch (`uak status`); this file holds only tasks. IDs are `FN-NNN`. Spec: `docs/specs/001-mvp/` · ADRs: `docs/adr/`.
Priority is `P0/P1/P2`. Type is `setup/contract/spike/feature/bug/integration/demo/docs`. Check the graph with `uak graph`.

Format rules (the CLI parses them):
- `Depends on:` real IDs separated by commas, or `None`. It blocks the claim until they are INTEGRATED. Text in parentheses is ignored.
- `Uses contract:` soft dependency. It never blocks; it routes contract notices. Work against the mock.
- `Paths:` relative paths separated by commas; directories end in `/`. Reserve everything you will touch.
- `Verify:` one exact command that exits 0 when the task is done.
- `Estimate:` minutes or hours, used for the critical path.

## FN-001 · Esqueleto: proyecto XcodeGen, app de barra de menú, paquete SleeperKit y CI

- **Type:** setup
- **Priority:** P0
- **Estimate:** 2 h
- **Rubric / Spec:** ADR 0001, 0002, 0004 · `docs/specs/001-mvp/spec.md`
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-002
- **Paths:** project.yml, App/FantasyNotchApp.swift, App/Info.plist, App/FantasyNotch.entitlements, App/Assets.xcassets/, Packages/SleeperKit/Package.swift, Packages/SleeperKit/Sources/SleeperKit/SleeperKit.swift, Packages/SleeperKit/Sources/SleeperKitMocks/SleeperKitMocks.swift, Packages/SleeperKit/Tests/SleeperKitTests/SmokeTests.swift, .github/workflows/ci.yml, .swift-format, scripts/verify.sh, LICENSE
- **Freeze-Allowed:** no
- **Acceptance:**
  - `project.yml`: target `FantasyNotch` (macOS 14, arm64, `LSUIElement`, App Sandbox con solo `network.client`, firma ad-hoc), dependencia DynamicNotchKit `exactVersion: 1.1.0` y paquete local `Packages/SleeperKit`
  - `Package.swift` (swift-tools 6.0, macOS 14): targets `SleeperKit`, `SleeperKitMocks` (con `resources: [.process("Fixtures")]`) y `SleeperKitTests`; strict concurrency
  - La app arranca con un `MenuBarExtra` (ítem "Salir") y sin ícono en el Dock
  - `scripts/verify.sh` corre `swift test --package-path Packages/SleeperKit` + `xcodegen generate` + `xcodebuild build` y sale 0
  - `.github/workflows/ci.yml` corre `scripts/verify.sh` en `macos-latest` en cada PR
  - `LICENSE` MIT con copyright de FerVarg24
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir `Packages/SleeperKit/Package.swift` y un `SmokeTests.swift` que falle

## FN-002 · Contrato: modelos de Sleeper, protocolo SleeperAPI, MatchupSnapshot, mocks y fixtures

- **Type:** contract
- **Priority:** P0
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` · `docs/specs/001-mvp/plan.md` §Contracts
- **Depends on:** FN-001
- **Uses contract:** None
- **Related:** FN-003, FN-005, FN-007
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/API/Models/, Packages/SleeperKit/Sources/SleeperKit/API/SleeperAPI.swift, Packages/SleeperKit/Sources/SleeperKit/Domain/Models/, Packages/SleeperKit/Sources/SleeperKitMocks/Fixtures/, Packages/SleeperKit/Sources/SleeperKitMocks/MockSleeperAPI.swift, Packages/SleeperKit/Sources/SleeperKitMocks/MatchupSnapshot+Preview.swift, Packages/SleeperKit/Tests/SleeperKitTests/ModelDecodingTests.swift, docs/DESIGN.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Modelos `Codable` para `NFLState`, `SleeperUser`, `League`, `LeagueUser`, `Roster`, `Matchup`, `Player` con opcionales donde Sleeper omite campos
  - `SleeperAPI` y `MatchupSnapshot`/`TeamScore`/`StarterLine`/`PlayStatus` exactamente como en plan.md §Contracts (cambios = `uak msg impact:FN-002 --kind contract`)
  - Fixtures JSON reales y anonimizados (sin usernames reales) de cada endpoint en `SleeperKitMocks/Fixtures/`, incluyendo un matchup en vivo, una semana de bye y un JSON inválido
  - `MockSleeperAPI` sirve los fixtures; `MatchupSnapshot.preview*` para previews de SwiftUI
  - Un JSON inválido produce un error tipado, sin crash
  - `docs/DESIGN.md` provisional: medidas de la vista compacta/expandida, colores (ganando/perdiendo/empate/desactualizado), tipografía monoespaciada para números
- **Verify:** `swift test --package-path Packages/SleeperKit --filter ModelDecodingTests`
- **Next step:** Grabar fixtures con `curl` de `/state/nfl` y de una liga pública, y escribir `ModelDecodingTests` que fallen

## FN-003 · Spike: proyecciones, estado de partidos y frecuencia de actualización en Sleeper

- **Type:** spike
- **Priority:** P0
- **Estimate:** 1 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Open questions · ADR 0003
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-002, FN-007, FN-008
- **Paths:** docs/spikes/003-sleeper-live-data.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Documenta si existe un endpoint usable para proyecciones y para el estado/horario de los partidos NFL (URL, ejemplo de respuesta, si es oficial o no documentado, riesgo)
  - Propone cómo decidir "hay partidos en vivo" para el poller y cómo derivar `PlayStatus` por jugador
  - Incluye un script `curl` para medir la frecuencia de cambio de `points` un domingo, y su resultado si ya se midió
  - Recomendación final: qué entra en el MVP y qué queda fuera
- **Verify:** `test -s docs/spikes/003-sleeper-live-data.md`
- **Next step:** Consultar `/state/nfl` y `/league/{id}/matchups/{week}` de una liga pública y anotar los campos

## FN-004 · Spike: vista compacta de DynamicNotchKit y comportamiento sin notch

- **Type:** spike
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Open questions · ADR 0002
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-009, FN-011
- **Paths:** docs/spikes/004-dynamicnotchkit.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Documenta la API de DynamicNotchKit 1.1.0 para contenido compacto a izquierda/derecha del notch, expandir por hover/clic y cerrar
  - Documenta qué pasa en una pantalla sin notch o con monitor externo como principal
  - Prototipo en un directorio temporal (no versionado); el doc incluye el snippet mínimo que funcionó y capturas o descripción
- **Verify:** `test -s docs/spikes/004-dynamicnotchkit.md`
- **Next step:** Crear un paquete temporal con DynamicNotchKit y mostrar texto fijo en modo compacto

## FN-005 · Cliente LiveSleeperAPI con timeouts, límites y errores tipados

- **Type:** feature
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Onboarding, §Actualización · plan.md §Threat model
- **Depends on:** FN-002
- **Uses contract:** None
- **Related:** FN-008, FN-010
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/API/Client/, Packages/SleeperKit/Sources/SleeperKit/API/SleeperAPI.swift, Packages/SleeperKit/Tests/SleeperKitTests/API/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Implementa `SleeperAPI` con `URLSession` async/await contra `https://api.sleeper.app/v1` (host fijo; rechaza otros hosts)
  - Timeout 10 s (30 s para `/players/nfl`), límite de respuesta 20 MB, mapea 404 → `.notFound`, 429 → `.rateLimited`, 5xx → `.server`
  - Amplía `SleeperAPIError` (contrato de FN-002) con `rateLimited`, `server(status:)`, `responseTooLarge` e `invalidRequest(detail:)`; avisar con `uak msg related:FN-005 --kind contract` antes de hacer push
  - Tests con `URLProtocol` stub sobre los fixtures; ninguna llamada real a la red en tests
  - El username y los IDs se loguean con `privacy: .private`
- **Verify:** `swift test --package-path Packages/SleeperKit --filter LiveSleeperAPITests`
- **Next step:** Escribir un test que falle para `user(username:)` con un `URLProtocol` stub

## FN-006 · Caché de jugadores en disco (máx. 1 descarga al día)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Actualización · ADR 0003
- **Depends on:** FN-002
- **Uses contract:** None
- **Related:** FN-007, FN-008
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Cache/, Packages/SleeperKit/Tests/SleeperKitTests/Cache/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `PlayerCache` guarda solo `player_id`, `full_name`, `position`, `team` + `fetchedAt` en `Application Support/FantasyNotch/players-v1.json`
  - Si el archivo tiene menos de 24 h no llama a la API; si falla la descarga usa la copia vieja
  - Directorio y reloj inyectables en tests
- **Verify:** `swift test --package-path Packages/SleeperKit --filter PlayerCacheTests`
- **Next step:** Escribir un test que falle: con caché de 1 h no se llama a `players()`

## FN-007 · MatchupResolver: de datos crudos a MatchupSnapshot

- **Type:** feature
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Vista compacta, §Vista expandida
- **Depends on:** FN-002
- **Uses contract:** FN-003
- **Related:** FN-006, FN-009
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Domain/Resolver/, Packages/SleeperKit/Tests/SleeperKitTests/Domain/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Dado `userId`, `rosters`, `leagueUsers`, `matchups` y jugadores, encuentra el roster del usuario y su rival por `matchup_id`
  - Arma `TeamScore` con nombre de equipo (`metadata.team_name` o `display_name`), avatar (`sleepercdn.com/avatars/thumbs/…`), puntos y titulares con sus puntos
  - Semana de bye o sin `matchup_id` → `opponent == nil`
  - `PlayStatus` según la recomendación del spike FN-003 (o `.unknown` si no hay datos)
- **Verify:** `swift test --package-path Packages/SleeperKit --filter MatchupResolverTests`
- **Next step:** Escribir un test que falle con el fixture de matchup en vivo

## FN-008 · MatchupPoller: polling adaptativo, backoff y pausa

- **Type:** feature
- **Priority:** P0
- **Estimate:** 5 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Actualización · ADR 0003
- **Depends on:** FN-002, FN-003
- **Uses contract:** FN-005, FN-006, FN-007
- **Related:** FN-011
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Polling/, Packages/SleeperKit/Tests/SleeperKitTests/Polling/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `actor MatchupPoller` publica `AsyncStream<MatchupSnapshot>`; reloj, API y resolver inyectables
  - Intervalos de ADR 0003 (15 s en vivo / 5 min día de juego / 30 min sin juegos); nunca dos llamadas a `/matchups` con menos de 15 s
  - Backoff ×2 con tope de 5 min ante 429/5xx; `isStale = true` tras 2 refrescos fallidos
  - `pause()`/`resume()` (resume refresca de inmediato); `refreshNow()`
  - En debug, log del instante en que cambian los `points` (medición de frescura)
- **Verify:** `swift test --package-path Packages/SleeperKit --filter MatchupPollerTests`
- **Next step:** Escribir un test que falle con reloj falso: en vivo, 2 ticks a 15 s = 2 llamadas

## FN-009 · Vistas del notch: compacta y expandida

- **Type:** feature
- **Priority:** P0
- **Estimate:** 5 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Vista compacta, §Vista expandida · `docs/DESIGN.md`
- **Depends on:** FN-002, FN-004
- **Uses contract:** FN-007
- **Related:** FN-011
- **Paths:** App/Notch/, Packages/SleeperKit/Sources/SleeperKit/Display/, Packages/SleeperKit/Tests/SleeperKitTests/Display/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Compacta: avatar a la izquierda, `mis – rival` con 1 decimal a la derecha; verde/rojo/blanco según el marcador; estado "Sin matchup" y "desactualizado"
  - Expandida (hover/clic): ambos equipos con avatar, nombre, total y titulares con puntos; los pendientes marcados
  - Un `NotchController` que recibe `MatchupSnapshot` y muestra/actualiza/cierra la notch con DynamicNotchKit
  - Previews de SwiftUI con `MatchupSnapshot.preview*`; tests de la lógica de color/formato
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir el test del formateo `112.4 – 98.7` y el color por estado

## FN-010 · Onboarding, ajustes y menú de la barra

- **Type:** feature
- **Priority:** P0
- **Estimate:** 5 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Onboarding, §Barra de menú
- **Depends on:** FN-002
- **Uses contract:** FN-005
- **Related:** FN-011
- **Paths:** App/Onboarding/, App/MenuBar/, App/Settings/, Packages/SleeperKit/Sources/SleeperKit/Onboarding/, Packages/SleeperKit/Tests/SleeperKitTests/Onboarding/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Onboarding: campo de username → lista de ligas NFL de la temporada actual → elegir una; errores inline (no existe / sin red)
  - Persiste `sleeperUserId`, `sleeperUsername`, `leagueId`, `settingsVersion = 1` con `@AppStorage`
  - Menú: refrescar ahora, cambiar de liga, abrir al iniciar sesión (`SMAppService`), salir
  - Funciona contra `MockSleeperAPI` en previews; ViewModel testeable
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Crear `OnboardingViewModel` con un test que falle para username inexistente

## FN-011 · Integración: AppModel, sueño/reactivación y respaldo sin notch

- **Type:** integration
- **Priority:** P0
- **Estimate:** 5 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` (todos los criterios) · plan.md §Design
- **Depends on:** FN-005, FN-006, FN-007, FN-008, FN-009, FN-010, FN-016, FN-017, FN-018
- **Uses contract:** None
- **Related:** FN-013
- **Paths:** App/AppModel/, App/System/, App/FantasyNotchApp.swift, Packages/SleeperKit/Sources/SleeperKit/Integration/, Packages/SleeperKit/Tests/SleeperKitTests/Integration/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `AppModel` (@Observable) crea `LiveSleeperAPI` + `PlayerCache` + `MatchupResolver` + `ScoresGameWindow` + `MatchupPoller` y conecta el stream al `NotchController`. Aquí vive el puente entre FN-007 y FN-008: `MatchupResolver` → `MatchupResolving` y `TeamPlayState` → `TeamGameState`
  - Sin liga configurada abre el onboarding; al elegir liga arranca el poller sin reiniciar
  - `NSWorkspace` sleep/wake y bloqueo de pantalla → `pause()`/`resume()`
  - Sin notch en la pantalla principal → marcador en el título del `MenuBarExtra`
  - Prueba manual documentada en el PR: liga real, semana actual, marcador visible
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Crear `AppModel` con un test que falle: sin `leagueId` el estado es `.onboarding`

## FN-012 · Workflow de release sin firmar

- **Type:** setup
- **Priority:** P1
- **Estimate:** 2 h
- **Rubric / Spec:** ADR 0004
- **Depends on:** FN-001
- **Uses contract:** None
- **Related:** FN-013
- **Paths:** .github/workflows/release.yml, scripts/package-release.sh
- **Freeze-Allowed:** no
- **Acceptance:**
  - Al pushear un tag `v*` (lo crea un humano) compila Release arm64, empaqueta `FantasyNotch.app` en `.zip` y lo sube a GitHub Releases como borrador
  - `scripts/package-release.sh` funciona igual en local
- **Verify:** `bash scripts/package-release.sh --dry-run`
- **Next step:** Escribir `scripts/package-release.sh` con `xcodebuild archive` y `ditto -c -k`

## FN-013 · Documentación: README, CHANGELOG y runbook

- **Type:** docs
- **Priority:** P1
- **Estimate:** 2 h
- **Rubric / Spec:** PROJECT.md §Environments
- **Depends on:** FN-011, FN-012
- **Uses contract:** None
- **Related:** None
- **Paths:** README.md, CHANGELOG.md, docs/runbook.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - README: qué es, captura, instalación sin firmar (clic derecho → Abrir), build desde el código, privacidad, licencia
  - CHANGELOG con la entrada `0.1.0`
  - Runbook: cómo cortar un release, cómo diagnosticar con `log stream --predicate subsystem == "com.fervarg.FantasyNotch"`
- **Verify:** `test -s README.md && test -s CHANGELOG.md && test -s docs/runbook.md`
- **Next step:** Reescribir `README.md`

## FN-014 · Accesibilidad y localización es/en

- **Type:** feature
- **Priority:** P2
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/001-mvp/spec.md` §Non-functional
- **Depends on:** FN-011
- **Uses contract:** None
- **Related:** None
- **Paths:** App/Notch/, App/Onboarding/, App/MenuBar/, App/Settings/, App/Localizable.xcstrings, App/AppModel/AppModel.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Etiquetas de VoiceOver en la vista expandida ("Vas ganando 112.4 a 98.7")
  - Respeta "Reducir movimiento"
  - Textos en `Localizable.xcstrings` en español e inglés
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Agregar `accessibilityLabel` a la vista compacta

## FN-015 · PlayerCache: formato antiguo válido y ruta compatible con sandbox (followup de FN-006)

- **Type:** chore
- **Priority:** P1
- **Estimate:** 1 h
- **Rubric / Spec:** ADR 0003 · notas de la revisión de FN-006 (#29)
- **Depends on:** FN-006
- **Uses contract:** None
- **Related:** FN-011
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Cache/, Packages/SleeperKit/Tests/SleeperKitTests/Cache/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Test: un `players-v1.json` con forma válida pero campos de otra versión (claves extra o `fetchedAt` en otro formato) se trata sin crash; si no decodifica, equivale a "sin caché"
  - Test: `PlayerCache.defaultDirectory` cuelga de `URL.applicationSupportDirectory` y termina en `FantasyNotch` (sin rutas de HOME fijas, para que funcione dentro del sandbox)
- **Verify:** `swift test --package-path Packages/SleeperKit --filter PlayerCacheTests`
- **Next step:** Escribir el test de archivo con claves extra y `fetchedAt` inválido

## FN-016 · Polling en vivo a 60 s según el spike FN-003 (followup de FN-008)

- **Type:** chore
- **Priority:** P1
- **Estimate:** 1 h
- **Rubric / Spec:** `docs/spikes/003-sleeper-live-data.md` §3 y §4 · ADR 0003 · nota de la revisión de FN-008
- **Depends on:** FN-008
- **Uses contract:** None
- **Related:** FN-011
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Polling/, Packages/SleeperKit/Tests/SleeperKitTests/Polling/, docs/adr/0003-adaptive-polling.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - `PollingMode.live` y `minimumMatchupGap` pasan de 15 s a 60 s, definidos en un solo lugar; los demás intervalos (5 min día de juego, 30 min sin partidos) y el backoff ×2 con tope de 5 min no cambian
  - Los tests de `MatchupPollerTests` que fijan 15 s se actualizan a 60 s: es un cambio de criterio autorizado por esta tarea, no se relaja ningún otro test
  - ADR 0003: la tabla dice 60 s en vivo para `/matchups` y la sección de alternativas explica por qué se descarta 15 s (Sleeper cachea la respuesta 60 s, spike 003 §3); se anota que `/scores` a 15 s queda para cuando exista `GameWindowProviding`
- **Verify:** `swift test --package-path Packages/SleeperKit --filter MatchupPollerTests`
- **Next step:** Cambiar los tests de intervalo en vivo a 60 s y verlos fallar

## FN-017 · Proveedor real de ventana de juego: consulta a `scores` (GameWindowProviding)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/spikes/003-sleeper-live-data.md` §1.3 y §2 · ADR 0003 · plan.md §Threat model (host nuevo)
- **Depends on:** FN-005, FN-008
- **Uses contract:** FN-008, FN-003
- **Related:** FN-011, FN-016
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/API/Client/ScoresClient.swift, Packages/SleeperKit/Sources/SleeperKit/API/Client/ScoresGameWindow.swift, Packages/SleeperKit/Tests/SleeperKitTests/API/ScoresClientTests.swift, Packages/SleeperKit/Tests/SleeperKitTests/API/ScoresGameWindowTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ScoresClient` pide `GET https://api.sleeper.com/scores/nfl/regular/{season}/{week}` (endpoint **no documentado**, otro host que `LiveSleeperAPI`): host fijo `api.sleeper.com` que rechaza otros hosts y redirecciones, segmentos de ruta validados como en `LiveSleeperAPI`, timeout 10 s, límite 20 MB, sin cookies ni caché, mismos errores tipados de `SleeperAPIError`, IDs con `privacy: .private`. No modifica `LiveSleeperAPI` ni su host `api.sleeper.app`
  - Decodifica solo los campos que usa (`status`, `start_time`, `metadata.home_team`, `away_team`, `is_in_progress`, `is_over`, `has_started`, `canceled`), todos opcionales: un cambio de forma da `SleeperAPIError.decoding`, nunca un crash
  - `ScoresGameWindow: GameWindowProviding` con reloj inyectable, según spike 003 §2: `.live` si algún partido tiene `is_in_progress == true` o `status == "in_game"`; `.gameDay` si hay partidos con `start_time` en las próximas 24 h o `has_started` sin `is_over`; `.idle` en otro caso. `teamStates` por código de equipo (`home_team`/`away_team`): `.inProgress`, `.preGame` u `.over`
  - Si `scores` falla, `window(forWeek:)` lanza y el poller conserva el modo anterior (FN-008). Función pura de respaldo por horario (domingo 12:00–24:00 ET, jueves y lunes 20:00–24:00 ET → `.gameDay`) que nunca devuelve `.live`
  - Tests con `URLProtocol` stub y JSON incrustado con la forma que documenta el spike; ninguna llamada real a la red en tests. El estado `in_game`, el reloj y el down & distance nunca se observaron en un partido en vivo: marcarlos "sin verificar" en el PR
  - `security-reviewer` revisa el PR (host nuevo y endpoint no documentado); un hallazgo HIGH bloquea
- **Verify:** `swift test --package-path Packages/SleeperKit --filter Scores`
- **Next step:** Escribir un test que falle: un partido con `is_in_progress: true` da `.live`

## FN-018 · Poller: mínimo propio y backoff para la consulta de `scores` (followup de FN-008 y FN-017)

- **Type:** chore
- **Priority:** P0
- **Estimate:** 3 h
- **Rubric / Spec:** revisión de seguridad de FN-017 (hallazgos MED) · plan.md §Threat model, fila DoS · ADR 0003
- **Depends on:** FN-016, FN-017
- **Uses contract:** FN-008, FN-017
- **Related:** FN-011
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Polling/, Packages/SleeperKit/Tests/SleeperKitTests/Polling/
- **Freeze-Allowed:** no
- **Acceptance:**
  - La consulta al `GameWindowProviding` tiene su propio mínimo de 60 s entre llamadas (o reutiliza la última `GameWindow` mientras no hayan pasado 60 s), también tras `pause()`/`resume()` repetidos y `refreshNow()`: un test con un proveedor espía cuenta las llamadas con el reloj falso
  - Un `rateLimited`, `server` o `network` del proveedor de ventana cuenta como fallo y aplica el backoff ×2 con tope de 5 min al propio proveedor (se conserva el modo anterior); hoy el `try?` de `updateGameWindow` los traga
  - Tras 3 fallos seguidos del proveedor, el modo `.live` baja a `.gameDay` hasta que una llamada vuelva a funcionar: sin confirmación de `scores` no se sostiene el modo más agresivo
  - Los tests existentes de `MatchupPollerTests` no se relajan; solo se añaden los nuevos
- **Verify:** `swift test --package-path Packages/SleeperKit --filter MatchupPollerTests`
- **Next step:** Escribir un test que falle: tres `resume()` seguidos hacen una sola llamada al proveedor de ventana

## FN-019 · Spec y plan: frescura y mínimo entre llamadas a 60 s (followup de FN-016)

- **Type:** chore
- **Priority:** P1
- **Estimate:** 30 min
- **Rubric / Spec:** ADR 0003 (enmendado en FN-016) · spike FN-003 §3 · decisión del humano de actualizar el spec
- **Depends on:** FN-016
- **Uses contract:** None
- **Related:** None
- **Paths:** docs/specs/001-mvp/spec.md, docs/specs/001-mvp/plan.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - `spec.md` §Non-functional, línea "Frescura": ya no promete ≤ 15 s; dice ≤ 60 s en el caso típico y ≤ 120 s en el peor (caché de 60 s de Sleeper más un ciclo de 60 s), a confirmar con la medición del spike FN-003
  - `plan.md` fila "Denial of service": la prueba dice "nunca < 60 s entre llamadas a `/matchups`"
  - `git grep -n '15 s' docs/specs/001-mvp/` no devuelve nada que describa el intervalo de `/matchups` (la línea de `spec.md` §Actualización ya dice 60 s)
  - No se toca `.uak/PROJECT.md` (es del humano; sigue con 15 s en las líneas 7, 13, 54 y 62)
- **Verify:** `! git grep -n -E 'Frescura: cambio visible ≤ 15|nunca < 15 s' -- docs/specs/001-mvp/`
- **Next step:** Reescribir la línea de Frescura en `spec.md`

## FN-020 · README: captura real del notch (followup de FN-013)

- **Type:** docs
- **Priority:** P2
- **Estimate:** 15 min
- **Rubric / Spec:** criterio "captura" de FN-013, que quedó pendiente por decisión del humano
- **Depends on:** FN-013
- **Uses contract:** None
- **Related:** None
- **Paths:** README.md, docs/images/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Hay una captura **real** del notch de la app mostrando un matchup en `docs/images/notch.png`. La aporta el humano: un agente no puede inventarla ni generarla con datos falsos; si la captura usa datos de ejemplo (previews con `MockSleeperAPI`), el README lo dice en el pie de la imagen
  - El README sustituye el aviso "Captura: pendiente" por la imagen, con texto alternativo que describa lo que se ve (equipo, marcador y estado)
  - La imagen no contiene datos personales: ni el usuario de Sleeper real ni nombres de ligas privadas
- **Verify:** `test -s docs/images/notch.png && grep -q 'docs/images/notch.png' README.md && ! grep -q 'Captura:\*\* pendiente' README.md`
- **Next step:** Esperar la captura del humano y añadirla a `docs/images/notch.png`

## FN-021 · Runbook: registrar lo verificado en un Mac real el 2026-11-28 (followup de FN-013)

- **Type:** docs
- **Priority:** P2
- **Estimate:** 30 min
- **Rubric / Spec:** pruebas manuales en un Mac real del 2026-11-28 (build Debug de `main` en `27c4c6d`, logs de `com.fervarg.FantasyNotch`)
- **Depends on:** FN-013
- **Uses contract:** None
- **Related:** None
- **Paths:** docs/runbook.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Una sección "Verificado en un Mac real" con fecha, build probada y cómo se comprobó cada cosa (log, el humano o comprobación directa): bloqueo de pantalla, pantalla apagada y suspensión (pausa y reanudación con refresco inmediato, y reanuda solo cuando se levanta el último motivo de pausa), monitor externo sin notch, "Abrir al iniciar sesión", VoiceOver y "Reducir movimiento" en la vista expandida, modo "día de juego" tras consultar `scores`, y que las dos rutas del contenedor existen
  - "Pendiente de verificar" queda solo con lo que sigue sin probar: el valor real de `in_game` y el modo en vivo, el pulso de "jugando" con "Reducir movimiento", la frescura medida, el camino "Abrir de todos modos" de macOS 15 y el efecto real de `defaults delete`/`rm` (las rutas existen, pero no se ejecutó el borrado)
  - La tabla de síntomas deja de decir "sin verificar" en lo ya probado y añade el parpadeo del notch de menos de 1 s al despertar como comportamiento conocido e inofensivo
  - No se inventan resultados: lo que el humano reportó sin detalle (por ejemplo la frase exacta de VoiceOver) se marca así
- **Verify:** `grep -q 'Verificado en un Mac real' docs/runbook.md && ! grep -q 'no se han probado en un Mac real' docs/runbook.md && ! grep -q 'Sin verificar en una app firmada ad hoc' docs/runbook.md`
- **Next step:** Añadir la sección "Verificado en un Mac real" al runbook


## FN-022 · Spike: forma del aviso en el notch (A zonas compactas frente a B píldora)

- **Type:** spike
- **Priority:** P0
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Presentación, §Open questions · `docs/spikes/004-dynamicnotchkit.md`
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-027
- **Paths:** docs/spikes/005-scoring-alert-form.md, docs/adr/0006-scoring-alert-form.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Un prototipo **desechable** (fuera del repositorio, como el del spike FN-004) probado en un Mac con notch con las dos formas: **A)** las dos zonas del compacto cambian de contenido y crecen hacia los lados; **B)** una píldora que baja del notch (estado expandido con contenido pequeño). Requiere a una persona con un Mac con notch
  - Para cada forma se registra con evidencia: fluidez de la animación (sin tirones visibles), ancho o tamaño máximo sin tapar iconos de la barra de menús, si **bloquea clics** hacia otras apps y si **roba el foco** (la app activa no cambia), cómo reacciona al hover y al clic durante un aviso, y el aspecto con «Reducir movimiento»
  - Se compara con una animación al estilo de macOS (resorte suave) y se anota qué parámetros se ven bien
  - El documento termina con una línea `Decisión: A`, `Decisión: B` u otra, con las razones, y el ADR 0006 la recoge
  - No se versiona código del prototipo. Lo que no se pudo medir se declara como tal
- **Verify:** `test -s docs/spikes/005-scoring-alert-form.md && grep -q '^Decisión: ' docs/spikes/005-scoring-alert-form.md && test -s docs/adr/0006-scoring-alert-form.md`
- **Next step:** Escribir en `docs/spikes/005-scoring-alert-form.md` las preguntas medibles del spike, cada una con cómo se mide

## FN-023 · Fixtures reales de /matchups consecutivos, sin datos personales

- **Type:** setup
- **Priority:** P0
- **Estimate:** 2 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Non-functional (Calidad) · plan §Data and migrations, §Threat model
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-024
- **Follow-up of:** FN-002
- **Paths:** Packages/SleeperKit/Sources/SleeperKitMocks/Fixtures/recorded/, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/RecordedFixturesTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - De la grabación del 2026-11-29 (`~/Documents/FantasyNotch-recordings/2026-11-29/`, **fuera del repositorio**) se eligen entre 10 y 20 respuestas consecutivas de `/matchups` que incluyan cambios de puntos: como mínimo una anotación de un titular propio, una de un titular del rival y, si las hay, varias entre dos consultas. Se copian **sin transformar** como `matchups_rec_NNNN.json`, numeradas en el orden de consulta
  - Si la grabación capturó un partido en juego, se añade una muestra de `scores` como `scores_rec_live.json` para fijar el valor real de `status`; si no, se declara pendiente
  - `RecordedFixturesTests` comprueba que cada fixture decodifica con `SleeperDecoder`, que sus claves son solo las del contrato de `Matchup`, y que **ninguno contiene el ID de la liga ni claves de usuario**
  - `recorded/README.md` documenta el origen (real, fecha, intervalo de 60 s, sin transformar) y cómo se eligieron las respuestas
  - Si la grabación no existe o no tiene cambios de puntos, la tarea se bloquea y lo dice; no se inventan datos
- **Verify:** `swift test --package-path Packages/SleeperKit --filter RecordedFixturesTests`
- **Next step:** Escribir `RecordedFixturesTests` con un test que falle: debe haber al menos 10 fixtures `matchups_rec_*` que decodifican

## FN-024 · ScoringEvent y ScoringEventDetector (lógica pura)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Detección · ADR 0005 · plan §Contracts
- **Depends on:** FN-023
- **Uses contract:** None
- **Related:** FN-025, FN-028
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringEvent.swift, Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringEventDetector.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringEventDetectorTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ingest` devuelve un evento por cada titular presente del mismo lado en los dos snapshots cuya diferencia sea ≥ 0.1, con `leagueId`, semana, lado, jugador, diferencia con signo y hora; varias jugadas entre consultas salen sumadas; el rival y las diferencias negativas funcionan igual
  - Sin snapshot previo de la misma semana (arranque, cambio de semana, `reset()` tras cambiar de liga) no hay eventos y el entrante es la nueva base; con más de 10 minutos entre snapshots tampoco
  - Un titular que entra o sale de la alineación no genera evento; un snapshot repetido (`isStale`) tampoco
  - Robusto ante valores raros: `nan`, infinitos y diferencias absurdas (±1000) se ignoran
  - Con la secuencia real de fixtures, se comprueba que la suma de diferencias de cada lado coincide con el cambio de su total (±0.05) en las consultas sin cambio de alineación; si no coincide, se documenta por qué
- **Verify:** `swift test --package-path Packages/SleeperKit --filter ScoringEventDetectorTests`
- **Next step:** Escribir un test que falle: dos snapshots donde un titular propio pasa de 0.0 a 6.0 dan un evento `.mine` con diferencia 6.0

## FN-025 · ScoringAlertQueue (carrusel, lógica pura)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Presentación · plan §Contracts
- **Depends on:** FN-024
- **Uses contract:** FN-024
- **Related:** FN-027, FN-028
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringAlertQueue.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringAlertQueueTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `next()` devuelve las tarjetas ordenadas por diferencia absoluta, de mayor a menor, con orden estable en empates
  - De una misma consulta salen como máximo 4 tarjetas y, si hay más, una tarjeta final `.more(N)` con N correcto
  - Si llegan eventos mientras hay tarjetas en cola, se añaden combinando las del mismo jugador y lado (suma de diferencias), con un máximo de 8 en cola; lo que sobra se resume en `.more(N)`
  - Con `includeRival: false` no entra ningún evento del rival; `discard()` vacía la cola; sin tarjetas `next()` devuelve `nil`
  - Con 100 eventos la cola no crece sin límite
- **Verify:** `swift test --package-path Packages/SleeperKit --filter ScoringAlertQueueTests`
- **Next step:** Escribir un test que falle: con 6 eventos `next()` da 4 tarjetas y una `.more(2)`

## FN-026 · Ajustes de los avisos: claves, interruptores del menú y textos es/en

- **Type:** feature
- **Priority:** P1
- **Estimate:** 2 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Control · plan §Data and migrations
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-027, FN-028
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/AlertSettings.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/AlertSettingsTests.swift, App/MenuBar/MenuBarContent.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - `AlertSettings` define las claves exactas `scoringAlertsEnabled` y `scoringAlertsIncludeOpponent`, ambas `Bool` con valor `true` cuando no existen en `UserDefaults`; se prueba con una suite de `UserDefaults` temporal. No se toca `settingsVersion`
  - El menú ofrece «Avisos de puntos» e «Incluir al rival», enlazados con `@AppStorage` a esas claves dentro de `MenuBarContent`, sin pasar nada desde `FantasyNotchApp.swift`; «Incluir al rival» se deshabilita mientras los avisos están apagados
  - Los dos textos están en `Localizable.xcstrings` en español y en inglés, ambos traducidos
  - Cambiar un interruptor se aplica sin reiniciar
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: `AlertSettings` con `UserDefaults` vacío da los dos valores en `true`

## FN-027 · Formato del texto y tarjeta animada en el notch (forma A: zonas junto al notch)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Presentación, §Accesibilidad · ADR 0006 · `docs/DESIGN.md`
- **Depends on:** FN-022, FN-025, FN-026
- **Uses contract:** FN-025
- **Related:** FN-028, FN-033
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringAlertFormat.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringAlertFormatTests.swift, App/Notch/ScoringAlertView.swift, App/Notch/CompactNotchView.swift, App/Notch/NotchModel.swift, App/Notch/NotchController.swift, App/Notch/NotchText.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ScoringAlertFormat` da `+6.4` y `−2.0` (signo menos real, un decimal, sin `-0.0`) y el apellido del jugador (sin sufijos `Jr.`, `Sr.`, `II`, `III`; las defensas por su código); se prueba con nombres reales de los fixtures
  - La tarjeta implementa la **forma A** del ADR 0006 (las dos zonas del compacto cambian de contenido y crecen hacia los lados; la zona derecha se limita a unos 120–160 pt y trunca el apellido, porque el espacio libre cambia con cada Mac) y muestra el avatar del equipo que anotó y `+6.4 <apellido>`; verde si favorece al usuario y rojo si favorece al rival, siempre con signo y avatar para que el color no sea la única señal
  - Aparece, se reemplaza y desaparece con una animación de resorte suave al estilo de macOS, sin tirones; con «Reducir movimiento» se cambia sin deslizar ni rebotar. La librería anima el ancho de las zonas con `.smooth` sin consultar ese ajuste, así que la tarjeta apaga sus propias animaciones y se vuelve a comprobar
  - Etiqueta de VoiceOver por tarjeta, contraste ≥ 4.5:1 sobre el negro del notch, textos en `Localizable.xcstrings` en es y en
  - Foco: en el spike FN-022, tras hacer clic en la tarjeta de A el panel pasó a ser ventana clave en 2 de 140 comprobaciones. Se vuelve a probar con una escritura real en otra app y, si se confirma, se evita que la tarjeta reciba el clic (el hover ya la descarta) o que el panel sea ventana clave
  - Previews con `MockSleeperAPI` tras `canImport(SleeperKitMocks)`. La prueba en un Mac con notch queda documentada en el PR, sin afirmar lo que no se vio
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: `ScoringAlertFormat` da `+6.4` para 6.4 y `−2.0` para −2.0

## FN-028 · ScoringAlertPresenter y cableado: con notch, sin notch y VoiceOver

- **Type:** integration
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` (todos los criterios de Presentación y Control) · plan §Design
- **Depends on:** FN-027, FN-032, FN-033
- **Uses contract:** FN-024, FN-025, FN-026, FN-027, FN-032, FN-033
- **Related:** FN-029
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringAlertPresenter.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringAlertPresenterTests.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringAlertsPipelineTests.swift, App/AppModel/AppModel.swift, App/MenuBar/MenuBarScoreTitle.swift, App/Notch/NotchController.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ScoringAlertPresenter` muestra una tarjeta cada 3 s con un reloj inyectable, descarta la cola al expandir el usuario y no muestra nada mientras la vista expandida está abierta; respeta los dos interruptores, leídos en cada evento y por tanto sin reiniciar
  - Prueba de extremo a extremo en SleeperKit: la secuencia real de fixtures → detector → cola → presentador con reloj falso produce las tarjetas esperadas, y **al arrancar, al cambiar de liga y tras un hueco de más de 10 minutos no sale ningún aviso**
  - `AppModel` alimenta el detector con el `leagueId` configurado, lo reinicia al cambiar de liga y pasa los eventos al presentador; el texto sale en el notch con notch y en el título de la barra de menús sin notch (3 s por tarjeta)
  - Con VoiceOver activo cada tarjeta se anuncia una vez con baja prioridad («Jalen Hurts, más 6.4 puntos»)
  - El controlador y el presentador usan la forma elegida en `AlertSettings.form` (A: zonas; B: píldora), leída en cada tarjeta y por tanto sin reiniciar
  - Foco, con las dos formas: se comprueba con una escritura real en otra app que un clic en la tarjeta no cambia la app activa ni interrumpe lo que se escribe; si ocurre, se corrige o se declara
  - Un `Logger` de la categoría `alerts` solo con contadores; ningún nombre en los logs
  - Prueba manual documentada en el PR con datos reales (la grabación reproducida o un partido en vivo), sin afirmar lo que no se vio
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con la secuencia real de fixtures, el primer snapshot no produce ninguna tarjeta

## FN-029 · Documentación: README, CHANGELOG y runbook de los avisos

- **Type:** docs
- **Priority:** P2
- **Estimate:** 1 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md`
- **Depends on:** FN-028, FN-030, FN-031
- **Uses contract:** None
- **Related:** None
- **Paths:** README.md, CHANGELOG.md, docs/runbook.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - README: qué hacen los avisos de puntos, que llegan con el retraso del marcador (60–120 s) y que no dicen qué jugada fue; cómo apagarlos y elegir la forma (zonas o píldora) desde el menú
  - CHANGELOG con la entrada de la versión que los incluya (`0.2.0`, sin fecha hasta publicarla) y el cambio del principio 5 de `PROJECT.md`
  - Runbook: tabla de síntomas con «no salen avisos» (interruptor apagado, primera consulta tras arrancar o despertar sin línea base, hueco de más de 10 minutos) y cómo ver los contadores con `log stream` de la categoría `alerts`
  - Sin captura del aviso no se inventa: se anota como pendiente del humano si no existe
- **Verify:** `test -s README.md && grep -q 'Avisos de puntos' README.md && grep -q 'Avisos de puntos' CHANGELOG.md && grep -q 'Avisos de puntos' docs/runbook.md`
- **Next step:** Añadir la sección «Avisos de puntos» al README

## FN-030 · Documentación: el valor real de `in_game` y el modo en vivo, observados el 2026-11-29

- **Type:** docs
- **Priority:** P2
- **Estimate:** 45 min
- **Rubric / Spec:** grabación y logs del domingo 2026-11-29 (296 consultas con HTTP 200, `~/Documents/FantasyNotch-recordings/2026-11-29/`, fuera del repositorio) · pendientes del runbook
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-029
- **Paths:** README.md, CHANGELOG.md, docs/runbook.md, Packages/SleeperKit/Sources/SleeperKit/API/Client/ScoresClient.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - El comentario de `ScoresClient.swift` deja de decir que `in_game` «se infiere» o «nunca se observó» y cita lo observado el 2026-11-29: `status: "in_game"` con `metadata.is_in_progress: true`, junto a `pre_game` y `complete`. **Solo cambia el comentario, ningún código**; las pruebas de `Scores` siguen pasando
  - Runbook, «Verificado en un Mac real»: se añade lo del 2026-11-29 con su método: los tres valores de `status` vistos; el primer `in_game` visto a las 12:04 y el paso del poller de «día de juego» (5 min) a «en vivo» (60–64 s) en su siguiente consulta, a las 12:06:13; las consultas de `scores` y `/matchups` al unísono sin errores; el marcador, el punto que pulsa y «Reducir movimiento» con partidos en juego según el reporte general del humano («todo se ve bien»), marcado como tal y sin detalle por prueba
  - Runbook, «Pendiente de verificar»: se quitan `in_game` y el modo en vivo y el pulso con «Reducir movimiento», y se deja lo que sigue sin probar (la frescura medida, el camino «Abrir de todos modos» de macOS 15 y el borrado real de ajustes y caché). La tabla de síntomas añade que al inicio de una ventana de partidos la app puede ir hasta unos 5 min por detrás, porque sigue en el modo de 5 min hasta su siguiente consulta
  - README («Limitaciones conocidas») y CHANGELOG («Notas») dejan de decir que `in_game` nunca se observó, y siguen avisando de lo que sí queda sin verificar: el reloj y el down & distance, y que el endpoint no es documentado
  - Cada cifra indica su origen (grabación, log o reporte del humano); no se inventa ninguna
- **Verify:** `! grep -q 'nunca se observó' Packages/SleeperKit/Sources/SleeperKit/API/Client/ScoresClient.swift && ! grep -q 'nunca se han observado' README.md && grep -q '2026-11-29' docs/runbook.md && swift test --package-path Packages/SleeperKit --filter Scores`
- **Next step:** Ejecutar el Verify, ver que falla, y reescribir el comentario de `ScoresClient.swift` con el valor real observado

## FN-031 · Documentación: la frescura medida del lado de la app (2026-11-29)

- **Type:** docs
- **Priority:** P2
- **Estimate:** 45 min
- **Rubric / Spec:** `PROJECT.md` §Non-functional (Frescura: «log con timestamp de respuesta vs cambio de `points`») · medición con la grabación y los logs del domingo 2026-11-29
- **Depends on:** FN-030
- **Uses contract:** None
- **Related:** FN-029
- **Paths:** README.md, docs/runbook.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Runbook: sección «Frescura medida» con el **método** (la app y el grabador consultan el mismo `/matchups` con fases distintas, así que para cada cambio la publicación cae entre la última consulta que vio el valor viejo y la primera que vio el nuevo) y los **resultados**: 76 cambios comparables con sondeo de 60 s; retraso de la app desde que el cambio es visible en la API, cota superior mediana 35 s, p90 61 s y máximo 64 s, y cota inferior mediana 0 s, p90 9 s y máximo 15 s; ninguno por encima de 65 s
  - La sección dice **qué mide y qué no**: mide el tiempo desde que el cambio es visible en la API de Sleeper hasta que la app lo ve; **no** mide el retraso entre la jugada real y los datos de Sleeper (haría falta un reloj externo) ni la animación del notch. Por eso los «hasta 2 minutos en el peor caso» siguen siendo teóricos en la parte de Sleeper
  - Se explica por qué la app registró menos cambios que el grabador (78 frente a 83): con sondeo de 5 min varios cambios se juntan en una detección
  - «Pendiente de verificar» cambia el punto de la frescura a lo que falta: medir el lado de Sleeper con una referencia externa. La fila «El marcador se atrasa» de la tabla de síntomas cita la medición
  - README («Limitaciones conocidas»): el marcador llega como mucho unos 64 s después de que Sleeper publique el cambio (medido el 2026-11-29) y el retraso entre la jugada y los datos de Sleeper no se ha medido
  - Cada cifra indica su origen y que el script de análisis **no está versionado** (vive fuera del repositorio, porque lee las preferencias de la app y la grabación sin anonimizar); no se inventa ninguna
- **Verify:** `grep -q 'Frescura medida' docs/runbook.md && ! grep -q 'aún sin medir con marcas de tiempo' docs/runbook.md && ! grep -q 'aún sin medir en un domingo de partidos' README.md && ! grep -q 'podría servir, pero no se ha hecho' docs/runbook.md`
- **Next step:** Ejecutar el Verify, ver que falla, y añadir la sección «Frescura medida» al runbook

## FN-032 · Ajuste «Forma del aviso»: clave y selector en el menú

- **Type:** feature
- **Priority:** P0
- **Estimate:** 2 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Control · ADR 0006
- **Depends on:** FN-026
- **Uses contract:** FN-026
- **Related:** FN-027, FN-028, FN-033
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/AlertSettings.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/AlertSettingsTests.swift, App/MenuBar/MenuBarContent.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - `AlertForm` con dos casos, `zones` (forma A) y `pill` (forma B), con valor de texto estable; `AlertSettings.formKey` es `scoringAlertForm` y `AlertSettings.form(in:)` devuelve `zones` cuando no hay nada guardado **o hay un valor desconocido**: nunca cae a `pill` ni a apagado. Se prueba con una suite de `UserDefaults` temporal; no se tocan `settingsVersion` ni las dos claves de FN-026
  - El valor por defecto vive en un solo lugar (`AlertForm.default`). Es A por propuesta del agente en el ADR 0006, **pendiente de que el humano la confirme**; si cambia, es un cambio de una línea
  - El menú ofrece el selector «Forma del aviso» con «Zonas» y «Píldora», enlazado con `@AppStorage` a esa clave dentro de `MenuBarContent`, deshabilitado mientras «Avisos de puntos» está apagado; sin tocar `FantasyNotchApp.swift`
  - Los textos están en `Localizable.xcstrings` en español y en inglés, ambos traducidos
  - Cambiar la forma se aplica en la siguiente tarjeta sin reiniciar (se lee en cada tarjeta, sin caché)
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: `AlertSettings.form` con `UserDefaults` vacío da `.zones`

## FN-033 · Tarjeta forma B: píldora bajo el notch

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/002-scoring-alerts/spec.md` §Presentación, §Accesibilidad · ADR 0006 · `docs/spikes/005-scoring-alert-form.md`
- **Depends on:** FN-027, FN-032
- **Uses contract:** FN-025, FN-032
- **Related:** FN-028
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Alerts/ScoringAlertExpansion.swift, Packages/SleeperKit/Tests/SleeperKitTests/Alerts/ScoringAlertExpansionTests.swift, App/Notch/ScoringAlertPillView.swift, App/Notch/NotchController.swift, App/Notch/NotchModel.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - Lógica pura `ScoringAlertExpansion` en SleeperKit que distingue «expandido por aviso» de «expandido por hover o clic», para no colapsar ni descartar mal; `NotchPresentationMachine` no cambia. Pruebas: un hover durante una tarjeta de B descarta la cola y deja la vista expandida real; al acabar la última tarjeta vuelve a compacto solo si lo abrió el aviso; si el usuario ya había expandido, el aviso no lo cierra ni lo reemplaza
  - La píldora es el estado `expanded` con contenido pequeño (el avatar del equipo que anotó y `+6.4 <apellido>`, con los mismos colores y señales que A); usa el mismo `ScoringAlertCard` y 3 s por tarjeta. Aparece con un retraso de unos 0,43 s (la animación de la librería), que se acepta y se documenta
  - Animación `.smooth`; con «Reducir movimiento» se cambia sin deslizar ni rebotar (la librería no consulta el ajuste, así que se apagan las animaciones propias); etiqueta de VoiceOver por tarjeta, contraste ≥ 4.5:1 y textos en es y en
  - En un Mac con notch se mide lo que el spike dejó sin medir: el alto de la píldora y la franja de menos de 70 pt bajo ella; lo que no se pueda medir se declara
  - Si con un solo estado `expanded` no se consigue sin romper la vista grande, se documenta y se reconsidera la píldora propia (alternativa del ADR 0006) en vez de forzarla
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con una tarjeta de B en pantalla, un hover la descarta y deja la vista expandida real

## FN-034 · Documentación: lista de comprobación manual en un Mac con notch (foco y medidas pendientes)

- **Type:** docs
- **Priority:** P1
- **Estimate:** 1 h
- **Rubric / Spec:** `docs/spikes/005-scoring-alert-form.md` §Lo que no se pudo medir · ADR 0006
- **Depends on:** FN-022
- **Uses contract:** None
- **Related:** FN-027, FN-033
- **Paths:** docs/manual-checks-notch.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - `docs/manual-checks-notch.md` reúne, en una sola lista que se puede seguir sin abrir el spike, lo que quedó sin medir: el foco tras un clic en la tarjeta de A **con una escritura real en otra app** (el spike solo tiene 2 de 140 comprobaciones de ventana clave y no midió si el teclado se desvía), el alto de la píldora de B, la franja de menos de 70 pt bajo ella, los clics sobre la propia tarjeta o píldora y el lado izquierdo con los menús de una app con muchos menús
  - Cada punto dice qué hacer, qué mirar, cómo registrar el resultado (número, «pasa» o «falla») y qué tarea lo consume (FN-027 o FN-033); ninguna casilla viene rellena ni se afirma un resultado que nadie ha visto
  - Cita el spike por sección y no repite sus datos
- **Verify:** `test -s docs/manual-checks-notch.md && grep -q 'FN-027' docs/manual-checks-notch.md && grep -q 'FN-033' docs/manual-checks-notch.md`
- **Next step:** Leer `docs/spikes/005-scoring-alert-form.md` §Lo que no se pudo medir y escribir un punto por cada cosa sin medir

## FN-035 · Spike: API de ESPN con la liga real del humano, Llavero entre builds y estado de los partidos

- **Type:** spike
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Open questions · `docs/specs/003-espn/plan.md` §Design · ADR 0007, ADR 0008
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-037, FN-039, FN-042
- **Paths:** docs/spikes/006-espn-api.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Con una liga real del humano en la que está en playoffs (NFL, puntos cara a cara, privada). **La sesión no pasa por el chat ni por ningún archivo:** el humano la guarda él mismo en el Llavero (`security add-generic-password` pidiendo el valor de forma interactiva), y los scripts del spike la leen de ahí sin imprimirla nunca (AGENTS §1.5). Se registra con evidencia: hosts y vistas que usa la web de ESPN para la liga, los equipos y sus dueños, el calendario y el marcador del periodo; cómo responde una liga privada sin sesión y con una sesión inválida (código y cuerpo); si la respuesta trae nombres, posiciones, puntos por titular, ranura de alineación y estado del partido de cada jugador; qué significa el periodo de puntuación en playoffs de dos semanas; cuánto cachea ESPN (dos consultas seguidas)
  - Si no hay partidos en vivo para la liga, se dice, se usan semanas ya jugadas y los casos en vivo quedan como sintéticos
  - Llavero: se guarda un ítem con un build de Release con sandbox y se lee con **otro** build hecho por separado con `scripts/package-release.sh`; se anota si macOS pide permiso, deniega o lo deja leer
  - Las respuestas crudas se guardan **fuera del repositorio** (`~/Documents/FantasyNotch-recordings/espn/`); al repositorio solo va el documento, sin cookies, IDs reales ni nombres reales. No se versiona código del prototipo
  - El documento termina con líneas `Decisión: hosts …`, `Decisión: estado de partidos ESPN|Sleeper` y `Decisión: Llavero entre builds sí|no`, y lo que no se pudo medir se declara
- **Verify:** `test -s docs/spikes/006-espn-api.md && grep -q '^Decisión: hosts' docs/spikes/006-espn-api.md && grep -q '^Decisión: estado de partidos' docs/spikes/006-espn-api.md && grep -q '^Decisión: Llavero' docs/spikes/006-espn-api.md`
- **Next step:** Escribir en `docs/spikes/006-espn-api.md` las preguntas medibles del spike, cada una con cómo se mide, y pedir al humano el ID de su liga y que guarde la sesión en el Llavero

## FN-036 · Refactor: `ScoreSource` y parada en `MatchupPoller`, sin cambiar Sleeper

- **Type:** refactor
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/plan.md` §Design (Restricción del refactor), §Contracts · ADR 0008 · ADR 0003
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-042, FN-044
- **Follow-up of:** FN-008
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Polling/ScoreSource.swift, Packages/SleeperKit/Sources/SleeperKit/Polling/SleeperScoreSource.swift, Packages/SleeperKit/Sources/SleeperKit/Polling/MatchupPoller.swift, Packages/SleeperKit/Tests/SleeperKitTests/Polling/ScoreSourcePollerTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Publica el contrato `ScoreSource` y `ScoreFetchOutcome` (`.snapshot`, `.noMatchup(week:)`, `.halted(.sessionRejected | .unrecognizedResponse)`): los errores transitorios se lanzan y los terminales se devuelven
  - `MatchupPoller` conserva su `init(api:leagueId:userId:resolver:gameWindow:players:clock:)`, que por dentro crea `SleeperScoreSource`, y gana un `init` que recibe cualquier `ScoreSource`
  - `MatchupPollerTests` y el resto de la suite pasan **sin cambiar ningún test existente**
  - Tests nuevos con una fuente falsa y el reloj falso: un error transitorio aplica el backoff de siempre; `.halted` publica el estado de parada y no hay ninguna consulta más hasta `resume()`; `.noMatchup` se comporta como hoy la semana sin matchup
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con una fuente falsa que devuelve `.halted(.sessionRejected)`, el poller publica la parada y no vuelve a llamar a la fuente aunque avance el reloj

## FN-041 · Ajustes por plataforma y downgrade a v0.2.0 comprobado

- **Type:** feature
- **Priority:** P0
- **Estimate:** 4 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Actualización desde v0.2.0 · `docs/specs/003-espn/plan.md` §Data and migrations · ADR 0008
- **Depends on:** None
- **Uses contract:** None
- **Related:** FN-043, FN-044
- **Follow-up of:** FN-010
- **Paths:** Packages/SleeperKit/Sources/SleeperKit/Onboarding/SettingsStore.swift, Packages/SleeperKit/Tests/SleeperKitTests/Onboarding/SettingsStoreTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Claves `platform` (ausente equivale a `sleeper`), `espnLeagueId`, `espnTeamId` y `espnSeason`; Sleeper se guarda con `settingsVersion = 1` y ESPN con `2`; `isConfigured` se evalúa por plataforma y acepta las versiones 1 y 2
  - Una configuración escrita por v0.2.0 (solo claves de Sleeper y versión 1) sigue configurada sin onboarding; pasar de Sleeper a ESPN y al revés no borra las claves de la otra plataforma
  - `OnboardingViewModelTests` y el resto de la suite pasan sin cambiar ningún test existente
  - **Comprobación real del downgrade:** con el `.zip` publicado de v0.2.0 y una configuración de versión 2 escrita con `defaults`, esa versión abre el onboarding sin fallar; se anota en el PR con la salida
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: una configuración con `platform = espn`, `espnLeagueId`, `espnTeamId` y `settingsVersion = 2` cuenta como configurada

## FN-037 · Contrato de ESPN: target `ESPNKit`, `ESPNAPI`, modelos y fixtures anonimizados

- **Type:** contract
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/plan.md` §Contracts, §Threat model · ADR 0008 · `docs/spikes/006-espn-api.md`
- **Depends on:** FN-035
- **Uses contract:** None
- **Related:** FN-038, FN-040, FN-042, FN-043
- **Follow-up of:** FN-001
- **Paths:** Packages/SleeperKit/Package.swift, project.yml, Packages/SleeperKit/Sources/ESPNKit/API/ESPNAPI.swift, Packages/SleeperKit/Sources/ESPNKit/API/Models/, Packages/SleeperKit/Sources/ESPNKitMocks/, Packages/SleeperKit/Tests/ESPNKitTests/ModelDecodingTests.swift, Packages/SleeperKit/Tests/ESPNKitTests/FixtureAnonymizationTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Targets `ESPNKit` (depende de `SleeperKit`), `ESPNKitMocks` y `ESPNKitTests` en el paquete actual; la app depende de `ESPNKit` en `project.yml`; `swift test --package-path Packages/SleeperKit` los incluye sin cambiar el `Verify`
  - Protocolo `ESPNAPI` y modelos `Codable` con lo que el spike vio, y `ESPNAPIError` con los casos de `plan.md` §Contracts; ningún host, vista ni campo que el spike no haya visto
  - Fixtures de ESPN en `ESPNKitMocks` a partir de las respuestas del spike, anonimizados: nombres de equipo y jugador ficticios, IDs de liga y dueños falsos, `SWID` de ejemplo, ninguna cookie; `MockESPNAPI` los sirve
  - `FixtureAnonymizationTests` falla si algún fixture contiene algo con forma de `espn_s2`, un `SWID` distinto del de ejemplo o un nombre de la lista de anonimización
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: el fixture de la liga de ejemplo se decodifica en los modelos de `ESPNKit` con sus equipos y su calendario

## FN-038 · `LiveESPNAPI`: lista de hosts, cookies solo a ESPN y redirects cortados

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Consultas a ESPN · `docs/specs/003-espn/plan.md` §Threat model · ADR 0007
- **Depends on:** FN-037
- **Uses contract:** FN-037
- **Related:** FN-042
- **Paths:** Packages/SleeperKit/Sources/ESPNKit/API/LiveESPNAPI.swift, Packages/SleeperKit/Sources/ESPNKit/API/ESPNHosts.swift, Packages/SleeperKit/Tests/ESPNKitTests/LiveESPNAPITests.swift, Packages/SleeperKit/Tests/ESPNKitTests/ESPNStubURLProtocol.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Lista fija de hosts en `ESPNHosts` (la del spike); solo `https`; ninguna petición a otro host
  - Sesión efímera con `httpCookieStorage = nil` y `httpShouldSetCookies = false`; la cabecera `Cookie` solo se añade si el host está en la lista
  - Un redirect cuyo destino no está en la lista se corta **antes** de seguirlo; test con stub: 302 hacia otro host y **ninguna** segunda petición, y ninguna petición registrada lleva `Cookie` fuera de la lista
  - Tiempos de espera y límite de 20 MB como `LiveSleeperAPI`; los códigos se traducen a `ESPNAPIError` según el spike (sesión necesaria, sesión rechazada, no encontrada, 429, 5xx, decodificación); los logs no llevan ID de liga, nombres ni cookies
  - Revisión de `security-reviewer` en el PR
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con un stub que responde 302 hacia un host fuera de la lista, la petición falla y el stub no recibe una segunda petición

## FN-039 · `ESPNCredentials` y sesión de ESPN en el Llavero

- **Type:** feature
- **Priority:** P0
- **Estimate:** 5 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Sesión de ESPN · `docs/specs/003-espn/plan.md` §Contracts, §Threat model · ADR 0007
- **Depends on:** FN-035, FN-037
- **Uses contract:** FN-037
- **Related:** FN-042, FN-043, FN-044
- **Paths:** Packages/SleeperKit/Sources/ESPNKit/Session/, Packages/SleeperKit/Tests/ESPNKitTests/Session/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ESPNCredentials(espnS2:swid:)` rechaza `SWID` sin forma `{GUID}` y `espn_s2` con espacios, CR, LF, `;`, `,`, vacío o demasiado largo; tabla de casos en los tests
  - Protocolo `ESPNSessionStoring` (`load`, `save`, `delete`, `deleteAll`) con `InMemoryESPNSessionStore` para los tests y `KeychainESPNSessionStore`: contraseña genérica, servicio propio de la app, cuenta igual al ID de liga, accesible con el Mac desbloqueado y solo en este dispositivo, sin iCloud
  - Un ítem ilegible (acceso denegado, borrado) se lee como `nil`, nunca como error que reintente en bucle; el comportamiento entre builds sigue la `Decisión: Llavero` del spike y, si es «no», ADR 0007 lo dice en Consequences
  - Los tests no tocan el Llavero real; una comprobación manual con el build de Release queda anotada en el PR
  - Revisión de `security-reviewer` en el PR
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: `ESPNCredentials` con un `espn_s2` que contiene `\r\n` no se crea

## FN-040 · `ESPNMatchupMapper`: de la respuesta de ESPN a `MatchupSnapshot`

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Marcador · `docs/spikes/006-espn-api.md`
- **Depends on:** FN-037
- **Uses contract:** FN-037
- **Related:** FN-042
- **Paths:** Packages/SleeperKit/Sources/ESPNKit/Domain/ESPNMatchupMapper.swift, Packages/SleeperKit/Tests/ESPNKitTests/ESPNMatchupMapperTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Con los fixtures de FN-037: mi equipo (por `espnTeamId`) y el rival del periodo actual, sus totales, y cada titular (sin banca ni lesionados) con nombre, posición, puntos y estado pendiente, jugando o terminado
  - Sin matchup en el periodo (bye, eliminado de playoffs) da «sin matchup», como con Sleeper; los playoffs de dos semanas siguen lo que encontró el spike
  - El logo solo se usa si su host está en la lista de ESPN; si no, `avatarURL = nil` y sale el avatar genérico
  - Una liga que no es de puntos cara a cara se detecta y da un error claro, sin snapshot
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con el fixture del periodo de ejemplo, el snapshot tiene mi total y el del rival que muestra el fixture

## FN-042 · `ESPNScoreSource` y ventana de juego para ESPN

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Consultas a ESPN, §Sesión de ESPN · `docs/specs/003-espn/plan.md` §Design, §Threat model (Denial of service)
- **Depends on:** FN-036, FN-038, FN-039, FN-040
- **Uses contract:** FN-036, FN-037, FN-039
- **Related:** FN-044
- **Paths:** Packages/SleeperKit/Sources/ESPNKit/ESPNScoreSource.swift, Packages/SleeperKit/Sources/ESPNKit/ESPNGameWindow.swift, Packages/SleeperKit/Tests/ESPNKitTests/ESPNScoreSourceTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ESPNScoreSource` implementa `ScoreSource` con `ESPNAPI`, `ESPNSessionStoring` y `ESPNMatchupMapper`; la sesión rechazada o ilegible devuelve `.halted(.sessionRejected)` y una respuesta que no se decodifica `.halted(.unrecognizedResponse)`
  - La ventana de juego sigue la `Decisión: estado de partidos` del spike: datos de ESPN o los `teamStates` públicos de Sleeper, sin enviar a Sleeper nada del usuario
  - Con reloj falso y `MockESPNAPI` que cuenta llamadas: ≤ 1 consulta por minuto en vivo, intervalos largos fuera de juego, backoff ante 429/5xx y **ninguna** llamada después de una parada
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: con `MockESPNAPI` respondiendo sesión rechazada, `fetch` devuelve `.halted(.sessionRejected)` y no reintenta

## FN-043 · Lógica del onboarding de ESPN: liga, sesión y equipo

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Elegir plataforma y conectar la liga · ADR 0007
- **Depends on:** FN-037, FN-039, FN-041
- **Uses contract:** FN-037, FN-039
- **Related:** FN-045
- **Paths:** Packages/SleeperKit/Sources/ESPNKit/Onboarding/, Packages/SleeperKit/Tests/ESPNKitTests/Onboarding/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ESPNLeagueInput` saca el ID de liga de una URL de ESPN o de un número; sin ID da error inline y no hay ninguna petición
  - `ESPNOnboardingViewModel`: liga pública → lista de equipos sin pedir sesión; liga privada → pide la sesión, valida con `ESPNCredentials` y reintenta; liga no encontrada, de otro deporte o temporada, o que no es de puntos cara a cara → error específico sin guardar nada; sin red → el mismo error que Sleeper
  - Lista los equipos y preselecciona el del dueño que coincide con el `SWID`; al elegir guarda los ajustes de ESPN (FN-041) y la sesión en `ESPNSessionStoring`
  - Un test verifica que tras el onboarding `UserDefaults` no contiene `espn_s2` ni `SWID`
  - Revisión de `security-reviewer` en el PR
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: `ESPNLeagueInput` saca el ID de una URL de liga de ESPN de ejemplo y rechaza un texto sin ID

## FN-044 · App: marcador por plataforma, estados de parada y menú de la sesión

- **Type:** feature
- **Priority:** P0
- **Estimate:** 1 d
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Marcador, §Sesión de ESPN, §Consultas a ESPN · ADR 0007, ADR 0008
- **Depends on:** FN-042, FN-043
- **Uses contract:** FN-036, FN-039
- **Related:** FN-045, FN-046
- **Follow-up of:** FN-011
- **Paths:** App/AppModel/AppModel.swift, App/MenuBar/MenuBarContent.swift, Packages/SleeperKit/Sources/SleeperKit/Integration/AppPhase.swift, Packages/SleeperKit/Tests/SleeperKitTests/Integration/AppPhaseHaltTests.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - `AppModel` arranca el poller de Sleeper o el de ESPN según `platform`; la presentación y los avisos de puntos no cambian
  - `AppPhase` gana los estados «sesión de ESPN caducada» y «ESPN cambió su respuesta»: el notch y el menú los muestran y el último marcador queda como desactualizado; tests de la lógica en `AppPhaseHaltTests`
  - Menú: «Renovar sesión de ESPN…» (reemplaza la sesión y reanuda sin cambiar de liga) y «Olvidar sesión de ESPN» (la borra del Llavero), solo con una liga de ESPN activa
  - Al arrancar, si `platform` no es `espn`, se borran los ítems de ESPN del Llavero; al cambiar a Sleeper, también
  - Textos nuevos en es y en; `App/FantasyNotch.entitlements` no cambia
  - Revisión de `security-reviewer` en el PR
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle: un poller parado por `.sessionRejected` deja `AppPhase` en «sesión de ESPN caducada»

## FN-045 · App: pantallas del onboarding de ESPN

- **Type:** feature
- **Priority:** P0
- **Estimate:** 6 h
- **Rubric / Spec:** `docs/specs/003-espn/spec.md` §Elegir plataforma y conectar la liga, §Non-functional (Accesibilidad) · ADR 0007
- **Depends on:** FN-044
- **Uses contract:** FN-043
- **Related:** FN-046
- **Follow-up of:** FN-010
- **Paths:** App/Onboarding/OnboardingView.swift, App/Onboarding/ESPNOnboardingView.swift, App/Localizable.xcstrings
- **Freeze-Allowed:** no
- **Acceptance:**
  - Primera pantalla: elegir Sleeper o ESPN; el flujo de Sleeper no cambia
  - ESPN: campo para la URL o el ID de la liga, pantalla para pegar `espn_s2` y `SWID` con instrucciones cortas para Safari y Chrome y un enlace a la guía de `docs/`, y lista de equipos con el preseleccionado
  - Los campos de la sesión son seguros (no se muestran en claro por defecto) y no se copian a ningún sitio; los errores salen inline, como en Sleeper
  - Funciona con VoiceOver y con teclado; textos en es y en; se prueba en el Mac con la liga del humano y se anota en el PR
- **Verify:** `bash scripts/verify.sh`
- **Next step:** Escribir un test que falle en `ESPNOnboardingViewModel` para el estado que muestra la pantalla de la sesión, y construir la vista contra él

## FN-046 · Documentación de ESPN: guía de la sesión, README, CHANGELOG 0.3.0 y runbook

- **Type:** docs
- **Priority:** P1
- **Estimate:** 3 h
- **Rubric / Spec:** `docs/specs/003-espn/plan.md` §Observability, §Rollout and rollback · ADR 0007
- **Depends on:** FN-045
- **Uses contract:** None
- **Related:** FN-044
- **Follow-up of:** FN-029
- **Paths:** docs/espn-session.md, docs/images/espn/, README.md, CHANGELOG.md, docs/runbook.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - `docs/espn-session.md`: cómo copiar `espn_s2` y `SWID` en Safari y en Chrome, paso a paso, con capturas que toma el humano (ninguna con cookies reales visibles), qué hacer cuando caduca y cómo olvidarla
  - README en inglés: ESPN en requisitos, uso y privacidad (la sesión solo en el Llavero y solo hacia ESPN, la API sin documentar puede cambiar)
  - `CHANGELOG.md` con `## [0.3.0] - sin publicar`; runbook con los síntomas de ESPN y cómo borrar los ítems del Llavero a mano
  - Nada de lo escrito afirma una cifra de frescura de ESPN que el spike no haya medido
- **Verify:** `test -s docs/espn-session.md && grep -q 'ESPN' README.md && grep -q '## \[0.3.0\]' CHANGELOG.md && grep -q 'ESPN' docs/runbook.md`
- **Next step:** Escribir el esqueleto de `docs/espn-session.md` con los pasos de Safari y Chrome y huecos marcados para las capturas del humano
