---
author: Manel Fernandez
branch: claude/eager-kepler-f75ee9
status: done
---

# Internationalisation: messages from the core

## Intent

After [i18n-es-en](i18n-es-en.md) the app UI follows the language setting, but the messages written inside `packages/store_desk_core` stayed in Spanish: discount reasons, product list issues, API errors and the Apply log. Make them follow the app language without changing what the CLI and MCP print.

## Design

- The core describes each message as a `CoreText`: a `CoreCode` (enum, 66 values) plus its arguments (`packages/store_desk_core/lib/src/core/core_text.dart`). `CoreText.es` renders the Spanish text the core always produced; `toString()` is `es`.
- Errors carry their code: `CoreStateError extends StateError`, `CoreFormatException`, `ApiException.text`, `KeychainException.text` (all `CodedError`). `message` stays the Spanish text, so `on StateError`, `'$e'` and the CLI/MCP see no change.
- Every Spanish `String` API is kept as a getter over the coded one: `Discount.notRemovableReason`, `DiscountSendResult.error`, `DiscountApplyOutcome.recordError`, `QueryIssue.message`, `unsupportedReason()`, `notEditableReason()`, `ApplyResult.fatal`.
- Changed signatures (the app is the only caller): `WritePlan.skipped` holds `CoreText` reasons, `WritePlan.toText()` takes optional `text`/`country` renderers (Spanish by default), `ProgressFn` receives a `CoreText`.
- The app maps codes to ARB strings in one place, `lib/src/l10n_core.dart` (`coreText`, `errorText`, `apiMessage`). The switch is exhaustive: a new code does not compile until it has a translation. 66 `core…` keys plus `pacificTimeZone` in `app_es.arb` / `app_en.arb`.
- Store bodies stay as the store sent them (`ApiException` without `text`); only the `(status)` prefix and Store Desk's own wrappers are translated.

## Scope

In: `unsupportedReason`, `notRemovableReason` and the plan errors of discount_service / apple_discount_plan; discount send failures and record errors (discount_apply); product list issues, `missingCredentials`, `storeIssue`; API errors written by asc_client, play_client, api_exception; the service-account JSON check and keychain save error (Cuentas); the Apply log and the Simular text (pricing_service); the discount time zone label (`kDiscountTimeZoneLabel` → `l.pacificTimeZone`); country names in the Apply log and Simular use `countryNameIn`.

Out (explicitly):
- Validation guards that only fire on a Store Desk bug (`ArgumentError.value` in play_client offer checks, URL guards, app_catalog join/split): developer messages, left as they are.
- CLI/MCP-only messages in `desk_queries` (`invalid_input`, `catalog_unreadable`, …) and `catalog_reader`: the app does not show them.
- History entries: `details.error` is stored text, written in Spanish at the time of the change (the History page shows stored data).
- «Sin nombre» default app name: data, as in i18n-es-en.

## Checklist

- [x] `CoreText`/`CoreCode` in core, Spanish text unchanged → domain tests that pin the Spanish strings pass untouched (only 4 assertions now read `.es` on `skipped`); `dart test` in `store_desk_tools`: 11 passed.
- [x] Coded errors and kept String getters → `dart analyze --fatal-infos` clean in app, core and tools.
- [x] App mapping and ARB keys in both languages → test «English and Spanish have the same keys and placeholders» (existing) still passes.
- [x] Spanish app shows exactly the CLI text → test «Spanish UI shows exactly what the CLI and MCP print» (every code).
- [x] English has no Spanish → test «every core message has English text with no Spanish in it» (every code except `raw`).
- [x] Pricing screen in English → widget test «pricing screen shows core messages in English» (product list issue and missing credentials).
- [x] English discount panel and dialog → widget tests in group `English` of `test/features/discounts_ui_test.dart`.
- [x] Spanish text pinned per code → test «the core keeps the Spanish text the CLI and MCP printed».
- [x] Bug found by that test fixed: the pricing page translated the load error inside `initState`; it now stores the `CoreText` and translates in `build` (so it also follows a language change).

## Evidence (2026-12-01, base main @ 3b700e3)

- Tests: PASS — `flutter test`, 505 passed (6 new in `test/l10n_core_test.dart`).
- `packages/store_desk_tools`: `dart test`, 11 passed (CLI and MCP output unchanged, including the plan-equality tests).
- Analysis: `dart analyze --fatal-infos` — no issues in the app, `packages/store_desk_core` and `packages/store_desk_tools`. `dart format` applied.
- `rsc risk`: **tier 2** (classes `store-writes`, `secrets`, `default`, `docs`, `harness`). `store-writes` comes from asc_client/play_client/pricing_service: only the exceptions they throw changed, not the requests they build (plan-equality tests in tools and `test/domain/simulate_equals_apply_test.dart` pass).

### Tier-2 review (2026-12-01)

- Spec promoted from this FTD: [i18n-core-messages](../sdd/specs/i18n-core-messages.md); `rsc spec gate`: PASS.
- Three-refuter panel (correctness, security, tests) on c18da80; 6 findings, 0 blockers. Record: [reviews/i18n-core-messages](../sdd/reviews/i18n-core-messages.md).
- Fixed: CLI/MCP preview JSON crashed when a territory was skipped (bc81987, regression test); English widget tests for the discount panel and dialog, a stronger no-Spanish guard and the Spanish text pinned per code against 3b700e3 (2f1fcaa). Each test fix was checked with the mutant that used to survive.
- Ledger: round 1 of 3, panel recorded on 2f1fcaa; outcomes fixed 4 · intentional 1 · irrelevant 1 · open 0.
- After the fixes: `flutter test` 511 passed; analyze clean in app, core and tools; tools `dart test` passed.
- Not run: `flutter build macos`.

## Next

Approved by Manel on 2026-12-01 («Yes, merge it») and merged into main. Not pushed. Possible follow-up: store codes in history entries so History also follows the language.
