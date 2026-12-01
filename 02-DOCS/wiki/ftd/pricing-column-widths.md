---
author: Manel Fernandez
branch: codex/pricing-columns
status: done
merged: 2026-11-30
merged_by: Manel Fernandez
---

# Pricing column widths

Intent: Keep numeric comparisons on one line in both themes.

Scope: Responsive table layout and regression checks.

- [x] Keep numeric cells on one line and allow horizontal scrolling.
- [x] Verify both themes and a narrow window.

Evidence: Flutter analysis clean and 445 tests passed. Light and dark references cover the 800 × 632 viewport at 130% text scale and verify that amount and percentage text fits before and after horizontal scrolling.

Next step: Review the narrow layout.

## Next
Fusionado en main el 2026-11-30 (d121938).
