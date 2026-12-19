# StoreDesk

**Manage your App Store and Google Play apps from one desktop app.** StoreDesk is built for indie developers: regional prices based on purchasing power, discounts, listing texts, screenshots, versions and metrics, all in one window. Every change is a local draft that you can simulate first. Nothing reaches a store until you apply it and confirm.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/app-overview-dark.webp">
    <img src="docs/images/app-overview.webp" alt="StoreDesk showing the overview of one app: downloads, revenue and ratings for the App Store and Google Play, and the changes not applied yet" width="800">
  </picture>
</p>

<p align="center">
  <a href="https://apps.microsoft.com/detail/9PNZW3KLB6KS">Get it on the Microsoft Store</a> ·
  <a href="https://mainelstudio.com/en/apps/store-desk">Website</a> ·
  Mac App Store: coming soon
</p>

StoreDesk runs on your computer and talks to App Store Connect, the Google Play Developer API and AdMob directly. There is no StoreDesk server and no account to create: your keys stay in the macOS Keychain (or encrypted for your user on Windows) and your data stays in a local file.

## Contents

- [Features](#features)
- [Screenshots](#screenshots)
- [How it keeps your stores safe](#how-it-keeps-your-stores-safe)
- [Platforms](#platforms)
- [Build from source](#build-from-source)
- [CLI and MCP server](#cli-and-mcp-server)
- [How pricing works](#how-pricing-works)
- [Local data and privacy](#local-data-and-privacy)
- [Project layout](#project-layout)
- [Contributing, security and license](#contributing-security-and-license)

## Features

| Area | What you can do |
| --- | --- |
| **Overview** | Downloads, revenue (after refunds) and ratings for every app and store, by period. StoreDesk downloads the full report history once and keeps it per day on your device, so changing the period needs no network. AdMob earnings can be added. |
| **Apps** | Fetch your apps from both stores, pair the iOS and Android versions of the same app, or add one by hand. |
| **Pricing** | Suggest regional prices for in-app purchases, subscriptions and the app price from a US-dollar base, a purchasing-power index and exchange rates. Edit the PPP and exchange-rate tables in Settings. |
| **Discounts** | Prepare temporary price reductions where the store supports them. |
| **Listing texts** | Edit names, subtitles, descriptions, keywords and promotional text in every language, side by side for both stores. |
| **Screenshots and images** | See every language and device slot in one matrix, reorder, replace or clear slots, and upload in batches. |
| **Import a listing draft** | Load the texts and images for many languages at once from a folder. See [Import a listing draft](docs/import-draft.md). |
| **Versions** | Prepare a new App Store version, pick its build and write the release notes per language. Upload an `.aab` to a Google Play track of your choice. |
| **History** | Every applied change, with what was sent and what the store answered. |
| **Widgets** | Downloads and revenue on the Mac desktop and on the iPhone and iPad Home Screen. |
| **Demo mode** | Settings → General → Demo mode fills the whole interface with sample apps, for screenshots or a quick tour. Nothing is sent. |
| **Help** | A full guide inside the app (Help menu, ⌘?), in English and Spanish. |

The interface is available in **English** and **Spanish** and follows the system language.

## Screenshots

| All apps | Pricing | Versions |
| --- | --- | --- |
| ![The overview of all apps with totals for downloads, revenue and ratings](docs/images/all-apps.webp) | ![Regional price simulation for an in-app purchase](docs/images/pricing.webp) | ![A new version with its build and release notes per language](docs/images/versions.webp) |

The screenshots use demo mode, so every app and figure is made up.

## How it keeps your stores safe

- **Draft, simulate, apply.** Changes are saved as a draft on your device. **Simulate** lists the exact requests that would be sent and sends nothing. **Apply** reads the store again right before sending and stops if something changed in the meantime.
- **It never publishes.** StoreDesk does not submit App Store versions for review and does not release them. On Google Play, uploaded releases stay as drafts on the track you chose. You publish from App Store Connect and Play Console.
- **Google Play review.** Google sends listing changes for review when they are saved. Turn on managed publishing in Play Console if you want to decide when they go live.
- **Read-only integrations.** The CLI, the MCP server and the AdMob connection only read.

## Platforms

| Platform | Status |
| --- | --- |
| macOS 12 or later | Main desktop app, with Keychain storage and desktop widgets |
| Windows 10 (1809) or later, x64 | Desktop app, [on the Microsoft Store](https://apps.microsoft.com/detail/9PNZW3KLB6KS). Build notes: [docs/windows-release.md](docs/windows-release.md) (in Spanish) |
| iPhone and iPad | Companion app with the same data model and Home Screen widgets. Some flows are still being adapted |

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.47 or later (Dart 3.13 or later). CI uses Flutter 3.50. For macOS and iOS you also need Xcode; plugins resolve through Swift Package Manager, so CocoaPods is not used.

```bash
git clone https://github.com/Mainel-Studio/store-desk.git
cd store-desk
flutter pub get --enforce-lockfile
flutter run -d macos          # or: -d windows
```

Then connect your stores under **Settings → Accounts**. The [account setup guide](docs/account-setup.md) explains which App Store Connect key and which Google Play service account to create, and the permissions each one needs.

### Optional build settings

| Setting | What it does |
| --- | --- |
| `--dart-define=ADMOB_OAUTH_CLIENT_ID=…` and `--dart-define=ADMOB_OAUTH_CLIENT_SECRET=…` | Enables the AdMob connection. Create a desktop OAuth client in your own Google Cloud project with the AdMob API enabled. Without them, the AdMob card stays disabled and everything else works. |
| `--dart-define=STORE_DESK_LOG=…` | Debug log level: `finest`, `fine`/`debug`, `info`, `warning` or `off`, optionally per area (`sync`, `reports`, `http`, `app`), for example `info,http=fine`. Keys, tokens and headers are never logged. Defaults to `fine` in debug and `warning` in release. |

### Other builds

- **iOS simulator:** `flutter build ios --simulator --no-pub`. A physical device needs your own Apple development team and provisioning in Xcode.
- **Windows and MSIX:** see [docs/windows-release.md](docs/windows-release.md).
- **Release folders for many languages:** see [Prepare a release folder](docs/prepare-release-folder.md).

## CLI and MCP server

The repository also contains a command-line tool and an MCP server for AI agents. Both read the same catalog and credentials as the desktop app (on macOS), work with the app closed, and are **read-only**.

```bash
mkdir -p build
(
  cd packages/store_desk_tools
  dart pub get
  dart compile exe bin/store_desk.dart -o ../../build/store-desk
  dart compile exe bin/store_desk_mcp.dart -o ../../build/store-desk-mcp
)
```

### CLI

```bash
./build/store-desk apps list --json
./build/store-desk products list --app example-app --json
./build/store-desk prices preview --app example-app --product apple:iap:123 --base-usd 4.99 --territories US,ES --json
```

Run `./build/store-desk --help` for every command. Exit codes: `0` success, `1` failure, `2` invalid input, `3` partial result with a store-specific error.

On macOS the store keys live in the app's protected Keychain, which the CLI cannot read: commands that only use the catalog work, and those that query a store report missing credentials. For live store data use the app or the MCP it serves.

### MCP

There are two ways to connect an agent:

- **From the desktop app (recommended).** Settings → Accounts → MCP server → **Serve AI agents**. The app serves MCP over HTTP on `127.0.0.1` only, protected by a random key, and shows ready-to-paste configuration blocks for Claude Code, Cursor, Claude Desktop and others. It reads the keys without extra Keychain prompts.
- **Standalone over stdio.** Point your client at the compiled executable:

  ```json
  {
    "mcpServers": {
      "store-desk": { "command": "/absolute/path/to/store-desk/build/store-desk-mcp", "args": [] }
    }
  }
  ```

  It reads only the catalog and local history: store keys stay in the app's protected Keychain, so live store queries need the app's MCP.

Agents can list apps, products, texts, versions and screenshots, and preview prices and texts. StoreDesk includes no AI model: your client only receives the results it asks for.

## How pricing works

StoreDesk combines a US-dollar base price, a purchasing-power adjustment and an exchange rate for each country. For Apple, it picks from the store's available price points. For Google Play, it rounds the result and respects the supported price limits. Store exchange rates are used when available; you can edit the fallback rates and the price-level indices in Settings.

Apple in-app purchase changes can replace a price schedule, so review the preserved and skipped entries in the simulation as well as the new prices. Apple subscriptions can keep the current price for existing subscribers. Google Play only updates the regions already configured for the product; manage price migrations for existing Google Play subscribers in Play Console.

## Local data and privacy

- StoreDesk connects only to App Store Connect, Google Play, AdMob, plus public sources for exchange rates (open.er-api.com) and purchasing-power data (World Bank) when you sync the tables. There is no analytics or tracking.
- Keys live in the macOS data protection Keychain, readable only by the app (on Windows, encrypted with DPAPI for your user). An opt-in switch (Settings → Accounts → Sync keys with iCloud) moves them to iCloud Keychain so your Mac, iPhone and iPad share them, with the same permissions on every device.
- Apps, settings, drafts, history and the metrics history live in a local file: on macOS, `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`.
- See the [account setup guide](docs/account-setup.md) for storage paths and Keychain access.

## Project layout

| Path | Contents |
| --- | --- |
| `lib/src/features/` | Flutter screens and interactions |
| `packages/store_desk_core/` | Catalog, pricing, store clients and reports, shared by app, CLI and MCP |
| `packages/store_desk_tools/` | CLI and stdio MCP server |
| `macos/`, `windows/`, `ios/` | Native runners (Keychain, widgets, packaging) |
| `widgets/` | Shared widget code for macOS and iOS |
| `assets/help/` | In-app help guide (`help_en.md`, `help_es.md`) |
| `test/` | Flutter and core tests with synthetic store responses |
| `docs/` | User and release guides |
| `02-DOCS/` | Design notes, specs and decision logs from development (mostly in Spanish) |

## Contributing, security and license

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) for the test commands and how to prepare a pull request. First-time contributors sign a short [Contributor License Agreement](CLA.md) in the pull request. Use the [security instructions](SECURITY.md) to report a vulnerability privately.

StoreDesk is licensed under [GPL-3.0-only](LICENSE). Third-party components keep their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

StoreDesk is not affiliated with Apple, Google or Microsoft. App Store, Google Play and AdMob are trademarks of their respective owners.
