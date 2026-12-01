---
author: Manel Fernandez
branch: ui-macos-style
status: done
merged: 2026-12-01
merged_by: Manel Fernandez
---

# macOS desk style

Intent: Make Store Desk look and feel like a native macOS workspace, closer to App Store tooling such as the reference screenshot (graphite sidebar, app switcher, system blue accent, sectioned content).

Scope: Theme tokens, the app shell sidebar and the app header. Feature screens keep their layout and inherit the new theme.

- [x] Replace the slate and indigo palette with neutral graphite surfaces and the macOS system blue accent, in light and dark.
- [x] Sidebar as a source list: app switcher card on top, outlined destinations with tinted selection, store connection status at the bottom.
- [x] App header with app monogram, large title and store identifiers.
- [x] Flutter analysis clean, tests green, goldens regenerated and reviewed in both themes.
- [x] Round 2: under the app switcher, the sidebar lists the open app's options (today Precios); with no app open it shows Apps. Historial and Ajustes follow.
- [x] Round 3: Ajustes leaves the rail list and sits at the sidebar foot, under the connection status.
- [x] Round 3: the native menu item Store Desk › Settings… (⌘,) opens Ajustes through the `store_desk/menu` channel.
- [x] Round 2: Cuentas moves into Ajustes as a tab next to General. The missing-keys dot moves to Ajustes and to the Cuentas tab. The sidebar connection status opens Ajustes.

Evidence (source_state 21302f8, dirty — measured on this change before commit, 2026-12-01):

- Tests: PASS — `flutter test`, 446 passed. New test "el selector de la barra lateral abre una app y vuelve a todas" covers the app switcher and the connection status. The contrast test gained four pairs (secondary text on sidebar, text on selection, primary on background and on selection) and passes in both themes. The "Precios" test now finds a `ChoiceChip`.
- Build: SUSTITUIDA — `dart analyze --fatal-infos` clean and `dart format` 0 changed (Flutter `verify.sh`). No `flutter build macos` ran, so native packaging or runner errors were not looked for.
- Security: NO-APLICA — visual change only; no input, authorisation, secrets or store calls touched.
- Traceability: every new behaviour maps to a checklist item above. Pricing goldens regenerated and reviewed by eye at 1440 × 900 light and dark and at 800 × 632.
- Known limit: at 130 % text scale in the narrow window, "Google Play" truncates in the sidebar footer.

Round 2 evidence (source_state 3193b05, dirty, 2026-12-01):

- Tests: PASS — `flutter test`, 447 passed. The navigation test now checks that the sidebar shows Apps without an app and Precios with one, that Cuentas is not a sidebar item, and that Ajustes opens on Cuentas and switches to General. New test: the sidebar connection status opens Ajustes › Cuentas and Precios brings the app back.
- Build: SUSTITUIDA — `dart analyze --fatal-infos` clean and `dart format` 0 changed. No `flutter build macos` ran.
- Security: NO-APLICA — navigation and layout only.
- Traceability: each new behaviour maps to a round 2 item. Goldens regenerated; pricing dark and settings light reviewed by eye.
- Copy: hints that pointed to «Cuentas» now say «Ajustes › Cuentas».

Round 3 evidence (source_state 57c4415, dirty, 2026-12-01):

- Tests: PASS — `flutter test`, 449 passed. New tests: Ajustes sits below the connection status and is not a rail destination (rail has 2 items, selection null on Ajustes); a simulated `openSettings` message on `store_desk/menu` opens Ajustes. Mutation check: with the handler disabled the menu test fails; restored, it passes.
- Build: PASS — `flutter build macos --debug` built `Store Desk.app`; the compiled `MainMenu.nib` contains `Settings` and `openSettings:`. The menu was not clicked in a running app.
- Security: NO-APLICA — navigation and a one-way menu command, no data.
- Native menu: the whole menu bar stays native (Edit menu, copy and paste untouched); only the unwired "Preferences…" item became "Settings…" with an action.

Rollback: `git revert` of the commits; no data or settings format changed.

Next step: Try it in the running app and decide whether feature screens should adopt `DeskSection` blocks.

## Next
Fusionado en main el 2026-12-01 (0ffa1ba).
