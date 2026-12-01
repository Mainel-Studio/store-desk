# Store Desk design system

Store Desk is a local-first publishing workspace. The desktop interface gives priority to the selected app, the data needed for a decision and the action that follows it. Use compact tables, clear alignment and borders to organize content. Keep workspace settings, previews and confirmed store operations visually distinct.

## Tokens

The theme and token definitions live in [store_theme.dart](../lib/src/design_system/store_theme.dart).

| Role | Light | Dark |
| --- | --- | --- |
| Background | #FFFFFF | #1E1E1E |
| Surface | #FFFFFF | #252527 |
| Secondary surface and sections | #F5F5F7 | #2C2C2E |
| Sidebar | #ECECEE | #2A2A2C |
| Divider and decorative border | #E5E5EA | #3A3A3C |
| Text | #1D1D1F | #F5F5F7 |
| Secondary text | #636366 | #98989D |
| Primary action | #0066CC | #4DA3FF |
| Selection | #E3EEFC | #16304D |
| Success | #1F7A34 | #30D158 |
| Warning | #A04800 | #FF9F0A |
| Error | #C8102E | #FF6961 |
| Information | #00669E | #64D2FF |

The palette follows macOS: neutral graphite surfaces and the system blue accent. Dark primary actions use a lighter blue with dark text so that every core pair stays at WCAG AA (the contrast test in `test/app_smoke_test.dart` checks them, including sidebar and selection pairs). `DeskSurfaces` names the sidebar, section and selection colors that Material roles do not cover.

Brand colors are #0A84FF, #0066CC, #1E1E1E and #30D158. Use semantic theme roles in widgets and reserve raw brand colors for brand artwork. Light secondary text uses a darker slate than the brief to keep text readable on tinted surfaces.

Use logical pixels. Spacing follows 0, 4, 8, 12, 16, 20, 24, 32, 40, 48 and 64. Radii are 4, 6, 8, 12 and 16. Buttons use 32, 36 or 44 as design targets, with a 36 logical pixel target for standard inputs. Let text wrap and controls grow with text scale. Table rows start at 40, with 32 available for compact rows. Sidebar widths are 224 and 64. Icon sizes are 16, 18 and 24. Motion durations are 120, 160 and 200 ms. Honor platform reduced-motion preferences for custom transitions.

## Typography and assets

Inter provides the display, title, body and label styles. The hierarchy targets 32, 26, 20 and 16 for headings, 14 for body copy, 13 for tables and buttons, and 12 for captions and technical text. Use JetBrains Mono for identifiers and configuration. Use tabular figures for numeric comparisons. The font files and SIL Open Font License notices are in [assets/fonts](../assets/fonts). Font rendering is local at runtime.

Use outlined icons from the existing Material icon family consistently. Platform identifiers and conventional controls may use their existing glyphs. Add a tooltip and a meaningful accessible label to icon-only commands. Lucide Flutter packages were evaluated for platform support and permissive licensing. Material icons were retained to keep one family and avoid a dependency and full glyph migration in this change.

Retain the current icon until a master asset is approved. The brand concept is a storefront awning integrated into a laptop. Record the approved master and its license alongside the branding assets. Export macOS icon sizes, Windows ICO and Linux PNG or SVG when their runners are supported. Export a favicon if a web runner is added.

## Components and implementation

| Component | Use |
| --- | --- |
| Material buttons, fields, switches and dialogs | Use the shared theme and choose emphasis based on the action. Confirm store writes explicitly. |
| Sidebar (navigation rail) | Source list: app switcher card on top, then the open app's options (Apps when none is open), then Historial. Blue selection, no indicator. The foot holds the store connection status and, under it, Ajustes; both open Ajustes, as does Store Desk › Settings… (⌘,) in the macOS menu bar. Supply labels and collapsed tooltips. |
| Ajustes | Segmented tabs: Cuentas (store keys) and General (appearance, exchange rates, price indices). |
| DeskAppMonogram | Rounded tile with the app initial, standing in for the app icon. |
| DeskSection | Bold muted title over a rounded secondary surface, for grouped content. |
| DeskPageTitle | Give each top-level screen a visible heading with header semantics. |
| DeskEmptyState | State what is missing and give a next action when available. |
| Pricing comparison rows | Align numeric values, preserve currency codes and distinguish proposed values with text weight and semantics. Use selection color with a checked control. |

Use the existing provider for workspace settings. The root maps appearance to the Material theme mode and Settings writes the choice to the existing local JSON store. Missing or unknown settings load as System. Use the app's localized Material delegates and centralized strings for new labels. Keep source and comments in English.

Give the primary action a specific verb. For example, a filled **Simular** button previews a request and an outlined **Aplicar** button opens confirmation. Avoid identical emphasis for both actions and avoid status signals conveyed through color alone. Derive spacing from shared tokens instead of adding arbitrary paddings in screens.

Verify keyboard order and focus, tooltips, Escape dismissal where safe, logical window sizes and text scaling. The tested target sizes for the pricing workspace are 1024 × 700, 1280 × 800, 1440 × 900 and 1920 × 1080. Use 1024 × 700 as the verified design baseline. Scroll dense content and wrap toolbars. Use Command on macOS and Control on Windows and Linux for platform shortcuts.

## Future module patterns

| Module | Structure |
| --- | --- |
| Store listings | Forms grouped by language and platform, with side-by-side editing and character limits. |
| Screenshots | Gallery grouped by device and language, with drag-and-drop and dimension validation. |
| Releases | Publication states, release notes, validation checklist and history. |
| MCP | Local server configuration, connection status, tools, permissions and snippets. |

[Approved Pricing reference](../02-DOCS/wiki/sdd/specs/store-desk-design-system.md#pricing-visual-reference) · [Light workspace](../test/features/goldens/pricing-light.png) · [Dark workspace](../test/features/goldens/pricing-dark.png)
