---
author: Manel Fernandez
branch: main
status: done
---

# Ajustes abre en General

Intent: al ir a Ajustes se selecciona la primera sección, General, no Cuentas (como Ajustes del Sistema de macOS).

Scope: sección inicial de Ajustes. El estado de conexión de las tiendas (pie de la barra lateral) sigue llevando a Cuentas, que es lo que se busca al pulsarlo. Dentro de una sesión, Ajustes recuerda la última sección elegida (no se reinicia a General en cada visita).

## Checklist

- [x] `SettingsPage` empieza en General; un contador `accountsRequest` lo lleva a Cuentas cuando se pulsa el estado de conexión (`lib/src/features/settings/settings_page.dart`, `lib/src/app.dart`).
- [x] Tests: «Ajustes está al pie…» y el menú de macOS (⌘,) abren en General; nuevo «el estado de conexión de las tiendas abre Ajustes en Cuentas»; smoke y l10n adaptados (`test/features/apps_flow_test.dart`, `test/app_smoke_test.dart`, `test/l10n_test.dart`).
- [x] Gate verde.

Next: ninguno.
