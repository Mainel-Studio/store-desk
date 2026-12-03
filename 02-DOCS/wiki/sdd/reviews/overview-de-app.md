---
type: review
slug: overview-de-app
branch: overview-de-app
date: 2026-12-03
---

# Review — Overview de la app

23 hallazgos únicos en dos rondas: 0 bloqueantes, 8 should-fix (corregidos), 15 nits (11 corregidos, 4 intencionales).

- **Tier**: 2 (`rsc risk --base main`: lecturas de App Store Connect y Google Play en `asc_client`/`play_client`).
- **Panel**: tres refutadores en paralelo y con contexto limpio (correctness, security, tests) sobre la rama entera (fc78e90..daa50f5) contra la [spec](../specs/overview-de-app.md); ronda 2 sobre los arreglos (208fa43..2e4c5df).
- **Rondas**: 2 de 3. `rsc review ledger panel` registrado sobre 593923b.
- **Mutantes**: el refutador de tests ejecutó unos 140 mutantes en una copia aislada; cada test nuevo se comprobó después contra su mutante (todos mueren).
- **Veredicto**: APPROVE WITH NITS en las tres lentes de la ronda 2. Fusionar en main sigue esperando la aprobación humana (tier 2, Q11).

## Hallazgos

| Id | Sev. | Lente | Hallazgo | Resultado |
| --- | --- | --- | --- | --- |
| C-F1 | should-fix | correctness | Tras separar o unir apps, el Resumen en memoria seguía con la foto anterior hasta el siguiente refresco. | **fixed** 392e8c0: el proveedor sigue la foto guardada (`ref.listen`) |
| C-F2 | nit | correctness | Un lanzamiento `halted` en producción cuenta como no publicada. | **intentional**: la versión anterior completada sigue en la pista y cuenta; un primer lanzamiento parado no está disponible |
| C-F3 | nit | correctness | Fotos de apps que ya no existen seguían en `store_desk.json`. | **fixed** 392e8c0: se descartan al cargar, sin aviso |
| SEC-1 | nit | security | ZIP/gzip se descomprimen sin límite de tamaño. | **intentional**: origen Google/Apple, host fijo y TLS |
| SEC-2 | nit | security | Paginado y cuerpos sin límite. | **intentional**: mismo motivo; el token repetido ya se rechaza |
| SEC-3 | nit | security | Mensajes de error largos (p. ej. HTML de un proxy) se guardaban enteros en la foto. | **fixed** 392e8c0 y 593923b: recorte a 300 caracteres sin partir caracteres |
| F-S1 | should-fix | tests | `READY_FOR_DISTRIBUTION` = publicada sin test. | **fixed** 2e4c5df |
| F-V3 | should-fix | tests | El proveedor podía no pasar la foto anterior (CA-10) sin que fallara nada. | **fixed** 2e4c5df |
| F-V9 | should-fix | tests | La espera al llavero no estaba probada. | **fixed** 2e4c5df |
| F-S5 | should-fix | tests | Apple con 0 valoraciones sin test. | **fixed** 2e4c5df |
| F-S13 | should-fix | tests | Con los dos ficheros de instalaciones no se fijaba cuál se usa (riesgo 1 del plan). | **fixed** 2e4c5df |
| F-G12 | should-fix | tests | La hora local de «Actualizado» no se comprobaba. | **fixed** 2e4c5df (se salta bajo UTC y lo dice) |
| F-S2, F-S4 | nit | tests | `inProgress` publicada y 401 = sin permiso sin test. | **fixed** 2e4c5df |
| C1 | nit | correctness | Un refresco empezado antes de separar la app pisaba la foto separada. | **fixed** 593923b: se tira si cambiaron las tiendas de la app |
| C2 | nit | correctness | `ref.listen` tras el `await` sin comprobar que el proveedor sigue vivo. | **fixed** 593923b |
| C3 | nit | correctness | El recorte podía partir un emoji. | **fixed** 593923b |
| SEC-R2-1 | nit | security | El recorte limita, no oculta. | **intentional**: ningún mensaje lleva credenciales (comprobado por el refutador) |
| R2-T1 | should-fix | tests | El test del recorte era flojo y no cubría errores que no son de la tienda. | **fixed** 593923b |
| R2-T2..T5 | nit | tests | Foto que desaparece, motivo del salto bajo UTC, completer compartido, descarte silencioso. | **fixed** 593923b |

Nits de tests de la ronda 1 que quedan sin test (comportamiento correcto, solo sin fijar): `fx == 0`, coma decimal en la puntuación de Google, carpetas dentro del ZIP, filtros `.zip`/`.csv`, precio vacío en una fila de Apple, vendedor o bucket vacíos (`''`) en un JSON editado a mano.

## Fuera de esta revisión

- Prueba manual contra las cuentas reales: no ejecutada (necesita a Manel; solo lectura).
- Los tests de proveedor y página usan un refresco falso; servicio y clientes se prueban aparte.
