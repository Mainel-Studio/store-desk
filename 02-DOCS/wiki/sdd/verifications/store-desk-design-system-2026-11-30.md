# Store Desk design system verification

The isolated checkout is based on `547eab9`, the committed main revision used for the 436-test baseline. The diff for domain logic, pricing algorithms, providers and store clients is empty. The local storage diff adds the appearance preference with a system fallback. The work stays on `codex/store-desk-design-system` because another session owns the main checkout.

## Evidence

- The formatter checked 60 Dart files with no changes. Flutter analysis reported no issues. The full suite passed all 441 tests, including exact comparisons to the four visual references.
- The macOS debug build succeeded. The app bundle contains both font files and both license notices.

- The widget suite uses fake stores, synthetic credentials and synthetic app records. New coverage checks appearance restart persistence, legacy settings, system brightness, desktop keyboard activation, accessibility contrast, and both pricing themes at the four target sizes. The confirmation test dismisses with Escape and verifies no PATCH request was made.
- The 1440 × 900 visual references cover [light Pricing](../../../../test/features/goldens/pricing-light.png), [dark Pricing](../../../../test/features/goldens/pricing-dark.png), [Settings](../../../../test/features/goldens/settings-light.png) and [price confirmation](../../../../test/features/goldens/pricing-confirmation.png). Flutter rendered these in the widget harness with local bundled fonts and the same fake pricing data. The pricing workspace was also checked at text scale 1.3 at the smallest target size.
- The [contributor guide](../../../../docs/design-system.md) contains the component inventory, semantic palette, typography, conventions, examples and future module patterns. The decision register records the architecture and icon choice.

## Deviations and pending maintenance

- Material outline icons remain the production family. Lucide packages were evaluated for declared desktop platform support and permissive licensing. Retaining the current family avoided a new dependency and mixed visual language.
- Secondary light text was darkened for contrast on subtle surfaces. Contrast verification covers the tested text and action pairs, with keyboard and text scaling covered separately.
- The localization baseline remains Spanish. Material controls use Spanish localization delegates and new labels use a shared lookup. Existing inline copy remains in the feature widgets. Store prices retain their existing currency formatting and data precision.
- macOS is the verified build target. Window size, keyboard and text scaling checks run in Flutter's widget harness. Windows, Linux, native assistive technology and OS-level manual interaction require separate validation.
- The app ships the existing icon until the maintainer approves a master. The guide records the expected exports and future module patterns.
- The design baseline is 1024 × 700. The native runner does not enforce that limit.
