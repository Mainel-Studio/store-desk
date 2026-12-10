#!/bin/bash
set -euo pipefail

cd "${CI_PRIMARY_REPOSITORY_PATH:?Xcode Cloud must set CI_PRIMARY_REPOSITORY_PATH}"

# Match the Flutter revision used to generate the checked-in iOS target.
readonly flutter_version=3.50.0
readonly flutter_revision=ab2912035e160d9cad6306df307576da6128ebdb
readonly flutter_dir="$HOME/store-desk-flutter-$flutter_version"

if [[ ! -d "$flutter_dir/.git" ]]; then
  git clone --depth 1 --branch "$flutter_version" \
    https://github.com/flutter/flutter.git "$flutter_dir"
fi
if [[ "$(git -C "$flutter_dir" rev-parse HEAD)" != "$flutter_revision" ]]; then
  echo "Unexpected Flutter revision in $flutter_dir" >&2
  exit 1
fi

export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$flutter_dir/bin:$PATH"

flutter --version
flutter precache --ios
flutter pub get --enforce-lockfile

# Xcode Cloud handles the build/archive and signing later. The Runner already uses SwiftPM.
# AdMob OAuth client: optional on iOS (it imports the credential from the Mac),
# passed when the Xcode Cloud workflow defines it.
admob_defines=()
if [[ -n "${ADMOB_OAUTH_CLIENT_ID:-}" && -n "${ADMOB_OAUTH_CLIENT_SECRET:-}" ]]; then
  admob_defines=(
    --dart-define=ADMOB_OAUTH_CLIENT_ID="$ADMOB_OAUTH_CLIENT_ID"
    --dart-define=ADMOB_OAUTH_CLIENT_SECRET="$ADMOB_OAUTH_CLIENT_SECRET"
  )
elif [[ -n "${ADMOB_OAUTH_CLIENT_ID:-}${ADMOB_OAUTH_CLIENT_SECRET:-}" ]]; then
  echo "Set both ADMOB_OAUTH_CLIENT_ID and ADMOB_OAUTH_CLIENT_SECRET, or neither" >&2
  exit 1
fi
flutter build ios --release --config-only --no-codesign --no-pub ${admob_defines[@]+"${admob_defines[@]}"}
for generated in \
  ios/Flutter/Generated.xcconfig \
  ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage/Package.swift; do
  if [[ ! -s "$generated" ]]; then
    echo "Missing generated iOS configuration: $generated" >&2
    exit 1
  fi
done
