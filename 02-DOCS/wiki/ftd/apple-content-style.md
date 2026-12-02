---
author: Manel Fernandez
branch: ui-apple-content
status: in-review
---

# Apple-style main content

Intent: The sidebar already looks like macOS. The main content still used stock Material controls (floating-label fields, Android switch and slider, flat list tiles, outlined buttons). Bring the content in line with the sidebar: a macOS / System Settings look.

Scope: Theme control styles, shared layout components, and the main screens (Apps, app header, Precios, Historial, Ajustes › General, Ajustes › Cuentas). Dialogs inherit the new theme but keep their layout.

- [x] Theme: white text fields with hairline border and soft focus ring, grey-fill secondary buttons, compact 32 px buttons, rounded checkboxes, thin slider with white knob, pill segmented control, quiet chips, rounded menus, floating snack bars, no ripple.
- [x] Components in `desk_layout.dart`: `DeskPageHeader`, `DeskGroup` (inset group with hairlines), `DeskRow` (title + caption + trailing control), `DeskField`, `DeskSwitch` (native Cupertino switch), `DeskSelect` (pop-up button), `DeskStatusLabel`.
- [x] Ajustes › General as grouped rows: pop-up buttons for appearance and language, switches on the right, data editors as groups.
- [x] Ajustes › Cuentas: each store is a group (store header with connection status, fields as rows), actions under the group.
- [x] Apps list and Historial as inset groups.
- [x] Precios: disclosure chevrons and rounded selection in the product list, grey cards, inline factor controls, pop-up button and switch, Simular/Aplicar next to the table title, table in a rounded container.

Evidence (source_state ui-apple-content, dirty, 2026-12-02):

- Tests: PASS — `flutter test`, 516 passed. Smoke test now taps the visible "Nueva app" button (it was an icon with a tooltip).
- Analysis: PASS — `dart analyze --fatal-infos lib test` clean, `dart format` no changes.
- Build: PASS — `flutter build macos --debug` built `Store Desk.app`. Not clicked through in the running app.
- Goldens: regenerated and reviewed by eye (pricing light, dark, narrow light, settings light).
- Security: NO-APLICA — visual change only.
- New dependency: `cupertino_ui` (already a transitive dependency of `material_ui`), for the native switch.

Rollback: `git revert` of the commit; no data format changed.

Next step: Try it in the running app; then decide whether the dialogs (new discount, import, app editor) should get the same label-above-field treatment.
