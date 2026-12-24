# ADR 0008 · ESPN como target `ESPNKit`, un `ScoreSource` común y ajustes por plataforma
- Status: proposed · Date: 2026-12-23 · Decider: fer

## Context
Toda la lógica sin UI vive en el paquete local `Packages/SleeperKit` (ADR 0001). El poller (`MatchupPoller`) mezcla dos cosas:
- **cuándo consultar:** modos en vivo, día de juego y sin partidos, backoff y pausa (ADR 0003);
- **qué consultar:** las llamadas de Sleeper y `MatchupResolver`.

Su `init` recibe `any SleeperAPI` y lo usan los tests actuales, que no se pueden editar (AGENTS §4.2). `MatchupSnapshot` ya es neutral respecto a la plataforma, y lo consumen la presentación y los avisos de puntos (ADR 0005).

Los ajustes (`SettingsStore`) guardan `sleeperUserId`, `sleeperUsername`, `leagueId` y `settingsVersion = 1`. `isConfigured` exige la versión 1 y un `userId` de Sleeper. Cualquier otra versión manda al onboarding. La v0.2.0 ya está publicada con ese formato.

## Decision
- **Un target nuevo `ESPNKit`, y sus mocks `ESPNKitMocks`, dentro de `Packages/SleeperKit`.** Depende de `SleeperKit` para los tipos neutrales. El paquete no se renombra en v0.3.0. El `Verify` y el comando de cobertura de `PROJECT.md` (`swift test --package-path Packages/SleeperKit`) cubren el target nuevo sin cambios.
- **Un protocolo `ScoreSource` en `SleeperKit`** que responde a «dame el marcador de este ciclo». El poller se queda con el «cuándo» y la fuente con el «qué». El `init` actual de `MatchupPoller` se conserva y por dentro construye la fuente de Sleeper. Un `init` nuevo recibe cualquier `ScoreSource`. Los tests actuales del poller no se tocan y tienen que seguir pasando.
- **Dos resultados nuevos que detienen el poller** en vez de aplicar backoff: *sesión rechazada* y *respuesta que no se entiende* (la API cambió). El poller publica el estado y no vuelve a consultar hasta que la app lo reanude, con una sesión renovada o un cambio de liga. Sleeper no produce ninguno de los dos, así que su comportamiento no cambia.
- **Ajustes por plataforma, solo ampliando el esquema:**
  - Clave nueva `platform` (`sleeper` | `espn`). Si no está, vale `sleeper`.
  - Claves propias de ESPN: `espnLeagueId`, `espnTeamId` y `espnSeason`. Nunca se reutiliza `leagueId`.
  - Una configuración de **Sleeper** se sigue escribiendo con `settingsVersion = 1`, así que la v0.2.0 la sigue leyendo si alguien baja de versión. Una de **ESPN** se escribe con `settingsVersion = 2`, y la v0.2.0 la ignora y muestra el onboarding.
  - La v0.3.0 acepta las versiones 1 y 2. `isConfigured` se evalúa por plataforma.
  - Las claves de Sleeper no se borran al pasar a ESPN ni al revés.
- **La sesión de ESPN no está en los ajustes:** vive en el Llavero (ADR 0007).

## Alternatives
- **Un paquete separado `Packages/ESPNKit`:** el aislamiento es más limpio, pero exige otro `Package.swift`, cambiar el `Verify` y la cobertura de `PROJECT.md`, y añadir dependencias entre paquetes locales en `project.yml`. No compensa en v0.3.0.
- **Meter ESPN dentro del target `SleeperKit`:** mezcla dos APIs en un target cuyo nombre dice Sleeper, y no protege la frontera entre los dos clientes.
- **Renombrar el paquete a `FantasyKit`:** toca todos los imports, el `project.yml`, el `Verify` y la documentación. Es caro y no aporta nada a la función. Se puede hacer más adelante como refactor propio.
- **Un poller propio para ESPN:** duplicaría los modos, el backoff, la pausa al dormir y sus tests.
- **Migrar todos los ajustes a la versión 2:** rompería el downgrade a v0.2.0 de los usuarios de Sleeper sin ninguna ganancia.

## Consequences
- **Lo fácil:**
  - La presentación, los avisos y el menú no saben de qué plataforma viene el marcador.
  - Una tercera plataforma sería otra `ScoreSource` más.
  - Bajar a v0.2.0 es seguro: Sleeper sigue funcionando y una configuración de ESPN pasa por el onboarding.
- **Lo difícil:**
  - El nombre `SleeperKit` ya no describe el paquete.
  - El poller tiene dos `init` hasta que se retire el antiguo, y eso pide una tarea propia que cambie los tests a la vez.
  - `isConfigured` y el onboarding tienen que contemplar las dos plataformas.
- **Cómo revertirlo:** quitar el target `ESPNKit` y la fuente de ESPN deja el poller con el comportamiento de hoy. Las claves `platform` y `espn*` sobrantes no molestan a ninguna versión.
