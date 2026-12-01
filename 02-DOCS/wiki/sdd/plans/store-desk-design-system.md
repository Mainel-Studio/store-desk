---
type: plan
title: Store Desk desktop design system implementation
tags: [sdd, plan]
timestamp: 2026-11-30T00:00:00Z
topic: sdd
slug: store-desk-design-system
branch: codex/store-desk-design-system
status: approved-autopilot
---

# Store Desk desktop design system implementation

[Approved specification](../specs/store-desk-design-system.md) · [Project constitution](../constitution.md)

## 0. Global constraints

Preserve existing business logic, store API contracts, explicit store-write confirmation and the app-first workflow. Use Material 3, Riverpod 2 and existing local persistence. Bundle all fonts locally with licenses. Keep the current icon until the maintainer approves a master. Validate on macOS with synthetic data and no real store writes.

## 1. Context & constraints

The approved Pricing reference sets the visual composition. Four functional global routes already exist. Pricing is nested inside the selected app. The 436-test baseline passed at the isolated branch base. Concurrent changes in pricing, providers and persistence require a fresh comparison before integration.

## 2. Architecture

```text
LocalStore ↔ LocalDataNotifier ↔ StoreDeskApp → Material theme → app shell → current screens
                    ↑                                          ↓
                 Settings                               app detail → Pricing
```

Use one theme factory and semantic theme extension for app-specific roles. Material styles provide default component behavior. Add widgets for shared page structure and feedback only when they reduce duplication. Keep the indexed shell and current app-detail navigation so both appearance changes and sidebar collapse preserve screen state. A separate router or settings service would duplicate existing responsibilities and add state synchronization.

## 3. Interfaces & contracts

Theme construction takes brightness and supplies semantic colors, local font styles, spacing, sizes and component states. The shell exposes only current routes and gives collapsed controls persistent accessible names. Price display consumes existing pricing rows, shows currency and explicit change cues, and retains the existing simulation and confirmation callbacks. Centralize new UI strings with a Spanish baseline and localized value formatting. Preserve units and source precision for store values.

## 4. Data model & flow

Store a stable system, light or dark preference with the existing local workspace settings. Missing and unrecognized values fall back to system. Preserve the field across selection updates and unrelated saves. The root watches only appearance and applies the selection immediately. The Settings control surfaces a save failure explicitly. Theme and shell state never include credentials. Existing provider and store clients continue to own application scope and store writes.

## 5. Testing strategy

- Unit tests cover palette roles, contrast pairs, JSON round-trip, legacy defaults and unrelated mutations.
- Widget tests cover theme selection, restart with the same fake store, platform brightness, sidebar focus and collapse, navigation state, loading/error/empty feedback and representative confirmation dialogs.
- Pricing tests exercise current and proposed values, explicit change cues, selection, preview and apply confirmation against fakes. Run existing pricing and discounts coverage with the full suite.
- Verify four specified window sizes, text scaling and keyboard traversal. Generate deterministic goldens for shell and pricing in both modes, plus representative settings, dialogs and shared controls. Capture matched light and dark screenshots with identical fake data.
- Run the formatter, analyzer and all tests. Record the macOS build and desk interaction evidence and any verification limits in the closing report.

## 6. Sequencing & dependencies

| Task | Depends on | Done check | Risk forecast |
| --- | --- | --- | --- |
| T01. Capture baseline and verify font and icon licenses and desktop compatibility | Approved plan | Audit records dependencies, asset sources and existing screen/test coverage | Low |
| T02. Add tokens, bundled typography, Material component styles and appearance persistence | T01 | Token, contrast and legacy/restart persistence tests pass | Medium, local data compatibility |
| T03. Adapt shell and screen structure | T02 | Functional routes, focus, tooltips, state retention and app context are verified | Medium, keyboard and navigation regressions |
| T04. Migrate pricing and its dialogs against the image | T03 | Compact comparison at target sizes, pricing and confirmation tests pass | Medium, layout and publication affordances |
| T05. Migrate apps, accounts, history, settings and shared feedback | T03 | Existing success, empty, loading and error flows verified in both themes | Medium, screen coverage |
| T06. Desktop validation, visual evidence and documentation | T04, T05 | Formatting, analysis, full suite, macOS checks, screenshots and contributor guide recorded | Medium, rendering reproducibility |

T06 delivers the component inventory, design-system guide, agent reference, architecture decisions, deviations and remaining issues. Validate the minimum size from actual screen layout. Document future module patterns and planned branding exports.

## 7. Risks & open decisions

- Pricing and settings changes may land on main while migration is in flight. Compare both versions before integration and rerun regressions against the integrated state.
- Existing colors and compact controls may fail contrast or larger text sizes. Test real foreground/background pairs and document necessary adjustments to semantic roles.
- Font and icon candidates require redistributable licenses and reproducible local packaging. Verify Lucide before adoption and record any fallback.
- The maintainer still owns final icon selection. Windows and Linux runner work remains separate.
