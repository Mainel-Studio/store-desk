# Store Desk

Store Desk is a local desktop tool for indie app developers who manage in-app purchases and subscriptions on the App Store and Google Play. It can suggest regional prices based on purchasing power, show the changes before you apply them, and help manage temporary discounts.

| Interface | What you can do |
| --- | --- |
| Desktop app | Link apps, manage credentials, simulate and apply prices, and manage supported discounts |
| CLI | List linked apps and their products, and preview regional prices in text or JSON |
| MCP server | Run the same read-only operations from a compatible client |

## Requirements

- **Desktop app on macOS:** macOS 12 or later, Xcode, and Flutter 3.47 or later with Dart 3.13 or later.
- **Desktop app on Windows:** See the [Windows x64 build and MSIX guide](docs/windows-release.md).
- **iOS build preview:** With Xcode and Flutter installed (plugins resolve through Swift Package Manager; CocoaPods is not used), run `flutter pub get --enforce-lockfile` followed by `flutter build ios --simulator --no-pub` from the project root. Credentials use the device Keychain. The mobile interface is being adapted; some flows still need end-to-end verification. Building for a physical device also requires selecting an Apple development team and provisioning in Xcode.
- **CLI and MCP:** macOS and Dart 3.4 or later in the Dart 3.x series. Use the desktop app to link apps and configure credentials.
- **Live store data:** access to App Store Connect, Google Play Console, or both. See the [account setup guide](docs/account-setup.md).
- **Preparing a release in many languages:** see [Prepare a release folder](docs/prepare-release-folder.md) for the whole process and the image sizes we ship, and [Import a listing draft from a folder](docs/import-draft.md) for the folder and JSON layout.

## Run the desktop app

From the repository root:

```bash
flutter pub get
flutter run -d macos
```

The interface currently uses Spanish labels. Connect a store under **Cuentas** (Accounts), link an app in the catalog, and select a product. Use **Simular** (Preview) to review the proposed changes and **Aplicar** (Apply) to confirm them. **Historial** (History) shows the results of applied changes.

### Debug log

In debug builds the Flutter console shows a trace of what the app does: store sync, report reads (local copy or network), every store request with its status and time, and failures. Keys, tokens and headers are never logged. Choose the level with `STORE_DESK_LOG`: a general level (`finest`, `fine`/`debug`, `info`, `warning`, `off`) and, optionally, one per area (`sync`, `reports`, `http`, `app`):

```bash
flutter run -d macos --dart-define=STORE_DESK_LOG=finest            # everything
flutter run -d macos --dart-define=STORE_DESK_LOG=info,http=fine    # quieter, requests in detail
```

Without the define, debug builds log at `fine` and release builds only log warnings.

## Use demo mode

In the desktop app, open **Settings → General** and turn on **Demo mode**. The Overview shows two sample apps with synthetic publication status, downloads, revenue, and ratings. Open an app to simulate regional prices or edit sample listing drafts, and open **History** to see example operations.

Demo mode uses in-memory data and simulated connections. Store publishing is disabled. Turn demo mode off in **Settings → General** to return to your usual workspace. Each activation starts with fresh sample data, and restarting the app opens your usual workspace. The standard desktop build includes demo mode.

## Build the CLI and MCP server

From the repository root:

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

Use the app ID and product key returned by the first two commands. The values below are examples.

```bash
./build/store-desk apps list --json
./build/store-desk products list --app example-app --json
./build/store-desk prices preview --app example-app --product apple:iap:123 --base-usd 4.99 --territories US,ES --json
```

Run `./build/store-desk prices preview --help` for the pricing options. Omit `--json` for human-readable output.

| Exit code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | The operation failed |
| `2` | Invalid input |
| `3` | Partial result with a store-specific error |

### MCP

**Recommended for agents: the MCP served by the app.** Turn it on in Settings → Accounts → MCP, copy the URL and key shown there, and add it to your client. It runs only while the app is open, listens only on this Mac and never asks for Keychain access, because the app reads the keys itself. For clients that use an `mcpServers` configuration:

```json
{
  "mcpServers": {
    "store-desk": {
      "type": "http",
      "url": "http://127.0.0.1:37650/mcp",
      "headers": { "Authorization": "Bearer <key from Settings>" }
    }
  }
}
```

With Claude Code: `claude mcp add --transport http store-desk http://127.0.0.1:37650/mcp --header "Authorization: Bearer <key from Settings>"`.

**Standalone, over stdio**, works with the app closed, but macOS asks before each key it reads (choose **Allow**, not **Always Allow**). Use the absolute path to the compiled executable:

```json
{
  "mcpServers": {
    "store-desk": {
      "command": "/absolute/path/to/store-desk/build/store-desk-mcp",
      "args": []
    }
  }
}
```

Both are read-only: they list apps, products, texts, versions, screenshots and ad revenue, and preview prices and texts, but never write to the stores. Store Desk includes no AI model. Your MCP client receives the results it requests.

## How pricing works

Store Desk combines a US-dollar base price, a purchasing-power adjustment, and an exchange rate. For Apple, it chooses from the store's available price points. For Google Play, it rounds the result and respects supported price limits. Store exchange rates are used by default when available. You can edit the fallback exchange rates and country price-level indices in Settings.

A preview lists the planned requests without sending them. The desktop app asks for confirmation before applying changes. Apple in-app purchase changes can replace a price schedule, so review the preserved and skipped entries as well as the new prices. Google Play updates only the regions already configured for the product. The Apple subscription settings can preserve the price for existing subscribers. Manage price migrations for existing Google Play subscribers in Play Console. Store Desk uses the regions version returned by Google Play when available. The `regionsVersion.version` value in Settings is used only as a fallback.

## Local data

On macOS, the desktop app, CLI, and MCP share a catalog and the credentials in the macOS login Keychain for the same user. CLI and MCP work with the desktop app closed; macOS asks before they read a key. Store Desk connects directly to the relevant store when it authenticates or needs live product and price data. See the [account setup guide](docs/account-setup.md) for storage paths and Keychain access.

## Contributing and license

See [CONTRIBUTING.md](CONTRIBUTING.md) for the project layout, test commands, and how to prepare a pull request. Use the [security reporting instructions](SECURITY.md) for vulnerabilities.

Store Desk is licensed under [GPL-3.0-only](LICENSE). Third-party components retain their own licenses and notices. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
