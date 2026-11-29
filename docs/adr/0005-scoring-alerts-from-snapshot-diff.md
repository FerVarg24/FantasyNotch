# ADR 0005 · Los avisos de puntos salen de comparar consultas consecutivas
- Status: proposed · Date: 2026-11-28 · Decider: fer

## Context
La segunda iteración añade avisos cuando un titular suma puntos (`docs/specs/002-scoring-alerts/spec.md`). Hay que decidir **de dónde sale** el dato «quién anotó y cuánto». Restricciones: principio 1 (sin backend ni telemetría), principio 4 (≤ 1 llamada a `/matchups` por minuto y liga) y que `/matchups` es la única fuente oficial y documentada de puntos por jugador. La decisión es cara de revertir porque define el contrato del evento (`ScoringEvent`, con `leagueId` para varias ligas) y lo que la interfaz puede prometer.

## Decision
Un aviso es **la diferencia de `points` de un mismo titular, del mismo lado, entre dos `MatchupSnapshot` consecutivos de la misma liga y semana**, con un umbral de 0.1. Es una función pura en `SleeperKit` (`ScoringEventDetector`), con estado mínimo (el snapshot anterior).

- Sin línea base no hay aviso: arranque, cambio de liga, cambio de semana y huecos de más de 10 minutos toman el snapshot entrante como nueva base.
- Los eventos viven solo en memoria y llevan `leagueId`, semana, lado, jugador, diferencia y hora.
- La interfaz no puede decir *qué* pasó (touchdown, gol de campo): solo cuántos puntos y de quién. Varias jugadas entre dos consultas salen sumadas.

## Alternatives
- **Endpoints de jugada a jugada o de estadísticas** (`stats`, `projections`, `scores` con detalle): no documentados, otro host y más llamadas por minuto; el spike FN-003 los dejó fuera del MVP. Darían «touchdown de 40 yardas», pero rompen el principio 4 y dependen de algo que puede cambiar sin aviso.
- **Recalcular los puntos localmente** a partir de estadísticas: exige reproducir la puntuación de cada liga; descartado en el spike FN-003.
- **Notificaciones del sistema** (`UNUserNotificationCenter`): piden permiso, salen del notch y `PROJECT.md` las deja fuera de alcance.

## Consequences
- Fácil: es determinista y se prueba con datos reales grabados, sin red ni la app. No añade ninguna llamada nueva.
- Difícil: la resolución es la del polling (60 s) y el aviso llega con el retraso del marcador (60–120 s). Las correcciones de estadísticas de Sleeper salen como diferencias negativas.
- Cómo revertirlo: está aislado en `Packages/SleeperKit/Sources/SleeperKit/Alerts/` y detrás del interruptor «Avisos de puntos». Sustituir la fuente por otra (por ejemplo, jugada a jugada) cambia el detector pero no la cola ni las tarjetas, que consumen `ScoringEvent`.
