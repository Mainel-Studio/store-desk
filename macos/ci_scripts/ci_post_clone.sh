#!/bin/sh
set -eu

cd "${CI_PRIMARY_REPOSITORY_PATH:?Xcode Cloud repository path is required}"

flutter_sdk_path="${FLUTTER_SDK_PATH:-$HOME/flutter}"
if [ ! -x "$flutter_sdk_path/bin/flutter" ]; then
  git clone --depth 1 --branch 3.50.0 https://github.com/flutter/flutter.git "$flutter_sdk_path"
fi
export PATH="$flutter_sdk_path/bin:$PATH"

flutter --version
flutter precache --macos
flutter pub get --enforce-lockfile

set --
if [ -n "${CI_BUILD_NUMBER:-}" ]; then
  set -- "--build-number=$CI_BUILD_NUMBER"
fi

flutter build macos --config-only --release --no-codesign --no-pub "$@"
test -s macos/Flutter/Generated.xcconfig

echo 'Flutter macOS configuration is ready for Xcode Cloud.'
