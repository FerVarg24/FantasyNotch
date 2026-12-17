# STATE

Phase: execution
Updated: 1797475581
AVAILABLE: -
CLAIMED: -
BLOCKED: -
REVIEW: FN-029 
INTEGRATED: (33; last 12) ... FN-022 FN-023 FN-024 FN-025 FN-026 FN-027 FN-028 FN-030 FN-031 FN-032 FN-033 FN-034 
CANCELLED: -

Claims (first 24; status --task ID shows detail):
FN-029 | REVIEW | fervarg24-1 | until 1797561649

Blockers: BLOCKED tasks; use status --task ID --summary.
Current decisions (last 5):
- 1797445216 | FN-027 | Arreglo de foco becomesKeyOnlyIfNeeded en move() y hover (corrige tambien FN-009); guarda de puntero quieto; tope 140 pt con frame(width:) | Why: foco medid
- 1797446085 | FN-034 | El foco de A se anota como medido en PR #58 con conductor desechable; la lista pide repetirlo con la app real y con B | Why: FN-027 ya midio parte; no repet
- 1797447781 | FN-033 | Pildora como expanded con pillAlert aparte; expansion por aviso no dispara onPresentationChange; generacion de pildora contra la carrera del nil diferido; B
- 1797473601 | FN-028 | El presentador posee detector+cola; ingiere siempre; show() vuelve cuando la tarjeta es visible | Why: ajustes por evento/tarjeta; sin saltar snapshots no h
- 1797475249 | FN-029 | alerts es solo Debug y el runbook lo dice; sin captura, anotada como pendiente del humano | Why: los hechos salen del codigo y de PR 58/60/62, no de memoria

Global next step: available P0; else review PRs, tests, demo, rehearsal.
Why: bounded snapshot to resume without rereading history.
