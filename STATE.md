# STATE

Phase: execution
Updated: 1797474871
AVAILABLE: FN-029 
CLAIMED: -
BLOCKED: -
REVIEW: FN-028 FN-031 
INTEGRATED: (31; last 12) ... FN-020 FN-021 FN-022 FN-023 FN-024 FN-025 FN-026 FN-027 FN-030 FN-032 FN-033 FN-034 
CANCELLED: -

Claims (first 24; status --task ID shows detail):
FN-028 | REVIEW | fervarg24-2 | until 1797561218
FN-031 | REVIEW | fervarg24-2 | until 1797536130

Blockers: BLOCKED tasks; use status --task ID --summary.
Current decisions (last 5):
- 1796524402 | deadline lease/FN-027/1796278050 | REQUIRES_RECOVERY | Claim kept; read the summary and use release --expired --read-summary. No work is deleted.
- 1797445216 | FN-027 | Arreglo de foco becomesKeyOnlyIfNeeded en move() y hover (corrige tambien FN-009); guarda de puntero quieto; tope 140 pt con frame(width:) | Why: foco medid
- 1797446085 | FN-034 | El foco de A se anota como medido en PR #58 con conductor desechable; la lista pide repetirlo con la app real y con B | Why: FN-027 ya midio parte; no repet
- 1797447781 | FN-033 | Pildora como expanded con pillAlert aparte; expansion por aviso no dispara onPresentationChange; generacion de pildora contra la carrera del nil diferido; B
- 1797473601 | FN-028 | El presentador posee detector+cola; ingiere siempre; show() vuelve cuando la tarjeta es visible | Why: ajustes por evento/tarjeta; sin saltar snapshots no h

Global next step: available P0; else review PRs, tests, demo, rehearsal.
Why: bounded snapshot to resume without rereading history.
