# Contributing to Store Desk

For a bug report, include the Store Desk version or commit, macOS version, interface, steps to reproduce, and the expected and actual result. For a larger change, open an issue to discuss the user-facing behavior before implementing it. Use [SECURITY.md](SECURITY.md) to report vulnerabilities.

## Develop locally

Follow the [README](README.md) to install Flutter and Dart. The test suite also uses `openssl` on your PATH to generate temporary test keys.

The repository is organized around a shared Dart package:

| Path | Responsibility |
| --- | --- |
| `lib/src/features/` | Flutter screens and interactions |
| `macos/Runner/`, `ios/Runner/` | Native macOS and iOS apps, Keychain storage and optional iCloud Keychain sync (shared `SyncedKeychain` block, kept identical by a test) |
| `packages/store_desk_core/` | Catalog, pricing, and store clients |
| `packages/store_desk_tools/` | CLI, MCP server, and process tests |
| `test/` | Flutter and core tests, plus synthetic store responses |

Put shared pricing and catalog behavior in the core so the desktop app, CLI, and MCP produce consistent results. Changes that can write to a store should preserve the desktop app's preview and confirmation flow.

## Check your changes

Run these from the repository root:

```bash
flutter pub get
(
  cd packages/store_desk_tools
  dart pub get
  dart analyze
  dart test
)
dart format --output=none --set-exit-if-changed lib test packages
flutter analyze --no-pub
flutter test --no-pub
```

Use [synthetic fixtures](test/fixtures/README.md) and mock store responses for tests. Replace real app IDs, package names, product IDs, and account details in issue examples, screenshots, and fixtures.

## Open a pull request

Explain what changed, how to reproduce or verify it, and which tests you ran. Update the documentation when a change affects commands, configuration, supported stores, or what users see. Keep existing copyright and license notices. Project code is distributed under [GPL-3.0-only](LICENSE).

### Contributor License Agreement

Before your first pull request can be merged, you need to sign the [Contributor License Agreement](CLA.md). A bot asks you in the pull request; reply with the comment it shows. You keep the copyright in your work. The agreement lets Mainel Studio also ship your contribution in the app stores, whose terms are not compatible with the GPL alone.
