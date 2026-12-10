---
author: Manel Fernandez
branch: ci/admob-defines
status: in-progress
---
# Cliente OAuth de AdMob en las compilaciones de CI

## Intent
Que las apps compiladas en Xcode Cloud y GitHub Actions lleven el cliente OAuth de AdMob, sin versionarlo.

## Scope
Pasar `ADMOB_OAUTH_CLIENT_ID` y `ADMOB_OAUTH_CLIENT_SECRET` a `flutter build` con `--dart-define` en los scripts de macOS, iOS y Windows. Los valores viven como secretos en Xcode Cloud y en GitHub.

## Checklist
- [x] macOS (`macos/ci_scripts/ci_post_clone.sh`): obligatorias; sin ellas el script falla con un mensaje claro.
- [x] iOS (`ios/ci_scripts/ci_post_clone.sh`): opcionales; iOS importa la credencial del Mac.
- [x] Windows (`.github/workflows/windows-release.yml`): secretos solo en el paso de compilación; sin ellos falla. El MSIX reutiliza esa compilación.
- [ ] Crear los secretos en Xcode Cloud (workflow macOS, marcados Secret) y en GitHub (Actions secrets).
- [ ] Lanzar una compilación de cada plataforma.

## Evidence
- `bash -n` pasa en los dos scripts; el YAML del workflow se carga sin errores.
- La expansión del array vacío de iOS funciona con `set -u`.
- `flutter build macos --release --config-only` con las dos `--dart-define` (copia aparte): `DART_DEFINES` las contiene, exactas (incluso con `=`, espacio y coma).
- Guardas de macOS bajo `set -e`: sin variables, con una sola o con una vacía → salida 1; con las dos → pasa.
- iOS falla si solo está una de las dos variables (commit 0797900).
- Panel de tres (seguridad, corrección, tests): sin hallazgos bloqueantes. Spec `sdd/specs/admob-defines-ci.md`.
- `rsc risk`: tier 2 (ci) → panel de tres y aprobación humana.

## Next
Panel de revisión, aprobación y fusión; después crear los secretos y compilar.
