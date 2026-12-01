---
author: Manel Fernandez
branch: ui-macos-style
status: done
merged: 2026-12-01
merged_by: Manel Fernandez
---

# App icons from the stores

Intent: Show each app's real icon (sidebar switcher, its menu, app header, app list) instead of the initial, taken from the stores. When App Store and Google Play have different icons, the user picks one.

Scope: read-only icon lookup in both store clients, a local icon cache, the chosen store on `LinkedApp`, and the choice UI.

- [x] App Store: icon `APP_STORE` of the latest uploaded build; fallback to the public iTunes lookup.
- [x] Google Play: icon of the default-language listing, read through a temporary edit that is always deleted.
- [x] Local cache under Application Support `icons/`, so icons show offline and are fetched once.
- [x] Compare the two icons visually (16 × 16 thumbnails, 6 % tolerance), because stores recompress images.
- [x] When they differ and nothing is chosen, the header offers «Elegir»; the app menu keeps «Elegir icono…» and «Actualizar icono».
- [x] `LinkedApp.iconStore` persists the choice; merge keeps it, split keeps it only on the matching store side.

## API sources (verified 2026-12-01)

- `GET /v1/builds?filter[app]=…&sort=-uploadedDate&limit=1`, then `GET /v1/builds/{id}/icons` → `iconAsset { templateUrl, width, height }`, `iconType` `APP_STORE` (developer.apple.com, App Store Connect API docs, read in a browser).
- `ImageAsset.templateUrl` placeholders are not documented. The code fills `{w}`, `{h}` and `{f}` and drops any URL with a hole left.
- `https://itunes.apple.com/lookup?id=…` → `artworkUrl100` documented; `artworkUrl512` is used when present but is not documented (performance-partners.apple.com/search-api).
- Google Play: `POST …/edits`, `GET …/edits/{id}/details` (`defaultLanguage`), `GET …/edits/{id}/listings/{language}/icon` (`images[].url`), `DELETE …/edits/{id}` (developers.google.com/android-publisher).

Evidence (source_state 8265181, dirty, 2026-12-01):

- Tests: PASS — `flutter test`, 460 passed (11 new). Clients: Apple build icon picks `APP_STORE` and fills the template; with no build it uses the iTunes lookup and sends no `Authorization`; template edge cases; Google reads the default listing icon, deletes the edit, never commits, and deletes it even when reading fails. App: visual comparison (same colour at two sizes alike, other colour not, invalid bytes not); provider fetches each store once, writes the cache and serves the next session from it with no network; downloads are credential-free and reject non-images and http; choice persists and survives split; the hint, dialog and menu entries work.
- Build: SUSTITUIDA — `dart analyze --fatal-infos` clean, `dart format` 0 changed. No `flutter build macos` after this change (the previous one built; no native code changed here).
- Security: self-review PASS — tokens only reach their own API hosts; iTunes lookup and image downloads carry no credentials (tested); downloads are https-only, image content types, at most 5 MB; the Play edit is always deleted and never committed; cache file names are sanitised. `rsc risk`: not run (package not installed; `npx` would have to download it).
- Visual: the choice dialog was rendered once in a temporary test and reviewed (layout only, fonts not loaded there). Not tried against real store accounts.

Known limits: the full image is downloaded before the 5 MB check; icons refresh only through «Actualizar icono».

Rollback: `git revert` of this commit; `iconStore` is optional in the JSON, so older data loads unchanged and newer data loads in an older build without it.

Next step: try it with the real App Store Connect and Google Play keys.

## Next
Fusionado en main el 2026-12-01 (0ffa1ba).
