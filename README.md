# FantasyNotch

El marcador de tu matchup de **Sleeper** (Fantasy Football) en vivo, en el notch de tu MacBook. Sin abrir el navegador ni la app del teléfono.

- **Compacto:** tu avatar a la izquierda del notch y `mis puntos – puntos del rival` a la derecha, con un decimal.
- **Expandido** (al pasar el cursor o hacer clic): ambos equipos con avatar, nombre y total, y cada titular con sus puntos y si está pendiente, jugando o terminado.
- **Avisos de puntos:** cuando le suben o le bajan los puntos a un jugador de tu matchup, el notch lo muestra unos segundos (ver [Avisos de puntos](#avisos-de-puntos)).
- **Barra de menú:** refrescar ahora, cambiar de liga, activar los avisos de puntos, elegir su forma, abrir al iniciar sesión y salir. Si tu pantalla principal no tiene notch, el marcador se muestra en el título del menú.

![Vista compacta del notch: a la izquierda el avatar genérico del equipo y a la derecha el marcador 116.6 – 95.3 en verde, que indica que vas ganando](docs/images/notch.png)

*Vista compacta en el notch: avatar del equipo a la izquierda (aquí el genérico que se muestra cuando no hay foto) y `mis puntos – puntos del rival` a la derecha, en verde cuando vas ganando.*

![Vista expandida: dos columnas, "Your Team" con 116.6 puntos en verde y "Equipo 4" con 95.3, cada una con sus diez titulares, sus puntos y una marca de estado; al pie, "Actualizado hace 18 s"](docs/images/notch-expanded.png)

*Vista expandida: ambos equipos con su total y cada titular con sus puntos y su estado (✓ terminado, ○ pendiente, ● jugando, – sin datos de su partido). Abajo, hace cuánto se actualizó. Las dos capturas son reales, de una liga de prueba.*

## Avisos de puntos

Cuando cambian los puntos de un jugador de tu matchup, el notch muestra una tarjeta de 3 s con el equipo que anotó y el cambio, por ejemplo `+6.4 Hurts` o `−2.0 Hurts`: en verde si te favorece y en rojo si favorece al rival. Si llegan varias a la vez salen una detrás de otra y el resto se resume como «+N más». Sin notch, el mismo texto sale en el título del menú de la barra, también 3 s por tarjeta.

- **Llegan con el retraso del marcador**, unos 60–120 s después de la jugada real: la app avisa cuando el total cambia, no cuando ocurre la jugada.
- **No dicen qué jugada fue**, solo cuántos puntos cambió el jugador y a quién.
- **Al arrancar, al cambiar de liga y tras un hueco de más de 10 minutos (por ejemplo, tras dormir el Mac más de ese tiempo) no sale ningún aviso**: la app toma ese marcador como punto de partida y avisa de los cambios siguientes.
- **Si abres la vista expandida**, se descartan los avisos pendientes y no salen otros mientras esté abierta.
- **Sin sonido ni vibración**, y no son notificaciones del sistema: viven dentro del notch.
- **Cómo apagarlos o cambiarlos**, desde el menú de la barra: *Avisos de puntos* los activa o apaga (vienen activados), *Incluir al rival* decide si también avisan de los cambios del rival y *Forma del aviso* elige entre **Zonas** (el texto sale en las dos zonas junto al notch, que crecen hacia los lados; es la forma por defecto) y **Píldora** (una píldora baja del notch). El cambio se aplica en la siguiente tarjeta, sin reiniciar.

Las dos formas animan con un resorte suave y, con «Reducir movimiento» activado, cambian sin deslizar. Una tarjeta nunca debería quitarte el foco de lo que escribes ni bloquear clics hacia otras apps; esa comprobación con la app real escribiendo en otra app sigue pendiente (ver [`docs/manual-checks-notch.md`](docs/manual-checks-notch.md)).

> **Pendiente del humano:** todavía no hay una captura real de un aviso en el README, y no se incluye ninguna inventada. Se añadirá cuando se tome una con datos reales.

## Requisitos

- macOS 14 o posterior, en un Mac con Apple Silicon (el release es solo `arm64`).
- Una cuenta de Sleeper con al menos una liga de NFL en la temporada actual. Solo necesitas tu nombre de usuario; no hay contraseñas ni inicio de sesión.

## Instalación (versión sin firmar)

Los releases se publican en [GitHub Releases](../../releases) como un `.zip` **sin firmar ni notarizar** (ver [ADR 0004](docs/adr/0004-unsigned-sandboxed-distribution.md)), así que macOS mostrará una advertencia la primera vez.

1. Descarga `FantasyNotch-<versión>.zip` del release, descomprímelo y mueve `FantasyNotch.app` a `/Applications`.
2. Haz **clic derecho sobre la app → Abrir**, y confirma en el diálogo.
3. Si macOS no ofrece el botón *Abrir* (en macOS 15 o posterior suele pasar), intenta abrirla una vez, y luego ve a **Ajustes del Sistema → Privacidad y seguridad**, baja hasta el aviso sobre FantasyNotch y pulsa **Abrir de todos modos**.
4. En el primer arranque, escribe tu usuario de Sleeper y elige la liga. La app no necesita reiniciarse.

La app vive en la barra de menú y no aparece en el Dock.

## Compilar desde el código

Necesitas Xcode y [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
bash scripts/verify.sh          # swift test + xcodegen + xcodebuild
open FantasyNotch.xcodeproj     # después de verify.sh (o de `xcodegen generate`)
```

El proyecto de Xcode se genera desde `project.yml`; no se versiona. Para empaquetar un `.zip` local sin publicar nada: `bash scripts/package-release.sh --dry-run`.

## Cómo está hecho

- `App/`: la app SwiftUI (notch, menú de la barra, onboarding, ajustes, integración).
- `Packages/SleeperKit/`: el cliente de Sleeper, la caché, el polling y la lógica de presentación. Se prueba con `swift test` sin la app.
- Decisiones de diseño en [`docs/adr/`](docs/adr/) y especificación en [`docs/specs/001-mvp/`](docs/specs/001-mvp/).

## Privacidad

- **Sin backend, sin cuentas, sin telemetría.** La app habla directamente con Sleeper desde tu Mac.
- Lo único tuyo que guarda, en local, es tu nombre de usuario de Sleeper (que es público), tu ID de usuario y el ID de tu liga, en las preferencias de la app.
- También guarda en disco una copia mínima del catálogo de jugadores de Sleeper (ID, nombre, posición y equipo) para no descargarlo más de una vez al día.
- Se ejecuta con **App Sandbox** y solo con permiso de red saliente.
- Se conecta solo a tres hosts de Sleeper: `api.sleeper.app` (API pública y documentada), `api.sleeper.com` (estado de los partidos; es un endpoint **no documentado** de Sleeper y puede cambiar sin aviso) y `sleepercdn.com` (el CDN público desde el que se cargan los avatares).

## Limitaciones conocidas

- El estado "en vivo" de un partido depende de ese endpoint no documentado, que puede cambiar sin aviso. El valor `in_game` sí se observó con partidos reales (2026-11-29); el reloj y el down & distance ni se usan ni se han verificado. Los casos en vivo de las pruebas unitarias siguen siendo sintéticos.
- El marcador llega como mucho unos 64 s después de que Sleeper publique el cambio (medido el 2026-11-29 con partidos reales; ver «Frescura medida» en el [runbook](docs/runbook.md)). El retraso entre la jugada y los datos de Sleeper no se ha medido, así que los «hasta 2 minutos en el peor caso» siguen siendo teóricos en esa parte.
- Los textos están solo en español por ahora.

## Licencia

[MIT](LICENSE) © 2026 FerVarg24.
