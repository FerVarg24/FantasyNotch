# Spec 003 · ESPN Fantasy Football como segunda plataforma
- Status: approved (fer, 2026-12-23) · Owner: fer · PROJECT principles: 1, 3, 4, 5 (el 1 y el 4 se reescribieron para ESPN en el PR #67)

## Problem
FantasyNotch solo funciona con Sleeper. Quien juega en **ESPN Fantasy Football** no puede usarlo, y ESPN es una de las plataformas más usadas. ESPN no tiene una API pública: su web usa una API JSON **sin documentar**. Una liga pública responde sin autenticación, pero una privada, que son casi todas, solo responde con las cookies de sesión del usuario (`espn_s2` y `SWID`). El autor no tiene ninguna liga pública y quiere que la función sirva a cualquiera, así que hay que soportar ligas privadas.

## Decisiones ya tomadas por el humano
- **Para todo público**, no solo para el autor (2026-12-19).
- **Ligas privadas incluidas**: la app guarda la sesión de ESPN del usuario como único secreto, solo en el Llavero (principio 1, PR #67, 2026-12-23).
- **Una liga activa a la vez**, de Sleeper o de ESPN (`PROJECT.md`, Fuera de alcance).
- **Versión:** v0.3.0, después del release v0.2.0 de Sleeper.
- **Se acepta el riesgo** de que la API sin documentar cambie o se bloquee, y la zona gris respecto a los Términos de ESPN (PR #67).

## Stories
- Como jugador de ESPN, quiero ver el marcador de mi matchup en el notch, igual que con Sleeper, para no abrir la app de ESPN.
- Como jugador de una liga privada de ESPN, quiero conectar mi liga una vez y olvidarme, sin tener que repetir pasos técnicos cada semana.
- Como jugador de ESPN, quiero los mismos avisos de puntos que tienen los de Sleeper.
- Como persona preocupada por su privacidad, quiero saber que mi sesión de ESPN se queda en mi Mac, y poder borrarla cuando quiera.
- Como usuario actual de Sleeper, quiero actualizar a v0.3.0 sin volver a configurar mi liga.

## Acceptance criteria (EARS)
**Elegir plataforma y conectar la liga**
- When onboarding starts or the user picks «Cambiar de liga…», the system shall ask the user to choose Sleeper or ESPN; the Sleeper flow shall stay as it is today.
- When the user chooses ESPN, the system shall ask for the league, accepting either the full league URL from the ESPN website or the numeric league ID alone.
- If the text contains no league ID, the system shall show an inline error and send no request.
- When the league answers without a session (public league), the system shall not ask for a session.
- If ESPN answers that the league needs a session (private league), the system shall ask for the ESPN session with step-by-step instructions on how to get it, and shall retry with it.
- If the league does not exist, is not a football league of the current NFL season, or is not a head-to-head points league, the system shall show a specific inline error and keep no configuration.
- When the league is reachable, the system shall list its teams and ask «¿Cuál es tu equipo?», preselecting the team whose owner matches the session's `SWID` when there is one.
- If there is no network, the system shall show the same inline error as the Sleeper flow.

**Marcador**
- While an ESPN league is active, the system shall show the same compact and expanded views as with Sleeper: my team and the opponent of the current scoring period, each total, and every starter with their points and status (pending, playing or done).
- If my team has no matchup in the current scoring period (bye week, playoffs I'm out of), the system shall show «Sin matchup», as with Sleeper.
- The system shall show an ESPN team logo only when its URL is on an allowed ESPN host; otherwise it shall show the generic avatar, so no other host learns that the user opened the app.
- While an ESPN league is active, the system shall produce scoring alerts with the same rules as with Sleeper (ADR 0005): same threshold, same baseline after launch, league change, week change and gaps over 10 minutes, and the same menu toggles.

**Consultas a ESPN**
- While games are live, the system shall query ESPN for the score at most once every 60 s per league; outside live games it shall use the same long intervals and the same pause on sleep as with Sleeper (ADR 0003).
- If ESPN answers 429 or 5xx, the system shall apply the same exponential backoff as with Sleeper, capped at 5 min.
- If an ESPN response cannot be decoded (the undocumented API changed), the system shall keep the last score marked out of date, say in the menu that ESPN changed its response, and stop retrying at the live interval.
- The system shall send ESPN requests, and the session cookies, only to a fixed list of ESPN hosts, and shall refuse any response or redirect from another host.

**Sesión de ESPN**
- The system shall store the ESPN session only in the macOS Keychain, never in preferences, caches, logs or crash reports.
- If ESPN rejects the stored session (expired or revoked), the system shall stop querying, show in the notch and in the menu that the ESPN session expired, and offer «Renovar sesión de ESPN…» in the menu.
- When the user renews the session, the system shall replace the Keychain item and resume querying without changing the league.
- When the user switches to a Sleeper league, removes the ESPN league, or picks «Olvidar sesión de ESPN», the system shall delete the session from the Keychain.
- If the Keychain item cannot be read (denied access, deleted by the user), the system shall treat it as an expired session.

**Actualización desde v0.2.0**
- When v0.3.0 launches with a Sleeper league configured by an earlier version, the system shall keep that league and show no onboarding.
- If a newer version stored an ESPN configuration and an older version opens it, the older version shall ignore it safely, through `settingsVersion`.

## Non-functional
- **Red:** ≤ 1 consulta de marcador por minuto por liga de ESPN en vivo (principio 4 y NFR «Red» de `PROJECT.md`). Ninguna llamada a ESPN en el arranque más allá de la del primer marcador.
- **Frescura:** el objetivo es el de Sleeper (≤ 60 s típico, ≤ 120 s peor caso tras el cambio en la plataforma), pero **no se promete** para ESPN hasta que el spike mida su caché y su latencia.
- **Privacidad:** la sesión solo vive en el Llavero y solo va a hosts de ESPN. Los logs no incluyen el ID de liga, nombres de equipo, nombres de jugador ni las cookies, ni siquiera en Debug. Solo cuentan peticiones y estados.
- **CPU, memoria, energía y arranque:** los mismos objetivos de `PROJECT.md`, también con ESPN.
- **Accesibilidad:** las pantallas nuevas del onboarding funcionan con VoiceOver y teclado; textos en es y en.
- **Calidad:** el cliente de ESPN y la conversión a `MatchupSnapshot` tienen tests con fixtures **reales y anonimizados** de una liga de ESPN (sin cookies, sin nombres reales), sin red en los tests. Cobertura ≥ 80 % en el código de ESPN sin UI.

## Out of scope
- Otras plataformas (Yahoo, NFL.com, etc.) y otros deportes de ESPN.
- Ligas de ESPN que no sean de puntos cara a cara (rotisserie, categorías): la app las rechaza con un mensaje claro.
- Varias ligas a la vez, o una de Sleeper y otra de ESPN al mismo tiempo.
- Proyecciones, jugadores de banca, waivers, transacciones o chat de la liga.
- Firmar o notarizar la app (sigue fuera de alcance, ADR 0004), aunque mejoraría el Llavero (ver preguntas).
- Cualquier servidor propio que guarde o renueve la sesión de ESPN.

## Open questions
- [x] **Cómo obtiene la app la sesión de ESPN:** respondida (2026-12-23): **(a), se pega**; va en un ADR. (a) el usuario **pega** `espn_s2` y `SWID`, copiados del navegador con instrucciones paso a paso; o (b) el usuario **inicia sesión en ESPN dentro de la app** (`WKWebView`) y la app lee las cookies. Propongo (a): es simple, no toca el login de Disney/ESPN, que puede bloquear vistas web embebidas, y no maneja contraseñas. El coste es una experiencia peor la primera vez y cuando caduca la sesión. Va en un ADR. · answered by fer
- [x] **Liga y sesión para el spike:** respondida (2026-12-23): ya no se puede crear una liga nueva a estas alturas de la temporada, así que se usa **una liga real del humano, en la que está en playoffs**. Trae datos de otras personas (equipos y dueños): las respuestas crudas no salen del Mac y los fixtures se anonimizan. La sesión no pasa por el chat: el humano la guarda en el Llavero y los scripts del spike la leen sin imprimirla. Hace falta una liga de ESPN (puede ser privada) y su sesión, usadas solo en local y fuera del repositorio, para confirmar que la API responde hoy, qué hosts usa, la forma del JSON, cuánto dura la sesión y cuánto cachea ESPN. Sin esto, el diseño es suposición. ¿Usas tu liga o creas una de prueba gratuita? · answered by fer
- [ ] **El Llavero con una app sin firmar** (propuesta aprobada con la spec; falta el dato): la app se firma ad-hoc (ADR 0004), y el acceso a un ítem del Llavero va ligado a la firma. Al instalar una versión nueva, macOS podría pedir permiso de nuevo o negar el acceso. Si pasa, propongo tratarlo como sesión caducada y pedirla otra vez. Lo mide el spike con dos builds distintos. · answered by spike
- [ ] **De dónde sale el estado de los partidos** (propuesta aprobada con la spec; falta el dato): el poller decide «en vivo» con endpoints públicos de Sleeper que no llevan datos del usuario. ¿ESPN los reutiliza o usa los suyos, si los expone? Propongo usar los de ESPN si el spike encuentra un estado fiable en la misma respuesta del marcador, y si no, reutilizar los de Sleeper, que es contactar a Sleeper sin enviarle nada del usuario. Lo decide el plan, con el dato del spike. · answered by spike + fer
- [x] **Identificar mi equipo:** propuesta aprobada con la spec (2026-12-23). Propongo mostrar siempre la lista de equipos y preseleccionar el del dueño que coincide con el `SWID`. En una liga pública sin sesión, el usuario elige. · answered by fer
- [x] **Instrucciones para conseguir la sesión:** propuesta aprobada con la spec (2026-12-23). Si se elige (a), ¿bastan unas instrucciones dentro de la app (Safari y Chrome) o se añade una página en `docs/`? Propongo las dos: unas cortas en la app y otras con capturas en `docs/`. · answered by fer
