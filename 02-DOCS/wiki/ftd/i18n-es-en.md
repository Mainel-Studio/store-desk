---
author: Manel Fernandez
branch: main
status: in-progress
---

# Internationalisation: Spanish and English

## Intent

The app was Spanish-only, with a handful of strings in a hand-made `DeskStrings` class.
Make every UI text translatable and ship Spanish and English, with a language choice in Ajustes.

## Scope

In:
- Flutter `gen-l10n` with ARB files in `lib/l10n/` (`app_es.arb` is the template, `app_en.arb` the translation). Generated `app_localizations*.dart` are committed and excluded from analysis.
- Every user-visible string in `lib/src/` (shell, apps, accounts, pricing, discounts, history, settings, product kind labels).
- Country and region names in English (`lib/src/l10n_places.dart`); the core catalogue keeps the Spanish ones for the CLI and MCP.
- `LocalData.language` (system / es / en), persisted as `language`. «System» follows macOS and falls back to English for other languages.
- Language selector in Ajustes › General, next to Apariencia. Language names are shown in their own language («Español», «English»).
- `DeskStrings` removed; one mechanism only (`context.l10n`).

Out (explicitly):
- Messages produced inside `packages/store_desk_core`: API errors, domain reasons (`unsupportedReason`, `notRemovableReason`, product list issues), the apply progress log. They stay in Spanish in both languages.
- Native macOS menu (`MainMenu.xib`) — already English, system-driven.
- Input parsing (fields accept both `.` and `,`, unchanged), and the plain numbers in the price table (PPP, factor, ≈ US$) that already used a dot.
- The «Sin nombre» / «Unnamed» name given to an app saved with a blank name is data: it is stored in the language active at that moment.

## Checklist

- [x] Infra: `flutter_localizations`, `intl`, `l10n.yaml`, `generate: true` → `flutter gen-l10n` produces `AppLocalizations`.
- [x] `LocalData.language` in core, round-trips through JSON → `test/l10n_test.dart` «language decodes legacy settings…».
- [x] `MaterialApp` uses the chosen locale → tests «System follows macOS in es_ES / en_GB / fr_FR», «an explicit choice wins over macOS».
- [x] All strings moved to ARB (≈330 keys) → grep finds no Spanish literals left in `lib/src` except «Español»; `dart analyze --fatal-infos` clean.
- [x] ES/EN parity → test «English and Spanish have the same keys and placeholders».
- [x] Tests pinned to Spanish keep passing (`test/flutter_test_config.dart`) → `flutter test` green.
- [x] Language selector in Ajustes → test «choosing English in Settings applies at once and persists».
- [x] Build → `flutter build macos`.
- [x] Review fixes: money follows the language (`money()` in `lib/src/l10n.dart`: `1,234.50 EUR` in English); discount days spell the month in English (`1 Dec 2026`, not `01/12/2026`); on-screen status messages in Ajustes and Cuentas are re-translated when the language changes; no `context.l10n` from `initState` in the discount dialog; «1 territorio · 1 cambia» → tests «money follows the UI language», «regions summary agrees in number», «a message on screen follows a language change».

## Evidence (2026-12-01, main @ ae813ea + uncommitted)

- Tests: PASS — `flutter test`, 499 passed (11 new in `test/l10n_test.dart`). One expectation updated on purpose: the import dialog now says «Google Play: 1 app.» (was «1 apps.»). Golden `settings-light.png` regenerated: the only diff is the new language dropdown (checked on the diff image).
- `packages/store_desk_tools`: `dart test`, 11 passed (CLI and MCP still read the catalogue with the new field).
- Analysis: `dart analyze --fatal-infos` — no issues. `dart format` applied.
- Build: `flutter build macos` — built `Store Desk.app`.
- Visual: pricing and settings rendered in English in a temporary golden (deleted afterwards); found and fixed «2 change» → «2 changing».
- `rsc risk` on this change's files: tier 1 (the tier 2 on the whole tree comes from harness files already modified before this work). One fresh-context reviewer (flutter-reviewer): no high or critical findings. Two medium (money separators, dd/mm dates in English) and four low fixed as listed above; the one about the generated English file being out of sync was checked and was already fine (the reviewer read a stale copy); «Unnamed» stored as data accepted.
- Build after the fixes: `flutter build macos` — built again.

### Verify before commit (per-task mode, fresh run after the last edit)

- Tests: PASS — `.claude/skills/flutter/scripts/verify.sh`: `dart format` check, `dart analyze --fatal-infos`, `flutter test --coverage` 499 passed, «all checks passed». `packages/store_desk_tools` `dart test`: 11 passed.
- Build: PASS — `flutter build macos`.
- Security: PASS (self-review) — no new network, file or process access; the new helpers only format text. Dependencies: `flutter_localizations` (SDK) and `intl` were already locked as transitive at the same versions; they only become direct.
- Traceability: every new behaviour maps to a checklist line above (language setting, locale resolution, selector, strings, country names, money/date formats, stale messages).
- **SUSTITUIDA** — coverage: `flutter test --coverage` runs without a threshold; a report, not a gate. It cannot detect coverage falling.
- **NO-APLICA** — codegen check: `build_runner` is not a dependency (gen-l10n output is checked by analysis and tests).

## Next

Commit. Follow-up: translate the messages generated in `store_desk_core` (needs codes instead of Spanish strings, shared with CLI/MCP).
