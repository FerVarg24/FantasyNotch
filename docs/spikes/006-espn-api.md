# Spike 006 · API de ESPN Fantasy Football, sesión, Llavero y estado de los partidos (FN-035)

Fecha: 2026-12-23/24 (UTC). Liga: una liga **real** del autor, privada, de puntos cara a cara (`H2H_POINTS`), 14 equipos, temporada 2026, en el periodo 16 de 17 (playoffs, cuadro de ganadores). Las respuestas crudas están **fuera del repositorio** (`~/Documents/FantasyNotch-recordings/espn/`, permisos 700). Aquí no hay cookies, ni el ID de la liga, ni nombres. La sesión la guardó el autor en el Llavero y los scripts la leyeron de ahí sin imprimirla (AGENTS §1.5). No se versiona código del prototipo.

Origen de cada dato: **log** (lo dijo un comando), **humano** (lo vio el autor) o **cálculo**.

## Preguntas y cómo se midieron
1. ¿Qué host y qué ruta responden a la liga? → `curl` sin sesión, con sesión inválida y con sesión, sobre el host conocido y el antiguo.
2. ¿Cómo responde una liga privada sin sesión y con una sesión mala? → código y cuerpo de cada caso.
3. ¿Qué trae la respuesta: equipos, dueños, calendario, titulares, puntos, nombres, posiciones, estado del partido? → claves y conteos con `jq`/Python, sin imprimir valores personales.
4. ¿Cuánto pesa y se puede reducir? → tamaño con y sin filtro; petición condicional.
5. ¿Cuánto cachea ESPN? → cabeceras y dos peticiones seguidas.
6. ¿De dónde sale el estado de cada partido de la NFL? → vista de calendario de equipos.
7. ¿Una versión nueva de la app puede leer el ítem del Llavero que guardó la anterior? → dos binarios con `CDHash` distinto, firmados ad-hoc y con sandbox como la app.

## Resultados

### 1–2. Host, ruta y errores (log)
- **API:** `https://lm-api-reads.fantasy.espn.com/apis/v3/games/ffl/seasons/<temporada>/segments/0/leagues/<liga>?view=…`. Pasa por CloudFront.
- **Sin sesión → 401**, 258 B: `{"details":[{"type":"AUTH_LEAGUE_NOT_VISIBLE", …}]}`. **Con una sesión inválida, la misma respuesta.** Con un `espn_s2` truncado y el `SWID` correcto, también. ESPN **no distingue** «hace falta sesión» de «sesión rechazada»: la app lo deduce de si envió cookies.
- **Liga de otra temporada** (2025) o historial → **404** `GENERAL_NOT_FOUND`, 150 B. Una liga existente de la temporada en curso da 401 y una inexistente 404.
- **Host antiguo** `https://fantasy.espn.com/apis/v3/…` → **302 a `https://www.espn.com/fantasy/`**. Es justo el caso que ADR 0007 corta antes de seguir el redirect, para que la cabecera `Cookie` no salga de ESPN.
- Con la sesión completa → **200**. `espn_s2` mide 320 caracteres y viene codificado con `%`; se envía tal cual, sin decodificar. `SWID` tiene forma `{GUID}`, 38 caracteres.
- `https://fan.api.espn.com/apis/v2/fans/<SWID>` responde **200 e idéntico con y sin cookies** (13 362 B, con `anon` y las ligas de la cuenta). **No sirve para validar una sesión**. Además expone las ligas de una cuenta a quien conozca su `SWID`, algo a mencionar en la guía de privacidad. La app no lo usa.

### 3. Contenido (log)
- `view=mSettings`: `settings.scoringSettings.scoringType = "H2H_POINTS"`; `status.currentMatchupPeriod`, `latestScoringPeriod`, `finalScoringPeriod` e `isActive`; `scheduleSettings.matchupPeriods` relaciona cada periodo de matchup con sus periodos de puntuación. En esta liga los playoffs duran **1 periodo** (`playoffMatchupPeriodLength: 1`). **No se pudo observar un playoff de dos semanas.**
- `view=mTeam`: 14 equipos con `id`, `name`, `abbrev`, `logo`, `owners` (una lista de `{GUID}`) y `primaryOwner`; `members` con nombre y apellido de cada persona, que **la app no necesita**. **Mi equipo se encuentra buscando el `SWID` en `owners`**, como preveía la spec.
- Logos: hosts **`mystique-api.fantasy.espn.com`** y **`g.espncdn.com`**, siete equipos con cada uno. Ninguno fuera de ESPN en esta liga.
- `view=mMatchupScore&view=mBoxscore&scoringPeriodId=<p>`: `schedule[]` con `matchupPeriodId`, `playoffTierType`, `winner`, y `home`/`away` con `teamId`, `totalPoints`, `totalPointsLive`, `totalProjectedPointsLive` y `rosterForCurrentScoringPeriod.entries[]`.
  - Cada entrada trae `lineupSlotId`, `playerPoolEntry.appliedStatTotal` y `player.{fullName, defaultPositionId, proTeamId, injuryStatus}`. **Los nombres y las posiciones vienen en la respuesta: no hace falta una caché de jugadores.**
  - Ranuras observadas: `0, 2, 4, 6, 16, 17, 23` como titulares y `20` como banca; `21` existe en los ajustes. La correspondencia con QB/RB/WR/TE/DST/K/FLEX/banca/lesionados se deduce de `defaultPositionId` (cálculo) y FN-040 la fija con los fixtures.
  - Antes de los partidos del periodo 16, cada jugador solo tiene un `stats` con `statSourceId: 1` (por lo visto, la proyección). Cómo aparecen los puntos reales en vivo **no se ha visto**.
- **No hay estado del partido por jugador** en la respuesta de la liga.

### 4–5. Peso y caché (log)
| Petición | Tamaño |
|---|---|
| `mBoxscore` del periodo, sin filtro (los 113 matchups de la temporada) | 1 111 597 B |
| con `x-fantasy-filter: {"schedule":{"filterMatchupPeriodIds":{"value":[16]}}}` | 407 926 B |
| con el filtro anterior más `"filterTeamIds":{"value":[<mi equipo>]}` | **66 917 B** (un matchup) |
| la misma, con `If-None-Match: <etag>` | **304, 0 B** |

- Las respuestas de la liga llevan `etag` débil, `cache-control: must-revalidate` y `expires: -1`, y **CloudFront no las cachea** (`Miss` siempre). Dos peticiones seguidas dieron cuerpos idénticos.
- Con el filtro y la petición condicional, consultar cada 60 s cuesta un 304 vacío mientras nada cambia (cálculo). Sin filtro serían unos 66 MB por hora (cálculo). La app **tiene que** usar el filtro y `If-None-Match`, y como la sesión es efímera y sin `URLCache`, guarda ella misma el `etag`.
- **En vivo** (log, grabación del 2026-12-25 de 01:44 a 08:44 UTC, consulta cada 60 s con filtro e `If-None-Match`): 386 consultas, **30 respuestas 200 (unos 67 KB) y 356 respuestas 304 de 0 B**, sin ningún error ni 429. Hubo un hueco de 33 min (08:10–08:44) en el Mac que grababa.
  - Solo hubo **un partido** del periodo 16, de las 01:15 UTC, y **ninguno de los 18 titulares** del matchup jugaba en él: los dos `totalPointsLive` siguieron en 0. Pero **tres jugadores de banca** sí jugaban, y su `appliedStatTotal` cambió en vivo (hasta 7.4, 13.7 y 9.9). ⇒ **Los puntos por jugador se actualizan durante el partido y `totalPointsLive` solo suma titulares.**
  - Entre dos respuestas con cambios pasaron **1 min como mínimo, 3 de mediana**. Cambian `appliedStatTotal`, `stats[].appliedTotal` y las estadísticas crudas.
  - A las **08:01 UTC, con el partido ya oficial, hubo otro cambio de puntos**: es una corrección tardía, que la app trataría como un aviso más (la spec ya contempla las negativas).

### 6. Estado de los partidos (log)
- `https://lm-api-reads.fantasy.espn.com/apis/v3/games/ffl/seasons/<temporada>?view=proTeamSchedules_wl` (sin liga, 108 802 B, `cache-control: max-age=300`, cacheado en CloudFront) trae 33 entradas en `proTeams` (los 32 equipos más uno de «sin equipo»), cada una con `id`, `abbrev` y `byeWeek`, y `proGamesByScoringPeriod` con partidos que tienen `date` (milisegundos Unix), `homeProTeamId`, `awayProTeamId` y `statsOfficial`.
- El periodo 15, ya jugado: **32 de 32 entradas con `statsOfficial: true`**. El periodo 16, sin empezar: 0 de 32. **No hay ningún campo de «en juego», reloj ni cuarto.**
- En vivo (log): el partido de las 01:15 UTC pasó a `statsOfficial` en la descarga de las **04:45**, **3,5 h después del inicio**. El último cambio de puntos que se vio de sus jugadores fue a las 04:17, así que el paso a oficial llegó **unos 28 min después** (cálculo; el final real no se registró). El calendario se descargó cada 10 min, así que la precisión es de ±10 min.
- Con `date` y `statsOfficial` se puede deducir, por cálculo, el estado de cada jugador a través de su `proTeamId`: **pendiente** antes de la hora de inicio, **terminado** con `statsOfficial`, **jugando** en medio. La ventana de juego del poller sale de las mismas fechas. **Cuánto tarda `statsOfficial` en pasar a `true` tras el final real no se ha medido.** Si tarda mucho, un jugador seguiría «jugando» después de terminar su partido.

### 7. Llavero entre builds (log)
Dos binarios desechables con el mismo código salvo una constante (`CDHash` `3f6f06c8…` y `f5a69c80…`), firmados ad-hoc con `com.apple.security.app-sandbox` y `network.client`, igual que la app (ADR 0004):
- **Llavero clásico:** la versión 1 guarda (`OSStatus 0`) y lee (`OSStatus 0`). **La versión 2 se queda bloqueada al leer el ítem de la versión 1**, aunque se pidió sin interfaz (`kSecUseAuthenticationUIFail`). La prueba se cortó a los 60 s. El autor vio el diálogo (humano): *«spikekc quiere usar tu información confidencial almacenada en "com.fervarg.FantasyNotch.spike-kc" en tu llavero. Para permitirlo, ingresa la contraseña del llavero "Inicio de sesión"»*, con los botones **Permitir siempre**, **Denegar** y **Permitir**. No pulsó nada mientras duró la prueba. **Tras cada actualización, la app pediría la contraseña del Mac para leer la sesión**, y «Permitir siempre» solo duraría hasta la siguiente actualización (cálculo: la lista de apps de confianza del ítem guarda la firma de la versión que lo creó).
- **Con un certificado propio estable** (autofirmado, de prueba, en un llavero temporal que después se borró), las dos versiones quedaron con `CDHash` distintos y **el mismo requisito de identidad** (`identifier "…spikekc" and certificate leaf = H"…"`). Aun así, **la versión 2 volvió a bloquearse con el diálogo** al leer el ítem de la versión 1 (log: código 142 por el límite de 15 s; humano: volvió a salir el diálogo). Como el Mac no confía en el certificado (`CSSMERR_TP_NOT_TRUSTED`), un certificado propio no sirve para los usuarios, que tampoco confiarían en él.
- **Llavero de protección de datos** (`kSecUseDataProtectionKeychain`): guardar da **`-34018` (`errSecMissingEntitlement`)**. Sin firma de desarrollador no está disponible.
- **Herramientas:** el prompt de `security add-generic-password … -w` **trunca lo que se pega a 128 caracteres**: se enviaron 200 por un pty y se guardaron 128. Un `espn_s2` real mide 320. La guía y el runbook nunca deben recomendar ese prompt.
- **Pegar a mano es frágil** (log): en un día de prueba la sesión acabó guardada tres veces mal. Una vez cortada a 128 caracteres; otra con el texto del propio comando en el portapapeles (108 caracteres, 13 palabras); y otra **vacía** (0 caracteres), por repetir el comando con el portapapeles ya vacío. ESPN responde a las tres con el mismo 401, que parece una sesión caducada. `ESPNCredentials` (FN-039) debe rechazar antes de enviar nada el vacío, los espacios y las longitudes muy por debajo de la de una sesión real, con un mensaje que diga qué falló.

## Qué cambia en el plan
- **FN-037:** el contrato usa la ruta, las vistas y el filtro de arriba. `ESPNAPIError` traduce 401 `AUTH_LEAGUE_NOT_VISIBLE` en «hace falta sesión» si no se enviaron cookies y en «sesión rechazada» si se enviaron, y 404 `GENERAL_NOT_FOUND` en «liga no encontrada».
- **FN-038:**
  - lista de hosts: `lm-api-reads.fantasy.espn.com` para la API, y `mystique-api.fantasy.espn.com` y `g.espncdn.com` solo para logos, sin cookies;
  - siempre con `x-fantasy-filter` por periodo y equipo, y con `If-None-Match` y el `etag` guardado por la app;
  - el test del redirect usa el caso real `fantasy.espn.com` → `www.espn.com`.
- **FN-039 y ADR 0007:**
  - solo hay Llavero clásico;
  - una versión nueva de la app provoca un diálogo de macOS al leer la sesión, y **la lectura bloquea**, así que nunca va en el hilo principal y lleva tiempo límite;
  - la cota de `espn_s2` debe admitir al menos 320 caracteres con margen amplio.

  **Decisión del humano (fer, 2026-12-24):**
  - **Se acepta el diálogo tras cada actualización.** Antes de leer la sesión la primera vez después de actualizar, la app avisa de que macOS pedirá la contraseña del Mac y de que conviene pulsar «Permitir siempre». La guía lo muestra con una captura.
  - **El respaldo es volver a pegar la sesión.** Si el usuario pulsa «Denegar» o la lectura falla, la app lo trata como sesión caducada y ofrece «Renovar sesión de ESPN…».

  FN-039 lo implementa y actualiza ADR 0007, y FN-044 añade el aviso.
- **FN-040:** titulares = ranuras distintas de 20 y 21; los puntos salen de `appliedStatTotal` y de `totalPoints`/`totalPointsLive`, que se confirman en vivo.
- **FN-042:** la ventana de juego y el estado de cada jugador salen de `proTeamSchedules_wl`, cacheado como mucho una vez cada pocas horas porque es igual para todos. A Sleeper no se le consulta nada.

## Lo que no se pudo medir
- **La frescura respecto a la jugada real:** la grabación da cada cuánto cambian los puntos, no cuánto tardan desde la jugada. El objetivo de frescura de ESPN sigue sin cifra, como permite `PROJECT.md`.
- **Puntos en vivo de titulares:** se vieron con jugadores de banca. Que un titular mueva `totalPointsLive` en vivo se deduce, pero no se observó.
- **El retraso exacto de `statsOfficial`:** unos 28 min tras el último cambio de puntos visto, con un solo partido y ±10 min de precisión. En la app, un jugador puede seguir «jugando» hasta media hora después del final. Se acepta; si molesta, se revisa con más partidos.
- **Playoffs de dos semanas:** esta liga usa periodos de una semana.
- **El diálogo del Llavero con la app real:** se vio con binarios de prueba con la misma firma y sandbox, no con un build de Release de la app hecho con `scripts/package-release.sh`. Tampoco se probó qué pasa al pulsar «Permitir siempre» y luego actualizar otra vez.
- **Cuánto dura una sesión** de ESPN antes de caducar.
- **Una liga pública:** no se probó; la del autor es privada.

Decisión: hosts lm-api-reads.fantasy.espn.com (API) · mystique-api.fantasy.espn.com y g.espncdn.com (solo logos) · nunca fantasy.espn.com/apis ni fan.api.espn.com
Decisión: estado de partidos ESPN (proTeamSchedules_wl: fecha y statsOfficial por equipo; en vivo, statsOfficial llegó unos 28 min después del último cambio de puntos, y se acepta)
Decisión: tras actualizar, aceptar el diálogo del Llavero y, si se deniega, volver a pegar la sesión (fer, 2026-12-24)
Decisión: Llavero entre builds no (la versión nueva provoca un diálogo de macOS que pide la contraseña del Mac y la lectura bloquea; ni un certificado propio estable lo evita, y el de protección de datos no está disponible sin firma de Apple)
