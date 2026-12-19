# Third-party notices

Store Desk's own code is licensed under GPL-3.0-only. Third-party dependencies and templates retain their own notices and terms.

| Direct component | License |
| --- | --- |
| Flutter and Dart (including flutter_localizations) | BSD-3-Clause |
| flutter_riverpod | MIT |
| http | BSD-3-Clause |
| dart_jsonwebtoken | MIT |
| file_selector, path_provider, url_launcher, material_ui, and cupertino_ui | BSD-3-Clause |
| intl, crypto, and logging | BSD-3-Clause |
| flutter_secure_storage_windows | BSD-3-Clause |
| args, test, and flutter_lints | BSD-3-Clause |
| Inter and JetBrains Mono fonts (bundled in `assets/fonts/`) | SIL Open Font License 1.1 (notices in `assets/fonts/*-OFL.txt`) |

The source tree includes files from Flutter's macOS and Windows templates. Their notice is included in [LICENSE.flutter](LICENSE.flutter). The `pubspec.lock` files pin direct and transitive dependencies. Pub downloads those packages with their licenses during setup.

When distributing binaries, include the notices for the bundled dependencies and provide access to the corresponding source for that build.
