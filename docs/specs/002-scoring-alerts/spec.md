# Spec 002 · Avisos de puntos en el notch
- Status: approved (fer, 2026-11-28) · Owner: fer · PROJECT principles: 1, 4, 5 (el 5 se reescribe como «Respetuosa» en el PR #44)

## Problem
El notch muestra el total (`116.6 – 95.3`) y, al expandirlo, cada titular con sus puntos. Pero **el total cambia sin avisar**: para saber *quién* anotó hay que estar mirando el notch justo cuando cambia, o abrir la vista expandida y comparar de memoria. Con consultas cada 60 s y varios partidos a la vez, los cambios pasan desapercibidos. No hay una medición de cuánto; es la observación del autor al usar la app en una liga de prueba.

## Decisiones ya tomadas por el humano (2026-11-28)
- Avisos de **mis titulares y de los del rival**, distinguibles.
- **Una sola liga** por ahora, pero cada aviso lleva su `leagueId` para que después encaje el soporte de varias ligas (principal fija en el notch y cambio manual; **fuera de este alcance**).
- Al anotar entre dos consultas, el notch **crece un poco** y dice «+X puntos de <jugador>».
- Si varios anotaron entre consultas, un **carrusel automático**.
- Los avisos van **antes** que varias ligas.
- **Vistosos, no discretos:** el aviso debe llamar la atención con **animaciones bonitas y placenteras de ver, al estilo de Apple/macOS** (resortes suaves, transiciones fluidas). **Sin sonido ni vibración por ahora.** El principio 5 de `PROJECT.md` («Discreta») no refleja esa intención y se corrige por PR (preparado a petición del humano).
- **La forma del aviso (2026-11-30, ADR 0006):** el humano decidió ofrecer **las dos formas**, a elección de cada persona en el menú: **A)** las dos zonas junto al notch cambian de contenido y crecen hacia los lados, y **B)** una píldora que baja del notch. Por defecto **A**: es una propuesta del agente en el ADR, que el humano confirma al mergear.
- **Datos reales:** se graban el domingo 2026-11-29 con la liga de prueba.

## Stories
- Como jugador, quiero ver en el notch cuándo uno de mis titulares suma puntos y cuántos, para enterarme sin abrir la vista expandida.
- Como jugador, quiero ver también cuándo anota un titular de mi rival, para saber qué me quita ventaja.
- Como jugador con muchos partidos a la vez, quiero que los avisos de varias anotaciones se muestren uno tras otro sin que yo haga nada.
- Como persona que trabaja con la app abierta, quiero poder apagar los avisos, para que no me distraigan.

## Acceptance criteria (EARS)
**Detección** (lógica pura en SleeperKit)
- When a snapshot arrives for the same league and week as the previous one, the system shall produce one scoring event for each starter present on the same side in both snapshots whose points differ by at least 0.1.
- Where one player has several scoring plays between two consecutive snapshots, the system shall produce a single event with the summed difference.
- While there is no previous snapshot for the same league and week (app launch, league change, week change), the system shall produce no events and shall take the incoming snapshot as the baseline.
- If more than 10 minutes pass between two snapshots (resume after sleep, long backoff), the system shall produce no events and shall take the incoming snapshot as the new baseline.
- If a player enters or leaves the starters between two snapshots (lineup change), the system shall produce no event for that player.
- Each event shall carry `leagueId`, `week`, side (mine or rival), `playerId`, name, position, the signed difference and the observation time.

**Presentación**
- When there are events and the notch is compact, the system shall show them as cards that draw attention: the avatar of the team that scored and `+6.4 <apellido>`, in the form the user chose: **A)** the two compact zones changing content and growing sideways (the default), or **B)** a short pill dropping below the notch (the expanded state with small content). Either way, a card shall never block clicks to other apps and, after a click on it, the active app shall not change.
- The card colour shall be green when the change favours me (my player gains or the rival's loses) and red when it favours the rival; the sign and the avatar shall always be present, so colour is never the only signal.
- When there are several events, the system shall order them by absolute difference, largest first, show each card for 3 s and advance automatically, then return to the score.
- If there are more than 4 events from one poll, the system shall show the first 4 and a final card «+N más».
- When new events arrive while cards are showing, the system shall append them, merging cards of the same player, with at most 8 cards queued.
- When the user hovers or clicks the notch (expanded view), the system shall discard the queued cards; while the expanded view is open the system shall show no cards.
- When a card appears, is replaced or disappears, the system shall animate it with a smooth spring-style transition, in the style of macOS, without dropped frames.
- If «Reducir movimiento» is on, cards shall replace each other without sliding or bouncing (instant swap or fade), keeping the same timing.
- If the main screen has no notch, the system shall show the same text in the menu bar title for 3 s per card, then the score again.
- Negative differences (turnovers, stat corrections) shall be shown with the sign «−», with the same rules.

**Control**
- The menu shall offer «Avisos de puntos» (on by default) and «Incluir al rival» (on by default); both persist locally and apply without restarting.
- While «Avisos de puntos» is off, the system shall show no cards.
- The menu shall offer «Forma del aviso» with «Zonas» (A) and «Píldora» (B), persisted locally; a change shall apply from the next card without restarting, and the control shall be disabled while «Avisos de puntos» is off.
- Where VoiceOver is running, each card shall be announced once with low priority, for example «Jalen Hurts, más 6.4 puntos».

## Non-functional
- **Red:** ninguna llamada nueva; los avisos salen de las mismas consultas a `/matchups` (principio 4 intacto).
- **Latencia:** la tarjeta aparece en el mismo ciclo que el cambio del total, con su mismo retraso de 60–120 s respecto a la jugada real. No es instantáneo y no se promete serlo.
- **CPU y memoria:** se mantienen los objetivos de `PROJECT.md` (< 1 % y < 100 MB). Sin temporizadores mientras no hay tarjetas; una espera por tarjeta.
- **Privacidad:** los eventos viven solo en memoria, no se guardan ni salen de la Mac. Los logs no incluyen nombres de jugador ni de usuario, solo el número de eventos.
- **Foco y clics:** una tarjeta nunca toma el foco ni bloquea clics hacia otras apps. Lo vistoso es cuestión de tamaño y animación, no de interrumpir lo que haces. Tamaño máximo y animación: por decidir con el spike en pantalla; un ancho grande puede tapar iconos de la barra de menús, y eso se mide.
- **Accesibilidad:** contraste mínimo 4.5:1 sobre el negro del notch; textos en es y en.
- **Calidad:** el detector tiene tests de cada rama con fixtures reales de `/matchups` consecutivos (anonimizados como `SleeperKitMocks/Fixtures/README.md`).

## Out of scope
- Notificaciones del sistema (`UNUserNotificationCenter`), sonidos o vibración.
- Decir *qué* pasó (touchdown, gol de campo): Sleeper no lo expone en `/matchups`; solo hay puntos y quién.
- Varias ligas a la vez, y elegir la liga principal (el `leagueId` del evento es solo preparación).
- Jugadores de banca y proyecciones.
- Historial de avisos pasados o persistencia de eventos.
- Filtrar por jugador o por posición.

## Open questions
Aprobadas con el spec el 2026-11-28: se toman las propuestas indicadas en cada una y los números se ajustan con datos reales.

- [x] **Forma del aviso:** respondida por el humano (2026-11-28): explorar el compacto, y que sea vistoso. Queda abierta la comparación A (zonas compactas) frente a B (píldora bajo el notch). · answered by spike (nueva tarea)
- [x] **Principio 5 de PROJECT.md («Discreta»):** respondida (2026-11-28): se reescribe conservando lo técnico (no robar el foco, no bloquear clics, caer a la barra de menús sin notch) y se aclara «notificaciones». El humano pidió que lo prepare un agente; el PR lo mergea él. · answered by fer
- [x] **¿Qué significa «vistoso»?** Respondida (2026-11-28): animaciones bonitas y placenteras al estilo de Apple; sin sonido ni vibración por ahora. · answered by fer
- [x] **¿Se anima bien el cambio de ancho del compacto en DynamicNotchKit 1.1.0, y la píldora B cabe y se ve bien?** Respondida por el spike FN-022 (ADR 0006): las dos formas animaron sin fotogramas tardíos (63 mediciones) y no bloquearon clics (13 clics llegaron a una ventana de debajo). Quedan sin medir el alto de la píldora, la franja bajo ella, un Mac sin notch y 120 Hz, y en 2 de 140 comprobaciones un clic en la tarjeta de A dejó al panel como ventana clave: FN-027 y FN-028 lo vuelven a probar. · answered by spike
- [x] **Números propuestos** (0.1 de umbral, 10 min de hueco, 3 s por tarjeta, 4 por consulta, 8 en cola, 120 pt): son puntos de partida; se ajustan con datos reales. · answered by fer tras ver datos
- [x] **Puntos negativos:** ¿mostrarlos? Propongo que sí, con «−». · answered by fer
- [x] **Sin notch:** ¿texto en el título de la barra de menús por 3 s? Propongo que sí, por el principio 5. · answered by fer
- [x] **VoiceOver:** ¿anunciar cada tarjeta? Puede ser ruidoso con muchas anotaciones. Propongo anunciar solo si VoiceOver está activo y poder apagarlo con el mismo interruptor. · answered by fer
- [x] **Datos reales del domingo:** respondida (2026-11-28): se graban con la liga de prueba el domingo 2026-11-29. Quedan por acordar los detalles: de dónde sale el ID de la liga, dónde se guardan los archivos sin anonimizar (fuera del repositorio), el horario, y si se graba también `scores` para ver por fin el valor real de `in_game`. · answered by fer
- [x] **Dónde viven los interruptores:** en el menú, porque `SettingsView` no está alojada en ninguna ventana. Depende de la decisión pendiente sobre esa pantalla. · answered by fer
