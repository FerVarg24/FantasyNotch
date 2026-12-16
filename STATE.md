# STATE

Phase: execution
Updated: 1797449573
AVAILABLE: FN-028 FN-029 
CLAIMED: -
BLOCKED: -
REVIEW: FN-031 FN-033 FN-034 
INTEGRATED: (29; last 12) ... FN-018 FN-019 FN-020 FN-021 FN-022 FN-023 FN-024 FN-025 FN-026 FN-027 FN-030 FN-032 
CANCELLED: -

Claims (first 24; status --task ID shows detail):
FN-031 | REVIEW | fervarg24-2 | until 1797535753
FN-033 | REVIEW | fervarg24-2 | until 1797534181
FN-034 | REVIEW | fervarg24-1 | until 1797534525

Blockers: BLOCKED tasks; use status --task ID --summary.
Current decisions (last 5):
- 1796262216 | FN-032 | Valor desconocido o de otro tipo cae a zones; Picker con @AppStorage(AlertForm) sin tocar FantasyNotchApp | Why: ADR 0006: nunca caer a pill ni apagado
- 1796524402 | deadline lease/FN-027/1796278050 | REQUIRES_RECOVERY | Claim kept; read the summary and use release --expired --read-summary. No work is deleted.
- 1797445216 | FN-027 | Arreglo de foco becomesKeyOnlyIfNeeded en move() y hover (corrige tambien FN-009); guarda de puntero quieto; tope 140 pt con frame(width:) | Why: foco medid
- 1797446085 | FN-034 | El foco de A se anota como medido en PR #58 con conductor desechable; la lista pide repetirlo con la app real y con B | Why: FN-027 ya midio parte; no repet
- 1797447781 | FN-033 | Pildora como expanded con pillAlert aparte; expansion por aviso no dispara onPresentationChange; generacion de pildora contra la carrera del nil diferido; B

Global next step: available P0; else review PRs, tests, demo, rehearsal.
Why: bounded snapshot to resume without rereading history.
