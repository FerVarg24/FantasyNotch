# Runbook de FantasyNotch

Qué hacer para publicar una versión y para diagnosticar problemas. Todo lo que aquí se afirma sale de `scripts/`, `.github/workflows/`, el código y los ADR; lo que no se ha probado en un Mac real está marcado.

## Cortar un release

Los releases los crea **un humano** con un tag semver ([ADR 0004](adr/0004-unsigned-sandboxed-distribution.md)): `.zip` `arm64`, sin firmar ni notarizar. Un agente no publica.

1. **`main` en verde.** El workflow `CI` corre `bash scripts/verify.sh` en cada PR. Comprueba que el último commit de `main` pasó.
2. **Actualiza `CHANGELOG.md`.** Cambia `## [X.Y.Z] - sin publicar` por la fecha real y revisa que "Añadido" y "Notas" digan la verdad de esa versión.
3. **Ensayo local, sin publicar nada:**
   ```bash
   bash scripts/package-release.sh --dry-run
   ```
   Compila en Release, empaqueta, valida que el `.zip` contiene `FantasyNotch.app/Contents/MacOS/FantasyNotch` y lo borra. Sin `--dry-run` deja `dist/FantasyNotch-<versión>.zip`.
4. **Crea y sube el tag** (esto es lo que dispara el release):
   ```bash
   git tag vX.Y.Z
   git push origin vX.Y.Z
   ```
5. **El workflow `Release`** (`.github/workflows/release.yml`, en cada tag `v*`) instala XcodeGen, ejecuta `scripts/package-release.sh --version X.Y.Z` y crea un release **en borrador** con el `.zip` y las notas generadas.
6. **Revisa el borrador** en GitHub Releases (el `.zip` está, las notas son correctas, la versión coincide) y **publícalo a mano**.
7. **Prueba de humo en un Mac limpio** (no automatizada): descarga el `.zip` publicado, ábrelo con clic derecho → Abrir, completa el onboarding y comprueba que aparece el marcador.

**Si algo sale mal:** un tag mal puesto o un borrador erróneo se borran antes de publicar (`gh release delete vX.Y.Z` y `git push --delete origin vX.Y.Z`); no reutilices un tag que ya estuvo público, sube la siguiente versión. El rollback para los usuarios es bajar la versión anterior de GitHub Releases; `settingsVersion` permite que una versión vieja ignore ajustes escritos por una más nueva.

## Diagnosticar

### Ver los logs

Todos los mensajes usan el subsistema `com.fervarg.FantasyNotch`:

```bash
log stream --level debug --predicate 'subsystem == "com.fervarg.FantasyNotch"'
```

Los mensajes están en nivel `debug`, por eso hace falta `--level debug`. Para ver el pasado: `log show --last 30m --info --debug --predicate 'subsystem == "com.fervarg.FantasyNotch"'`.

Qué categorías hay, según el código:

| Categoría | De dónde viene | ¿En un release? |
|---|---|---|
| `api` | cliente de Sleeper y consulta del estado de los partidos | sí |
| `app` | arranque, onboarding, cambio de liga, eventos de sueño y bloqueo | **solo en builds de Debug** |
| `poller` | ciclo de polling (modo, backoff, refrescos) | **solo en builds de Debug** |
| `alerts` | avisos de puntos: eventos recibidos, descartados y tarjetas mostradas | **solo en builds de Debug** |

Para diagnosticar el polling, el arranque o los avisos hay que compilar en Debug (`xcodebuild build` con la configuración por defecto, o desde Xcode). Los identificadores de usuario y liga se registran como `private`: en un Mac sin modo de desarrollo aparecen como `<private>`.

#### Contadores de los avisos de puntos

La categoría `alerts` solo registra contadores: nunca nombres de jugadores ni de equipos.

```bash
log stream --level debug --predicate 'subsystem == "com.fervarg.FantasyNotch" AND category == "alerts"'
```

| Mensaje | Qué significa |
|---|---|
| `events queued=N pending=M` | llegaron N eventos de puntos y quedan M tarjetas en cola |
| `events dropped=N enabled=… expanded=…` | se descartaron N eventos: `enabled=false` es el interruptor «Avisos de puntos» apagado y `expanded=true` es la vista expandida abierta |
| `carousel finished shown=N` | terminó una tanda y se mostraron N tarjetas |

Si no ves ninguna línea tras un cambio de puntos, ese cambio no llegó a convertirse en evento (ver «No salen avisos» abajo).

### Síntomas habituales

| Síntoma | Qué mirar |
|---|---|
| macOS no deja abrir la app | Es esperado en una app sin firmar: clic derecho → Abrir, o *Ajustes del Sistema → Privacidad y seguridad → Abrir de todos modos* (macOS 15 o posterior). |
| No aparece ningún marcador | ¿Hay liga configurada? Menú → *Cambiar de liga…*. ¿Es semana de bye? Se muestra "Sin matchup". ¿Sin notch en la pantalla principal? El marcador va en el título del menú de la barra, no en el notch. |
| El marcador sale como "desactualizado" | Dos refrescos seguidos fallaron (red, límite 429 o error 5xx de Sleeper). La app reintenta con backoff ×2 hasta 5 min y limpia el aviso en el primer éxito. Busca errores en la categoría `api`. |
| El marcador no se refresca cada 60 s en vivo | El modo en vivo depende del endpoint no documentado de `api.sleeper.com`. Si falla, el poller conserva el modo anterior y, tras 3 fallos seguidos, baja de en vivo a día de juego hasta que vuelva a responder. |
| El marcador se atrasa | Esperado hasta unos 2 minutos en el peor caso teórico (caché de 60 s de Sleeper más un ciclo de 60 s). Del lado de la app se midió el 2026-11-29: el cambio se ve como mucho unos 64 s después de que sea visible en la API (ver «Frescura medida»). Más retraso apunta a Sleeper o a un backoff; el retraso entre la jugada y los datos de Sleeper no se ha medido. |
| Al empezar los partidos el marcador va hasta unos 5 min por detrás | Al inicio de una ventana de partidos la app sigue en el modo de «día de juego» (consulta cada 5 min) hasta su siguiente consulta, y solo entonces pasa a «en vivo». El 2026-11-29 el primer `in_game` se vio en la grabación a las 12:04 y la app pasó a en vivo en su consulta de las 12:06:13. Pasa solo; no hay nada que arreglar. |
| "Abrir al iniciar sesión" no se activa | Al activarlo, macOS muestra un aviso y la app aparece en *Ajustes del Sistema → General → Elementos de inicio* (verificado el 2026-11-28 con una build firmada ad hoc). Si no queda activo, puede estar pendiente de aprobación ahí; la app lo indica en el menú. Una build de pruebas registra su propia ruta: desactívalo al terminar. |
| No salen avisos de puntos | Por orden de probabilidad: **1)** el interruptor «Avisos de puntos» del menú está apagado (el contador dice `events dropped … enabled=false`; «Incluir al rival» apagado solo quita los del rival). **2)** La vista expandida está abierta o se abrió hace un momento: abrirla descarta la cola (`expanded=true`). **3)** Es la primera consulta tras arrancar, tras cambiar de liga o de semana, o tras un hueco de más de 10 minutos entre dos consultas (por ejemplo, tras dormir el Mac): sin marcador anterior la app lo toma como punto de partida y no avisa; el siguiente cambio sí. **4)** El cambio fue de menos de 0,1 puntos, que no avisa. **5)** Sin notch los avisos salen en el título del menú de la barra, no en el notch. Recuerda que un aviso llega con el retraso del marcador (60–120 s después de la jugada). Para ver qué ocurrió, usa los contadores de arriba en una build de Debug. |
| El notch parpadea menos de 1 s al despertar el Mac | Comportamiento conocido e inofensivo. Al despertar macOS avisa varias veces seguidas de un cambio de pantallas, aunque no haya cambiado nada, y la app cierra y reabre el notch en cada aviso. Se decidió no corregirlo. |

### Reiniciar los ajustes y la caché

La app corre con App Sandbox, así que sus archivos viven en el contenedor:

Cierra la app y ejecuta:

```bash
defaults delete com.fervarg.FantasyNotch            # usuario, liga y versión de ajustes
rm -f ~/Library/Containers/com.fervarg.FantasyNotch/Data/Library/Application\ Support/FantasyNotch/players-v1.json
```

Si tras `defaults delete` la app sigue arrancando sin onboarding, borra el archivo de preferencias del contenedor: `rm -f ~/Library/Containers/com.fervarg.FantasyNotch/Data/Library/Preferences/com.fervarg.FantasyNotch.plist`. Ambas rutas existen en el contenedor (comprobado el 2026-11-28 listando el directorio), pero el borrado en sí (`defaults delete` y `rm`) **no se ha ejecutado** para no perder ajustes reales.

Tras borrar los ajustes, la app vuelve al onboarding en el siguiente arranque. La caché de jugadores se vuelve a descargar sola (como máximo una vez al día).

### Pruebas en el repositorio

```bash
bash scripts/verify.sh                                                         # todo: swift test + xcodegen + xcodebuild
swift test --package-path Packages/SleeperKit                                  # solo SleeperKit
swift test --package-path Packages/SleeperKit --filter MatchupPollerTests      # un grupo
```

## Verificado en un Mac real

Probado el **2026-11-28**, un sábado por la tarde, en un MacBook con notch, con una **build de Debug** de `main` (commit `27c4c6d`) y la liga de prueba del autor. Los logs son los del subsistema `com.fervarg.FantasyNotch`. "Log" significa que se vio en ellos con su hora; "humano" significa que lo comprobó el autor a simple vista.

| Qué | Resultado | Cómo se comprobó |
|---|---|---|
| Arranque con liga ya configurada | Salta el onboarding y muestra el marcador | humano |
| "Refrescar ahora" | Pide `scores` y `matchups` | log |
| Bloqueo de pantalla (`Ctrl+Cmd+Q`) | Pausa al bloquear; reanuda al desbloquear con un refresco inmediato | log |
| Pantalla apagada (`pmset displaysleepnow`) | Pausa en el primer evento `screenOff`; reanuda al volver, con refresco inmediato | log |
| Suspensión del Mac | Pausa al dormir; reanuda al despertar, con el refresco 0,2 s después | log |
| Varios motivos de pausa a la vez (sueño, pantalla apagada y bloqueo) | Solo reanuda cuando se levanta el último; los eventos intermedios no hacen nada | log |
| Monitor externo como pantalla principal | `hasNotch=false` y el marcador pasa al título del menú; al volver al Mac, `hasNotch=true` y vuelve el notch | log y humano |
| "Abrir al iniciar sesión" | macOS muestra un aviso y la app aparece en Elementos de inicio | humano |
| VoiceOver y "Reducir movimiento" en la vista expandida | Funcionan bien | humano (no se anotó la frase exacta que dice VoiceOver) |
| Modo "día de juego" | Con partidos al día siguiente, el poller consultó cada 5 min exactos tras pedir `scores` | log |
| Mínimo propio de 60 s para `scores` | Al despertar, a los 59,6 s de la última consulta, pidió `matchups` pero no `scores` | log |
| Rutas del contenedor del sandbox | `players-v1.json` y `com.fervarg.FantasyNotch.plist` existen donde indica este runbook | listado del directorio |

Matices:

- Apagar la pantalla hizo que el Mac se bloqueara solo 230 ms después (el ajuste de pedir contraseña al apagarse la pantalla), así que **reanudar solo por pantalla encendida, sin bloqueo, no se aisló** en esta prueba. Lo cubren los tests unitarios de `PauseReasons`.
- Los refrescos que siguen a un despertar no mostraron en el log si tuvieron éxito: el log registra el inicio de cada petición, no su resultado.

### Con partidos en juego (2026-11-29)

Un domingo, con la misma build de Debug y la liga de prueba, y con una grabación de `/matchups` y `scores` cada minuto desde las 11:45 (fuera del repositorio). Al revisarla a las 14:13 llevaba 296 consultas (148 por endpoint), todas con HTTP 200.

| Qué | Resultado | Cómo se comprobó |
|---|---|---|
| Valores de `status` de un partido | `pre_game`, `in_game` (con `metadata.is_in_progress: true`) y `complete` | grabación de `scores` |
| Paso a modo en vivo | La app consultó cada 5 min («día de juego») hasta las 12:06:13 y desde entonces cada 60–64 s; el primer `in_game` se vio en la grabación a las 12:04 | log y grabación |
| Consultas durante los partidos | `scores` y `/matchups` a la vez, con 60–64 s entre rondas y sin huecos de backoff | log |
| Cambios de puntos de mi matchup | La app registró 34 eventos `points changed` entre las 12:06 y las 14:14 (recuento parcial, al revisar la grabación a esa hora; el total de la jornada está en «Frescura medida») | log |
| Marcador, punto que pulsa y «Reducir movimiento» con partidos en juego | «Todo en el notch se ve bien» | humano (reporte general, sin detalle por prueba) |

### Frescura medida (2026-11-29)

Con la misma grabación del domingo se midió cuánto tarda la app en ver un cambio de `points` que ya es visible en la API de Sleeper.

**Método.** La app y el grabador consultan el mismo `/matchups`, pero con fases distintas (cada uno con su propio ciclo de 60 s). Para cada cambio de `points` de mi matchup, la publicación en la API cae entre la última consulta del grabador que vio el valor viejo y la primera que vio el nuevo. Con eso se acotan dos tiempos hasta que la app lo vio:

- **Cota superior:** desde la última consulta del grabador con el valor viejo.
- **Cota inferior:** desde la primera consulta del grabador con el valor nuevo.

**Resultados** (76 cambios comparables, con sondeo de 60 s en la app):

| Retraso de la app desde que el cambio es visible en la API | Mediana | p90 | Máximo |
|---|---|---|---|
| Cota superior | 35 s | 61 s | 64 s |
| Cota inferior | 0 s | 9 s | 15 s |

Ninguno superó los 65 s.

**Qué mide y qué no.** Mide el tiempo desde que el cambio es visible en la API de Sleeper hasta que la app lo ve. **No** mide el retraso entre la jugada real y los datos de Sleeper (haría falta un reloj externo) ni la animación del notch. Por eso los «hasta 2 minutos en el peor caso» siguen siendo teóricos en la parte de Sleeper.

**Por qué la app registró menos cambios que el grabador (78 frente a 83).** Ambas cifras cuentan cambios de `points` de mi matchup en el análisis completo de la grabación, no en la ventana parcial de las 12:06 a las 14:14 de la tabla anterior (34 eventos, recuento hecho a esa hora con la grabación aún en curso), por eso no se contradicen. Con sondeo de 5 min (antes de pasar a en vivo) varios cambios se juntan en una sola detección. De los 78 de la app, 76 son comparables con el grabador; no se anotó por qué los otros 2 no lo son. El tope de unos 64 s equivale a un ciclo de sondeo de 60 s de la app; no incluye la caché de 60 s de `/matchups` en Sleeper ([spike 003](spikes/003-sleeper-live-data.md)), porque se mide desde que el cambio ya es visible en la API. Esa caché es la parte del peor caso teórico de 2 min que aquí no se midió.

**Origen de las cifras.** Salen de la grabación y de los logs de la app del 2026-11-29. El script de análisis **no está versionado**: vive fuera del repositorio porque lee las preferencias de la app y la grabación sin anonimizar. Las cifras no se pueden regenerar desde el repositorio.

## Pendiente de verificar

Sigue sin comprobarse en un equipo real:

- **La frescura del lado de Sleeper:** el retraso entre la jugada real y el momento en que `/matchups` publica el cambio. Hace falta medirlo con una referencia externa; lo medido hasta ahora (ver «Frescura medida») empieza cuando el cambio ya es visible en la API.
- **El camino "Abrir de todos modos"** de *Privacidad y seguridad* en macOS 15 o posterior con una descarga real del release.
- **El borrado de ajustes y caché** (`defaults delete` y `rm`): se comprobó que las rutas existen, pero no se ejecutó el borrado.
