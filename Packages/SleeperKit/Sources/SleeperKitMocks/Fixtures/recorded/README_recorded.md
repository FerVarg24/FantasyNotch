# Fixtures grabados de /matchups

Respuestas **reales y consecutivas** de `GET /v1/league/{id}/matchups/{week}` de la API pública de Sleeper, grabadas el **domingo 2026-11-29** (semana 12 de la temporada 2026) con la liga de prueba del autor, mientras se jugaban los partidos. Son la base de las pruebas del detector de avisos de puntos (`docs/specs/002-scoring-alerts`, FN-024).

## Origen

- **Real, sin transformar.** Cada `matchups_rec_NNNN.json` es una copia byte a byte de la respuesta que recibió el grabador.
- **Cómo se grabó.** Un script del autor, **fuera del repositorio** (lee el ID de la liga de las preferencias de la app y guarda las respuestas sin anonimizar), consultó `/matchups` y `scores` cada 60 s de 11:45 a 00:30 y guardó una respuesta solo cuando su cuerpo cambió. La grabación completa no se versiona: pesa unos 50 MB y lleva el ID de la liga en el nombre de la consulta.
- **Sin datos personales.** El cuerpo de `/matchups` solo trae `roster_id`, `matchup_id`, IDs públicos de jugadores de la NFL y puntos: no incluye el ID de la liga ni claves de usuario. `RecordedFixturesTests` lo vigila: solo se admiten las claves del contrato de `Matchup` y ningún número de 12 dígitos o más.

## Qué hay

| Archivo | Qué es |
|---|---|
| `matchups_rec_0001` a `0011` | Secuencia **`live`**: una línea base y 10 pasos consecutivos, de 13:18:43 a 13:49:50 (hora local, UTC−6) |
| `matchups_rec_0012` y `0013` | Secuencia **`gap`**: dos respuestas guardadas consecutivas separadas por unos 58 min (de 18:30 a 19:28) |
| `matchups_rec_manifest.json` | Los roster IDs de «mi equipo» (`mine`) y su rival (`rival`) y, por secuencia, el orden y los segundos `t` desde el primer archivo de esa secuencia |
| `scores_rec_live.json` | Muestra real de `scores` de las 13:18:43 con 6 partidos en juego (`status: "in_game"`, `metadata.is_in_progress: true`), 5 `pre_game` y 5 `complete` |

Los nombres son únicos porque `.process("Fixtures")` aplana los directorios dentro del bundle. Por eso este documento se llama `README_recorded.md` y no `README.md`: ya existe `Fixtures/README.md` y SwiftPM rechaza dos recursos con el mismo nombre.

## Cómo se eligieron

- Entre las 284 respuestas guardadas, 77 cambian algún titular de mi matchup (22 con un titular mío, 58 con uno del rival; un paso puede tener ambos). Hay 3 pasos con varios jugadores a la vez y 14 con diferencias negativas.
- La secuencia `live` es la ventana de 10 pasos consecutivos que reúne las cuatro situaciones que necesita el detector: un titular mío, uno del rival, varios jugadores en un mismo paso (el último, con +14,5 y −3,0 del rival a la vez) y diferencias negativas.
- **«Consecutivas» quiere decir consecutivas entre las que cambian ese matchup.** Se omitieron las respuestas guardadas que solo cambiaban otros matchups o la banca: no alteran los titulares de este matchup. Los segundos reales entre archivos están en `t` (hasta 9 minutos).
- **La secuencia `gap` es un caso real de la regla de los 10 minutos.** El Mac del autor durmió con la tapa cerrada de 18:35 a 18:55 y, como el grabador guarda solo lo que cambia, el cuerpo tampoco cambió entre las 18:55 y las 19:28. El par queda separado por unos 58 min, no solo por el sueño.

## Lo que no cubren

- **Ningún cambio de alineación.** En toda la grabación no entra ni sale ningún titular de este matchup; esa regla del detector se prueba con datos sintéticos.
- **`scores_rec_live.json` no pasa por el filtro de identificadores largos** de `RecordedFixturesTests`. Es un feed público de la NFL cuya consulta no lleva ningún dato del usuario, y trae a propósito números largos de otros proveedores (en esta muestra, 97 de 13 dígitos —marcas de tiempo en milisegundos—, 2 de 14 y 144 de 19), así que el filtro daría falsos positivos. Lo único que se comprueba de él es que decodifica y que contiene partidos `in_game`.
- Un solo matchup, de una sola liga y de una sola semana.
- Los valores de `t` son segundos relativos al primer archivo de cada secuencia, no marcas de tiempo absolutas.
