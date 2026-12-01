# Store Desk design system coverage

| Requirement | Implementation | Evidence |
| --- | --- | --- |
| Semantic colors, typography and appearance persistence | Shared Material theme, local font assets and JSON appearance preference | Theme contrast checks, settings round-trip, legacy fallback and app restart widget test |
| Functional desktop navigation and app context | Expandable sidebar, retained pages and app-scoped pricing | App smoke and catalog flow tests, keyboard interaction test and pricing workspace goldens |
| Pricing comparison and deliberate store writes | Existing regional filters, selection and confirmation with shared styling | Pricing workspace goldens, Escape confirmation test, simulated request assertions and existing domain tests |
| Current screens and dialogs | Shared page headings, empty feedback, typography and Material component themes | App smoke tests, discount and import flows, settings and confirmation goldens |
| Desktop and accessibility | Resizable layout, labeled controls, keyboard interaction, adjustable text, semantic headings | Four viewport sizes in both themes, text scale 1.3 at 1024 × 700, Tab/Enter and Escape checks, AA contrast checks for core text and action pairs |
| Contributor documentation and branding | Design guide and agent reference with future modules and asset rules | Design guide, agent instructions and decision register |

Inspect changes to business logic by comparing the isolated checkout with its committed base. The only data model addition is local appearance. The pricing engine, domain services, client contracts and credential storage are outside the diff.
