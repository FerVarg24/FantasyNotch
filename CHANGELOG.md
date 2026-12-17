# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y versionado [semántico](https://semver.org/lang/es/).

## [0.2.0] - sin publicar

Avisos de puntos. No existe todavía el tag `v0.2.0`; la fecha se añade al publicarla (ver [`docs/runbook.md`](docs/runbook.md)).

### Añadido

- **Avisos de puntos:** cuando cambian los puntos de un jugador de tu matchup, el notch muestra una tarjeta de 3 s con el equipo que anotó y el cambio (`+6.4 Hurts`, `−2.0 Hurts`), en verde si te favorece y en rojo si favorece al rival. Si llegan varias a la vez salen en cola y el resto se resume como «+N más». Sin notch, el texto sale en el título del menú de la barra.
- **Dos formas a elegir** desde el menú, con «Forma del aviso»: **Zonas** (el texto sale en las dos zonas junto al notch; por defecto) y **Píldora** (una píldora baja del notch). El cambio se aplica en la siguiente tarjeta, sin reiniciar.
- **Interruptores en el menú:** «Avisos de puntos» (activado por defecto) e «Incluir al rival» (activado por defecto, solo tiene efecto con los avisos activados).
- **Sin avisos falsos:** al arrancar, al cambiar de liga y tras un hueco de más de 10 minutos entre dos consultas la app toma el marcador como punto de partida y no avisa. Abrir la vista expandida descarta los avisos pendientes.
- **Accesibilidad:** con VoiceOver cada tarjeta se anuncia una vez con baja prioridad («Jalen Hurts, más 6.4 puntos»), y con «Reducir movimiento» la tarjeta cambia sin deslizar ni rebotar. Textos en español e inglés.
- **Registro de diagnóstico:** categoría `alerts` con solo contadores y sin nombres, **solo en builds de Debug** (ver [`docs/runbook.md`](docs/runbook.md)).

### Cambiado

- **Principio 5 de `PROJECT.md`:** de «Discreta» a «Respetuosa». Se conserva lo técnico (nunca roba el foco, no bloquea clics hacia otras apps, cae a la barra de menú sin notch) y se permite que dentro del notch sea vistosa, con animaciones cuidadas al estilo de macOS que respeten «Reducir movimiento». Los avisos dentro del notch no son «notificaciones del sistema», que siguen fuera de alcance.
- Tres claves nuevas en `UserDefaults` (`scoringAlertsEnabled`, `scoringAlertsIncludeOpponent`, `scoringAlertForm`), que se escriben solo cuando cambias el ajuste en el menú. Son aditivas: no tocan `settingsVersion` y una versión anterior las ignora.

### Notas

- Los avisos llegan con el retraso del marcador, unos 60–120 s después de la jugada real, y no dicen qué jugada fue.
- Sin sonido ni vibración.
- Pendiente de comprobar en un Mac con notch: el foco al escribir en otra app con la app real y con la píldora, y el alto de la píldora (ver [`docs/manual-checks-notch.md`](docs/manual-checks-notch.md)). Tampoco hay todavía una captura real de un aviso.

## [0.1.0] - sin publicar

Primera versión. Todavía no se ha cortado ningún release ni existe el tag `v0.1.0`; la fecha se añade al publicarla (ver [`docs/runbook.md`](docs/runbook.md)).

### Añadido

- **Marcador en el notch:** vista compacta (avatar y `mis puntos – puntos del rival`, con un decimal) y vista expandida (ambos equipos y cada titular con sus puntos y estado: pendiente, jugando o terminado), sobre DynamicNotchKit. Indicador de "desactualizado" tras dos refrescos fallidos y "Sin matchup" en semana de bye.
- **Sin notch:** si la pantalla principal no lo tiene, el marcador se muestra en el título del menú de la barra.
- **Onboarding:** usuario de Sleeper → ligas de NFL de la temporada actual → elegir liga, con errores inline (usuario inexistente, sin red). Se salta en los siguientes arranques mientras haya liga configurada.
- **Menú de la barra:** refrescar ahora, cambiar de liga, abrir al iniciar sesión (`SMAppService`) y salir. La app no aparece en el Dock.
- **Polling adaptativo:** 60 s con partidos en vivo, 5 min en día de juego y 30 min sin partidos; backoff ×2 con tope de 5 min ante errores; pausa al dormir el Mac o bloquear la pantalla y un refresco al volver. Consulta del estado de los partidos con su propio mínimo y backoff.
- **Caché de jugadores en disco:** como máximo una descarga al día, solo con ID, nombre, posición y equipo; usa la copia anterior si falla la descarga.
- **SleeperKit:** cliente de la API de Sleeper v1 (solo lectura, sin autenticación) con host fijo, tiempos de espera, límite de tamaño de respuesta y errores tipados, más el resolutor de matchups y la lógica de presentación. Se prueba con `swift test`.
- **Distribución:** `.zip` `arm64` sin firmar y con App Sandbox (solo red saliente), creado con un tag semver; `scripts/package-release.sh` con `--dry-run` y workflow de GitHub Actions que prepara el release en borrador.

### Notas

- El estado en vivo de los partidos usa un endpoint no documentado de Sleeper (`api.sleeper.com`). El valor `status: "in_game"` (con `is_in_progress: true`) se observó con partidos reales el 2026-11-29; el reloj y el down & distance ni se usan ni se han observado.
- El intervalo en vivo es de 60 s y no de 15 s: Sleeper cachea `/matchups` 60 s (spike FN-003, ADR 0003).
- Textos solo en español; la localización es/en y la accesibilidad completa están pendientes.
- La pantalla de ajustes existe pero todavía no está alojada en ninguna ventana.
