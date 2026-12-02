---
author: Manel Fernandez
branch: main
status: done
---

# «Tablas» pasa a llamarse «PPP»

Intent: Manel prefiere no llamar «Tablas» a las tablas de índices y tipos de cambio. Se eligió «PPP» (paridad de poder de compra): «Precios» ya es la página de precios y «tabla de precios» es la tabla por región.

Scope: solo textos (es/en). Ni claves de l10n ni código ni datos guardados cambian.

## Checklist

- [x] Sección de Ajustes, botón «Nueva PPP», nombre por defecto «PPP nueva», selector de Precios «PPP», historial «PPP: nombre · vN», error al guardar y aviso al borrar. Evidencia: `lib/l10n/app_es.arb`, `app_en.arb`.
- [x] Los avisos de tipo de cambio que decían «tabla» o «Ajustes» ahora dicen «PPP» (`useStoreFxHelp`, `fallbackFxBanner`).
- [x] Tests y capturas actualizados; gate verde (analyze sin avisos, 561 tests). Captura `settings-tables-light` revisada.

- [x] La columna de la tabla de precios en español pasa de «PPA» a «PPP», como en inglés y en el selector (`colPpp`). Evidencia: captura `pricing-light` revisada; gate verde (561 tests).

Next: ninguno.
