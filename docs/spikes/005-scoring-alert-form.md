# Spike FN-022 · Forma del aviso de puntos en el notch: A (zonas compactas) frente a B (píldora)

- Fecha: 2026-11-30 · Tarea: FN-022 · Relacionadas: FN-026, FN-027, FN-028 · Spec 002 §Presentación y §Open questions · ADR 0006
- Entorno: un MacBook con notch (`screens[0]` de 1470 × 956 pt, 60 Hz), macOS 26.7.1, DynamicNotchKit 1.1.0 (la versión fijada).
- Método: prototipo **desechable fuera del repositorio** (`~/Documents/FantasyNotch-spikes/005/`, no versionado, con sus registros en `logs/`). Reutiliza las vistas reales de `App/Notch/` y la `ScoringAlertQueue` de FN-025, con la misma configuración que la app (`hoverBehavior: .all`, `screens[0]`, `colorScheme` oscuro, app sin Dock). Las dos formas se dispararon con teclas desde una terminal, así que la app activa de referencia era la terminal. **Los avisos son sintéticos** (nombres inventados, avatar genérico). Una persona probó el prototipo con un guion y respondió a preguntas concretas.

## Origen de cada dato

Cada hallazgo indica de dónde sale. Se usan cuatro orígenes y no se mezclan:

- **log**: medido por el prototipo, con marca de hora en `logs/run-*.log`.
- **humano**: lo que vio o hizo la persona que probó. Va **sin verificar por el agente**.
- **código**: lectura del código fuente de DynamicNotchKit 1.1.0.
- **no medido**: se declara como tal.

## Pregunta que responde

> ¿Cómo debe mostrarse un aviso de puntos en un Mac con notch: cambiando las dos zonas compactas (A) o con una píldora que baja del notch (B)? (spec 002 §Open questions)

**Respuesta corta:** las dos formas son viables y ninguna tuvo un fallo medido. Se decidió **ofrecer las dos y que cada persona elija en los ajustes** (ver la línea `Decisión:` al final). Quedan dos riesgos para FN-027: el panel pasó a ser ventana clave tras un clic en la tarjeta de A (2 de 140 comprobaciones) y la forma B tarda unos 0,43 s en mostrar la tarjeta.

## Lo que se midió

### Fluidez (log)

- 63 mediciones de unos 1,2 s durante las animaciones (tarjeta simple, secuencia de 6, apellido largo, vuelta al marcador, en A y en B y con los cinco resortes): **0 fotogramas tardíos** (más de 1,5 veces el intervalo esperado). Intervalo esperado y máximo: 16,7 ms (60 Hz).
- **Alcance:** es un indicador del hilo principal del propio proceso, tomado con un `displayLink`. No ve lo que dibuja el compositor ni el pase de «Reducir movimiento». Lo que cuenta es lo que ve la persona.
- Lo que vio la persona (**humano**): eligió el resorte `.smooth` como el mejor de los cinco. No se registró un juicio sobre fluidez ni se anotó qué resorte se veía peor.

### Tamaño y ancho (log + código)

| Medida | Valor | Origen |
|---|---|---|
| Notch | 179 × 32 pt (x de 646 a 825) | log |
| Espacio libre a la derecha del notch hasta el primer icono de la barra de menús | **218 pt** (7 iconos de estado; se leen con `CGWindowListCopyWindowInfo`, capa 25, sin permiso de grabación de pantalla) | log |
| Zona izquierda en A | 26 pt, sin cambiar con o sin tarjeta | log |
| Zona derecha en A, marcador normal | 67 pt | log |
| Zona derecha en A, tarjeta (`+6,4 Rivera`, secuencia de 4 y `+2 más`) | 79, 82, 86, 87 y 45 pt | log |
| Zona derecha en A, apellido largo (`+14,5 Fitzgerald-Smithson`) | **159 pt**, 59 pt por debajo de los 218 libres | log |
| Alto útil de cada zona compacta | el del notch menos 12 pt de márgenes (4 arriba, 8 abajo): unos 20 pt | código (`NotchView.swift`) |
| Alto de la píldora de B | **no medido** | no medido |

- A no tapó iconos por cálculo en este Mac y con 7 iconos. **No medido:** con más iconos, o el lado izquierdo con los menús de una app con muchos menús. La zona izquierda no crece (26 pt), así que el riesgo está solo a la derecha.
- Recomendación para FN-027 (inferida de las cifras): limitar el ancho de la zona derecha a unos 120–160 pt y truncar el apellido, porque el espacio libre cambia con cada Mac y cada persona.

### Tiempos (log)

- **A:** la tarjeta aparece en el mismo ciclo (menos de 1 ms entre pedirla y marcarla visible; la animación dura unos 0,4–0,5 s).
- **B:** la tarjeta queda visible unos **0,43 s** después de pedirla, porque `expand()` espera a que termine la animación de DynamicNotchKit (también ocurre al volver con `compact()`).

### Panel (log)

Nivel `.screenSaver` (1000), `nonactivatingPanel`, `canBecomeKey = true`, `canBecomeMain = false`, `ignoresMouseEvents = false`, `isOpaque = true`, ocupa el **50 % del ancho y el 50 % del alto** de la pantalla (735 × 478 pt, anclado arriba al centro). Es el mismo panel y el mismo tamaño en A y en B; lo que cambia es la forma que se dibuja dentro.

### ¿Bloquea clics hacia otras apps? (log)

- Se puso una ventana de prueba **debajo** del panel (nivel normal), en el centro, a 96 y 151 pt del borde superior de la pantalla, y se hicieron clics mientras había una tarjeta visible.
- **13 clics con tarjeta activa llegaron a la ventana de debajo (6 con A y 7 con B)**, más 2 sin tarjeta. El panel no los bloqueó, aunque su ventana está marcada como opaca: en la práctica `isOpaque = true` no impidió el paso.
- **Humano:** al hacer clic en un icono de la barra de menús junto a la zona derecha (el reloj), el icono reaccionó.
- **No medido:** clics en la franja de menos de 70 pt desde el borde superior, justo debajo de la píldora, y clics sobre la propia tarjeta o píldora (son del aviso y no atraviesan).

### ¿Roba el foco? (log + humano)

- 140 comprobaciones de la app activa, de la ventana clave y de la app frontal durante todas las fases:
  - **138**: la app frontal seguía siendo la terminal, `NSApp.isActive = false` y el panel no era ventana clave.
  - **2**: `NSApp.isActive = true` y `panel.isKey = true` al terminar una fase, **justo después de que la persona hiciera hover y clic sobre la tarjeta en la forma A**. La app frontal que informa `NSWorkspace` siguió siendo la terminal.
- **Humano:** tras hacer clic en la tarjeta y en la píldora, pulsó una tecla en la terminal y las teclas siguieron llegando; dijo que «funciona bien».
- **Lectura:** el panel puede pasar a ser ventana clave por un clic (el panel declara `canBecomeKey = true`, y lo confirmó el log aunque `nonactivatingPanel` evita activar la app). Que el teclado no se desvíe no se midió: solo se tiene lo que reportó la persona. Es el riesgo principal para la regla «una tarjeta nunca toma el foco» y debe volver a probarse con una escritura real en otra app justo después de un clic.

### Hover y clic durante un aviso (log)

- **A:** al pasar el puntero por una zona con tarjeta, el aviso se descartó, se vació la cola y se abrió la vista expandida real; pasaron de 11 a 33 ms entre `isHovering = true` y el descarte.
- **B:** al pasar el puntero por la píldora ocurrió lo mismo, pero **sin cambiar de estado**: la píldora y la vista expandida comparten el único estado `expanded` de DynamicNotchKit, así que solo se cambia el contenido.
- Los clics sueltos no quedaron registrados como clic porque el hover llegaba siempre antes y descartaba la tarjeta: **en la práctica, clic y hover son lo mismo** durante un aviso.
- Al sacar el puntero de la vista expandida, vuelve al compacto (400 ms de espera, como en la app).
- Artefacto del prototipo: pulsar una forma mientras la otra seguía expandida produjo hover con `presentacion=expanded` y tarjeta activa. No es un caso real: la spec dice que con la vista expandida abierta no se muestra ninguna tarjeta.

### «Reducir movimiento» (log + humano + código)

- **log:** la pasada se hizo con el ajuste real activado: `reduceMotion = true` en tres fases (A simple, A en secuencia, B simple). En ese modo el prototipo desactiva sus animaciones propias y cambia el deslizamiento por un fundido.
- **humano:** en A, las zonas «cambiaron de golpe o con fundido» (no vio deslizarse hacia los lados); en B dijo que «funciona bien», sin más detalle.
- **código:** DynamicNotchKit anima el ancho de las zonas con `.smooth` (`NotchView.swift:76`) y **no hay ninguna referencia a «Reducir movimiento» en toda la librería**. Esperaríamos un deslizamiento residual con el ajuste activo. Lo que vio la persona no lo confirma y **no se investigó por qué**; con el prototipo anulando sus propias animaciones es posible que el deslizamiento residual sea imperceptible. FN-027 debe replicar esa configuración (animación propia apagada con el ajuste) y volver a comprobarlo.

### Resortes (humano + código)

- Se probaron cinco: `.smooth`, `.snappy`, `.bouncy`, `.spring(response: 0.45, dampingFraction: 0.78)` y `.spring(response: 0.35, dampingFraction: 0.9)`.
- **Elegido por la persona: `.smooth`.**
- Dónde se usó: en A, para el cambio de contenido de las zonas con la transición `escala 0,6 + opacidad`; en B, para la apertura, el cierre y la conversión (`DynamicNotchTransitionConfiguration`, con `skipIntermediateHides: true`). La librería ya usa `.smooth` por su cuenta para el ancho de las zonas, así que en A la animación del ancho y la del contenido coinciden.

## Comparación de A y B

| | A · zonas compactas | B · píldora |
|---|---|---|
| Aparece | en el mismo ciclo | unos 0,43 s después |
| Qué ocupa | la barra de menús, hasta unos 160 pt a la derecha | un área bajo el notch, **sobre ventanas de otras apps**; alto no medido |
| Estado de DynamicNotchKit | `compact`, el mismo de siempre | `expanded`, compartido con la vista grande |
| Hover durante un aviso | descarta y pasa al estado expandido | descarta y cambia el contenido, sin cambiar de estado |
| Clics a través del panel | sí (6 clics recibidos abajo) | sí (7 clics recibidos abajo) |
| «Reducir movimiento» | reportado como correcto (librería sin soporte propio) | reportado como correcto |
| Preferencia visual de la persona | no se pidió una por forma | no se pidió una por forma |
| En un Mac sin notch | **no existe**: sin notch `compact()` no muestra nada (spike FN-004, código) | la librería lo dibuja como panel flotante (spike FN-004, código) |

## Lo que no se pudo medir

- Un único Mac con notch, a 60 Hz. **No medido:** pantalla ProMotion a 120 Hz, monitor externo, ni un Mac sin notch.
- La fluidez del compositor (el indicador solo cubre el hilo principal) y cuánto tardan realmente las animaciones en pantalla.
- El alto de la píldora, la franja de menos de 70 pt bajo ella y el lado izquierdo con los menús de una app con muchos menús.
- Escribir en otra app justo después de un clic sobre la tarjeta (el único dato es lo que dijo la persona).
- Por qué «Reducir movimiento» no se vio deslizar en A, dado lo que dice el código.
- Sueño y reactivación con un aviso en curso.

Decisión: A y B, a elección de cada persona en los ajustes. Por defecto A (propuesta del agente, pendiente de que el humano la confirme). Razones del humano: poder configurarlo a su gusto. Razones del agente según los datos: ninguna forma tuvo un fallo medido; A aparece al instante y no cubre ventanas de otras apps, y B, según el spike FN-004 (código), se dibuja también en pantallas donde A no existe. La implementación debe vigilar el foco tras un clic y el ancho de la zona derecha. El ADR 0006 lo recoge.
