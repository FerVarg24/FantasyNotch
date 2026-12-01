# ADR 0006 · El aviso de puntos tiene dos formas, A y B, y cada persona elige
- Status: proposed · Date: 2026-11-30 · Decider: fer

## Context
La spec 002 deja abierta la forma del aviso en el notch: **A)** las dos zonas compactas cambian de contenido y crecen hacia los lados, o **B)** una píldora baja del notch (el estado expandido con contenido pequeño). El spike FN-022 (`docs/spikes/005-scoring-alert-form.md`) probó las dos en un MacBook con notch, con un prototipo desechable que reutiliza las vistas reales. Las dos animaron sin fotogramas tardíos (63 mediciones), no bloquearon clics hacia otras apps (13 clics llegaron a una ventana de debajo) y dieron un resultado reportado como correcto con «Reducir movimiento». Ninguna tuvo un fallo medido.

## Decision
Se implementan **las dos formas** y un ajuste para que cada persona elija. Resorte: `.smooth` (elegido por el humano entre cinco).

- **Por defecto: A** (propuesta del agente, **pendiente de confirmación del humano**): aparece en el mismo ciclo, no cubre ventanas de otras apps y es la idea que la spec pidió explorar primero.
- La forma solo aplica con notch en la pantalla de la barra de menús. Sin notch no hay compacto y los avisos salen como texto en el título del `MenuBarExtra` (spec 002), sin cambios.
- Una tarjeta dura 3 s, igual en las dos formas; hover o clic la descarta y abre la vista expandida real (en A se pasa al estado `expanded`; en B solo se cambia el contenido de la píldora).

## Alternatives
- **Solo A.** Más simple y sin ajuste nuevo. Descartada por el humano: prefiere dar la opción.
- **Solo B.** Descartada: tarda unos 0,43 s en mostrar la tarjeta y cae sobre ventanas de otras apps.
- **Una píldora propia fuera de DynamicNotchKit** (un `NSPanel` nuestro). Evitaría los límites de la librería (un solo estado `expanded`, sin soporte de «Reducir movimiento»), pero es más código y más superficie; solo se reconsidera si FN-027 no consigue las dos formas con la librería.

## Consequences
- **Fácil:** la lógica ya está separada (`ScoringEventDetector` y `ScoringAlertQueue` no dependen de la forma). La forma solo cambia las vistas y el controlador; las dos reutilizan `ScoringAlertCard`.
- **Difícil, y a vigilar en FN-027 y FN-028:**
  - **Un ajuste más.** Hoy el plan solo tiene dos interruptores (`AlertSettings`: «Avisos de puntos» y «Incluir al rival»). Hace falta una tercera clave (forma del aviso) y su control en el menú, y FN-026 ya está en marcha sin ella.
  - **Foco.** En 2 de 140 comprobaciones, tras hacer clic en la tarjeta de A, el panel pasó a ser ventana clave y la app a estar activa; la persona reportó que escribir siguió funcionando. Hay que volver a probarlo con una escritura real en otra app y, si se confirma, evitar que la tarjeta reciba el clic (el hover ya descarta) o impedir que el panel sea ventana clave.
  - **B comparte estado con la vista grande.** `NotchPresentationMachine` no necesita un estado nuevo si la píldora se modela como `expanded` con un contenido distinto, pero el controlador debe distinguir «expandido por aviso» de «expandido por hover» para no colapsar ni descartar mal.
  - **Ancho de A.** Limitar la zona derecha a unos 120–160 pt y truncar el apellido: con 7 iconos hay 218 pt libres, pero ese espacio cambia con cada Mac.
  - **«Reducir movimiento».** La librería anima el ancho de las zonas con `.smooth` sin consultar el ajuste; la persona vio el cambio sin deslizar, pero no se sabe por qué. FN-027 debe apagar sus propias animaciones con el ajuste y comprobarlo de nuevo.
- **Sin medir:** el alto de la píldora, la franja de menos de 70 pt bajo ella, un Mac sin notch, 120 Hz y el lado izquierdo con menús largos (ver el spike).
- **Cómo revertirlo:** dejar una sola forma es quitar la clave del ajuste y una de las dos vistas; el detector, la cola y las tarjetas no cambian. Queda aislado en `App/Notch/` y detrás del interruptor «Avisos de puntos».
