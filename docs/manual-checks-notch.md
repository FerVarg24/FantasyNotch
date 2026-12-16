# Comprobaciones manuales en un Mac con notch

Lista de lo que **nadie ha medido todavía** en los avisos de puntos y hace falta una persona delante de un Mac con notch. Está escrita para seguirse sin abrir el spike; las fuentes están al final de cada punto.

Ninguna casilla viene rellena. Un punto solo pasa a «pasa» o «falla» cuando alguien lo ha visto: lo que no se pueda hacer se deja como «no medido» con el motivo.

## Cómo registrar

Para cada punto, anotar en el PR de la tarea que lo consume:

- **Resultado:** un número (pt, ms, clics) o «pasa» / «falla» / «no medido».
- **Equipo:** modelo del Mac, tamaño de pantalla, frecuencia (60 o 120 Hz) y si había monitor externo.
- **Forma:** A (zonas) o B (píldora), según el ajuste «Forma del aviso» del menú.
- **Origen:** `log` (lo reportó un comando o la app), `humano` (lo vio o lo sintió una persona) o `cálculo`. No mezclarlos.

## Preparación

1. Mac con notch, la app compilada desde la rama de la tarea y una forma de ver avisos: un partido en vivo con la liga configurada, o el arnés desechable de FN-027 (`~/Documents/FantasyNotch-spikes/027/`, fuera del repositorio y con avisos sintéticos). La grabación del 2026-11-29 también está fuera del repositorio y el runbook no explica cómo reproducirla.
2. Menú de la barra → «Avisos de puntos» activado y «Forma del aviso» en la que toque probar.
3. Otra app abierta y en primer plano donde se pueda escribir (un editor de texto vale), para saber a cuál llegan las teclas.
4. Reducir movimiento apagado, salvo en el punto que lo pide.

## 1. Foco tras un clic, con la app real y escribiendo (FN-027, FN-033)

**Qué hacer:** con un aviso en pantalla, hacer clic sobre la tarjeta (A) o la píldora (B) y, sin tocar nada más, escribir una frase corta en la otra app. Repetir varias veces, también tras un hover.

**Qué mirar:** que las teclas llegan a la otra app y que esta sigue siendo la app activa; la tarjeta nunca debe robar el foco.

**Contexto (lo ya medido, no se repite aquí):** el spike dejó abierto este riesgo y que el teclado no se desvíe solo lo dijo la persona (§¿Roba el foco?). El PR de FN-027 (#58) lo midió en A con un conductor desechable fuera del repositorio, no con la app real, y arregló el foco con `becomesKeyOnlyIfNeeded`; sus cifras viven en ese PR.

**Falta:** repetirlo con la app real y con la píldora de B, que usa el estado expandido y tiene que pasar por la misma política (`move()` en `NotchController`). En B no hay ninguna medición.

**Consume:** FN-027 (A, con la app real) y FN-033 (B). Fuente: `docs/spikes/005-scoring-alert-form.md` §¿Roba el foco?.

## 2. Alto de la píldora de B (FN-033)

**Qué hacer:** con un aviso de B en pantalla, medir cuánto baja la píldora desde el borde superior de la pantalla (captura de pantalla a tamaño real con una regla, o el `frame` del panel escrito en un log por una compilación de prueba, que no se versiona).

**Qué mirar:** el alto en pt, con y sin apellido largo, y que no cambia entre tarjetas.

**Consume:** FN-033. Fuente: spike 005 §Lo que no se pudo medir.

## 3. Franja de menos de 70 pt bajo la píldora (FN-033)

**Qué hacer:** con la píldora visible, hacer clic en la franja que queda justo debajo de ella, a menos de 70 pt del borde superior, sobre una ventana de otra app puesta detrás.

**Qué mirar:** si el clic llega a la ventana de debajo o lo absorbe el panel (su tamaño está en el spike, §Panel).

**Contexto:** el spike midió clics a otras alturas bajo el panel (§¿Bloquea clics hacia otras apps?); esta franja es la que quedó sin medir.

**Consume:** FN-033. Fuente: spike 005 §¿Bloquea clics hacia otras apps?.

## 4. Clics sobre la propia tarjeta o píldora (FN-027, FN-033)

**Qué hacer:** hacer clic sobre la tarjeta de A y sobre la píldora de B.

**Qué mirar:** que el clic expande la vista y no atraviesa hacia la ventana de debajo; cuánto tarda en expandirse; y, junto con el punto 1, que la app activa no cambia.

**Contexto:** el PR #58 midió el clic en A con el arnés; en B no hay datos. Lo que falta es hacerlo con la app real.

**Consume:** FN-027 y FN-033. Fuente: spike 005 §Hover y clic durante un aviso y §Lo que no se pudo medir.

## 5. Lado izquierdo con los menús de una app con muchos menús (FN-027)

**Qué hacer:** poner en primer plano una app con muchos menús (por ejemplo, un IDE o un editor de vídeo) y lanzar un aviso de A.

**Qué mirar:** si la zona izquierda del compacto se superpone a los menús de la app o los tapa; el espacio libre cambia con cada Mac y con cada app.

**Consume:** FN-027 (la zona izquierda). Fuente: spike 005 §Lo que no se pudo medir.

## Otros pendientes declarados

Cada uno sale de lo que el spike o el PR de FN-027 dijeron que no vieron. Registrar el resultado en el PR que corresponda; ninguno bloquea los puntos de arriba.

| Pendiente | Qué hacer | Fuente |
|---|---|---|
| VoiceOver real | Activar VoiceOver y comprobar que cada tarjeta se anuncia una vez («Alex Rivera, más 6.4 puntos»); hasta ahora solo se probaron las etiquetas | PR #58 |
| Reducir movimiento con A | Con el ajuste activo, ver si la zona se desliza o cambia «de golpe o con fundido»; no se investigó por qué no se vio deslizar | spike 005, PR #58 |
| Avatares reales | Lanzar un aviso con el `avatarURL` de un equipo real; el arnés usó siempre el genérico | PR #58 |
| Pantalla recién conectada | Conectar un monitor con un aviso en curso y hacer clic; el panel recreado recupera la política de foco en el siguiente hover | PR #58 |
| Sueño y reactivación | Dormir y despertar el Mac con un aviso en curso | spike 005 |
| Otras pantallas | Monitor externo, pantalla ProMotion a 120 Hz y un Mac sin notch (donde A no existe y B se dibuja como panel flotante) | spike 005 |
| Fluidez y duración real de las animaciones | Grabar la pantalla mientras entra y sale un aviso y contar los fotogramas; el indicador de la app solo cubre el hilo principal, no el compositor | spike 005 §Lo que no se pudo medir |

## Fuentes

- `docs/spikes/005-scoring-alert-form.md` §¿Bloquea clics hacia otras apps?, §¿Roba el foco? y §Lo que no se pudo medir
- `docs/adr/0006-scoring-alert-form.md`
- PR #58 (FN-027): lo medido con el conductor desechable y lo declarado sin verificar
