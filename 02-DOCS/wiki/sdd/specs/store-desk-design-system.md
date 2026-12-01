---
type: spec
title: Store Desk desktop design system
tags: [sdd, spec]
timestamp: 2026-11-30T00:00:00Z
topic: sdd
slug: store-desk-design-system
branch: codex/store-desk-design-system
status: approved
---

# Store Desk desktop design system

## Problem & why

Store Desk needs a common visual language before additional publishing tools inherit the current screen-by-screen styling. Regional pricing is the first end-to-end reference for dense data, local editing, preview and deliberate publication.

## Cost of not building it

Each new screen must resolve spacing, status colors, keyboard interaction and desktop resizing independently. Pricing and account workflows will become harder to scan as the workspace grows.

## The cheapest alternative

Update the existing color seed and typography. That gives the app a consistent palette, while leaving appearance persistence, screen composition, pricing comparison and desktop validation unresolved.

## Initial audit

- The committed application uses Material 3 through `material_ui`, with compact density and seeded light and dark themes. The shell uses a navigation rail and retains page state in an indexed stack. Riverpod 2 serves app state.
- The app catalog is the entry point. Pricing lives in the selected app context. Accounts, History and Settings are global. The import and discount flows already have separate dialogs.
- Settings are stored in the local JSON workspace. Appearance has no persisted preference. Credentials use the macOS Keychain.
- Pricing already has right-aligned tabular figures and explicit simulation and apply actions. The regional grid uses custom rows and inline dimensions. Preserve its pricing semantics, including the existing meaning of comparisons against the base price.
- The committed tree has a macOS runner, no Windows or Linux runner, and no web runner. Current production labels are mostly inline Spanish strings. No project localization catalog was found.
- Existing widget tests cover app navigation, simulation and discounts. Domain and client tests rely on fixtures and fakes. The committed baseline passed all 436 Flutter tests. The installed `material_ui` 1.11.1 package includes a BSD 3-Clause license. Verify licenses for additional dependencies and bundled assets during implementation.
- Audit baseline is commit `547eab9`. The main checkout contains concurrent changes, including in pricing, providers and persistence. Reconcile with the committed work before final integration and run regression tests against the resulting baseline.

## What the user can do

- Choose System, Light or Dark in Settings, see the entire app update immediately, then restart and recover the choice. Existing workspaces default to System.
- Navigate Apps, Accounts, History and Settings in an expanded or collapsed sidebar using keyboard or mouse. Open an app and keep its identity and available stores visible in its pricing workflow.
- Compare current and proposed regional prices, recognize changes through text or another explicit indicator, and distinguish preview, local settings and store writes.
- Use current screens and dialogs with clear focus, accessible labels, useful feedback, scrollable data and keyboard dismissal where safe.

## What result they get

Use the Store Desk brief for the written design direction. The reference includes the indigo, lavender, cyan and slate palette, semantic foreground and surface pairs, a 4-pixel spacing grid, locally bundled Inter and JetBrains Mono, compact dimensions and an outlined icon family. The interface uses legible data tables and subtle borders. The desktop shell exposes functional routes only. Capture matched light and dark screenshots using the same synthetic pricing data and window dimensions.

### Pricing visual reference

Use the **Pricing** panel at the top of the guide as the visual reference for this migration. Its active sidebar destination, filter area and compact table establish the composition. Give current and proposed prices distinct, aligned columns and keep preview actions easy to find. Apply the pattern to existing controls and flows. Bulk editing remains a design pattern for where the product already supports it or adds it through a separate feature.

![Store Desk module guide. The top panel shows Pricing with an active sidebar destination, a filter area and a compact price comparison table.](assets/store-desk-module-patterns.png)

### Future module patterns

Carry these patterns forward into the design-system guide for future feature work:

| Module | Composition pattern |
| --- | --- |
| Store listings | Forms organized by language and platform, with side-by-side editing and character-limit validation. |
| Screenshots | Gallery grouped by device and language, with drag-and-drop and dimension validation. |
| Releases | Publication status, release notes, validation checklist and history. |
| MCP | Local server configuration, connection status, available tools, permissions and configuration snippets. |

## What it must respect

- The app-first navigation decision, existing Riverpod architecture, local persistence and secure credential handling. Preserve PPP calculations, request contracts, pricing and discount confirmation, and existing integrations.
- Existing Spanish UI. Since there is no string catalog in the committed baseline, provide a localization path for introduced labels and locale-sensitive values without expanding into a full translation project.
- Local assets with license notices. Evaluate Lucide for compatibility and licensing before adoption. Record any theme color adjustment required for WCAG 2.2 AA contrast.
- Retain the current icon until the maintainer approves a master asset. Document the storefront-laptop direction and platform exports.
- The attached brief names Windows and Linux as product targets. The ratified constitution and current runners cover macOS. Validate macOS for this task and keep shared design code portable. Treat runner and credential portability as separate work.
- Use actual screen constraints to set the minimum supported window size. Build reusable components for current needs and document patterns for future modules.

## How it proves it

- Exercise a new and a legacy workspace, theme changes and restart persistence. Test central tokens, both shell states, dialogs, empty/loading/error states and pricing preview with fakes.
- Verify keyboard traversal, visible focus, contrast, text scaling, labels, resizing and representative windows at 1024 × 700, 1280 × 800, 1440 × 900 and 1920 × 1080. Record any platform verification limits.
- Run formatting, analysis and the full Flutter test suite. Use deterministic bundled fonts and fake data for visual snapshots and relevant golden tests. No real store writes are required.
- Deliver the audit, architectural decisions, component inventory, matched screenshots, test results, deviations, pending issues, `docs/design-system.md` and a concise reference in the existing agent instructions.

## Non-goals

New publishing features, speculative routes or components, changes to pricing algorithms or API contracts, mobile redesign, new desktop runners, analytics, remote fonts, infrastructure changes and final icon selection.

## Points to clarify

- **Recorded assumption.** macOS is the verified release target for this migration. Windows and Linux remain product targets.
- **Confirmed by maintainer.** The Pricing panel in the attached guide is the visual reference for Pricing. The remaining panels are future composition patterns. Paired light and dark screenshots provide final review evidence.
- **Deferred decision.** Final application icon depends on maintainer approval of a master asset.
