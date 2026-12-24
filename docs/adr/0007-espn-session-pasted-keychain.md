# ADR 0007 · La sesión de ESPN se pega a mano y vive solo en el Llavero
- Status: proposed · Date: 2026-12-23 · Decider: fer

## Context
Las ligas privadas de ESPN, que son casi todas, solo responden a su API sin documentar con dos cookies de la sesión del usuario: `espn_s2` y `SWID`. El principio 1 de `PROJECT.md` (PR #67) permite ese único secreto con condiciones: solo en el Llavero, solo hacia hosts de ESPN, nunca en logs, cachés ni ajustes, y borrado al quitar la liga. La spec 003 pide decidir cómo llega la sesión a la app. El humano eligió pegarla (2026-12-23).

Hay dos fuerzas en contra:
- La app se distribuye **sin firmar**, con firma ad-hoc (ADR 0004). El acceso a un ítem del Llavero va ligado a la firma, así que una versión nueva podría no poder leer el ítem que guardó la anterior. No está medido: lo mide el spike de ESPN.
- La cabecera `Cookie` se pone a mano. Si la petición sigue un redirect a otro host, la cabecera viaja con ella.

## Decision
- **Cómo llega:** el usuario copia `espn_s2` y `SWID` de su navegador, con sesión iniciada en espn.com, y los pega en dos campos del onboarding. La app da instrucciones cortas para Safari y Chrome, y enlaza a una guía con capturas en `docs/`.
- **Validación antes de guardar o enviar nada:** `SWID` debe tener la forma `{GUID}`. `espn_s2` solo acepta caracteres seguros para URL; un espacio, CR, LF, `;` o `,` lo rechaza. Con un valor inválido no se hace ninguna petición.
- **Dónde vive:** un ítem de contraseña genérica en el Llavero, con servicio propio de la app y la cuenta igual al ID de la liga. Accesible solo con el Mac desbloqueado y **solo en este dispositivo**, sin sincronizar con iCloud. El valor nunca pasa por `UserDefaults`, ficheros, logs ni el portapapeles de la app.
- **Cuándo se borra:**
  - al cambiar a una liga de Sleeper;
  - al quitar la liga de ESPN;
  - con «Olvidar sesión de ESPN»;
  - al arrancar, si la configuración guardada no es de ESPN, porque un ítem huérfano de un downgrade no se queda.
- **Si no se puede leer**, por acceso denegado tras una actualización o porque el usuario lo borró: se trata igual que una sesión caducada y se pide otra vez. Ningún reintento en bucle.
- **Cómo viaja:** sesión de `URLSession` efímera, sin almacén de cookies (`httpCookieStorage = nil`, `httpShouldSetCookies = false`). La cabecera `Cookie` se añade solo si el host de la petición está en la lista de hosts de ESPN. Cualquier redirect se **corta antes de seguirlo** (`willPerformHTTPRedirection` → `nil`) si su destino no está en esa lista.
- El acceso al Llavero va detrás de un protocolo con una versión en memoria. Los tests nunca tocan el Llavero real.

## Alternatives
- **Iniciar sesión en ESPN dentro de la app (`WKWebView`) y leer las cookies:** la experiencia es mejor. Pero metería el login de Disney/ESPN dentro de la app, que puede bloquear vistas web embebidas o cambiar sin aviso, y haría pasar la contraseña del usuario por una vista de la app aunque no la guardemos. Se descarta para v0.3.0. Se puede añadir después sin cambiar el almacenamiento.
- **Guardar la sesión en `UserDefaults` o en un fichero:** el principio 1 lo prohíbe.
- **Leer las cookies del navegador del usuario:** el sandbox no lo permite y sería invasivo.
- **Un servidor propio que guarde o renueve la sesión:** el principio 1 lo prohíbe (sin backend).

## Consequences
- **Lo fácil:** no hay dependencias nuevas ni entitlements nuevos, porque el Llavero propio de la app funciona con el sandbox. Se mide en el spike. Borrar la sesión es un paso.
- **Lo difícil:**
  - La primera conexión pide pasos técnicos al usuario, y se repiten cuando la sesión caduca. Cada cuánto caduca no está medido.
  - Si el spike confirma que una versión nueva no puede leer el ítem de la anterior, **cada actualización obliga a pegar la sesión otra vez**. Firmar y notarizar lo arreglaría, pero sigue fuera de alcance (ADR 0004).
- **Cómo revertirlo:** quitar ESPN o pasar al login dentro de la app no cambia el formato guardado, que es un ítem por liga. Para borrar a mano los ítems de una versión anterior, el runbook explicará cómo hacerlo con *Acceso a Llaveros* o `security delete-generic-password`.
