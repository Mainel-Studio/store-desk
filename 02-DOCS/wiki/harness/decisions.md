# Harness decisions

- Accepted plan `4477742265314ea2f61cd6db00aeee1c492254140172b8d0422c10ac85a09db1`.
- Project kind: software.
- SDD: selected.
- 2026-12-03 — En un panel tier 2, el refuter de tests prueba sus mutantes en una copia aislada, nunca en el árbol compartido (en T006/T007 cambió el código mientras otro revisor lo leía).
- 2026-12-03 — Cada test pedido por una revisión se da por bueno solo si su mutante falla; en overview-de-app un test de «misma app» pasaba con el arreglo quitado porque la primera elección iba por otro camino.
