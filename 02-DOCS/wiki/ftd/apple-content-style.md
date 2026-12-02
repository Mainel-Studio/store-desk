---
author: Manel Fernandez
branch: ui-apple-content
status: done
merged: 2026-12-02
merged_by: Manel Fernandez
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

## Round 2 (2026-12-02)

- [x] Dialogs: labels above fields (`DeskField`), date fields as picker fields, pop-up buttons instead of Material dropdowns, lists and the discount preview inside rounded boxes (`DeskListBox`). Covers new/edit app, new discount, fetch apps, merge apps and icon choice.
- [x] Ajustes in sections: a side column like the Precios product list, with General first and Cuentas second; the content shows the section name as its title. The segmented control is gone. Ajustes still opens on Cuentas, and the missing-keys dot moves to the Cuentas item.
- [x] Dialog body text uses Inter and the dialog shadow is softer.

Round 2 evidence (source_state ui-apple-content, dirty, 2026-12-02):

- Tests: PASS — `flutter test`, 516 passed. The smoke test finds the app editor fields through their `DeskField` label.
- Analysis: PASS — `dart analyze --fatal-infos lib test` clean, `dart format` no changes.
- Build: PASS — `flutter build macos --debug`.
- Goldens: settings-light and pricing-confirmation regenerated and reviewed by eye. Goldens draw dialog shadows as a solid grey ring; the running app draws them soft.
- General settings now scroll in a `SingleChildScrollView` (not lazy), so every row is built.

Pre-commit gate (source_state 4b2d94e + working tree, dirty, 2026-12-02): `.claude/skills/flutter/scripts/verify.sh` → PASS (dart format 0 changed, `dart analyze --fatal-infos` no issues, `flutter test --coverage` 516 passed). The first run failed only because `packages/store_desk_tools` had no `pub get` in this worktree; after `dart pub get` it passed.
- SUSTITUIDA — coverage: `flutter test --coverage` runs with no threshold (a report, not a gate); it cannot detect coverage falling.
- Note — analysis of `packages/store_desk_core` warns that `package:flutter_lints/flutter.yaml` does not resolve there, so the lint set may not apply to that package. Not touched by this change.

Approval: Manel tried both rounds in the running app and accepted the restyle on 2026-12-02.

Rollback: `git revert` of the commit; no data format changed.

Next step: Try round 2 in the running app (Ajustes sections and the dialogs), then commit the branch.

After this branch closes: start an ASDD spec for named, versioned price-level and exchange-rate tables (default table in Ajustes, per-app choice, selector in Precios, table and version recorded in the history). Agreed with Manel on 2026-12-02.

## Next
Fusionado en main el 2026-12-02 (3cbed88).
