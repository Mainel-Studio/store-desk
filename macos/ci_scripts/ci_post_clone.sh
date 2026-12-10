#!/bin/bash

set -e
set -o pipefail

echo "=== Environment ==="
cd "$CI_PRIMARY_REPOSITORY_PATH"
pwd
xcodebuild -version

echo "=== Installing Flutter ==="
git clone https://github.com/flutter/flutter.git \
  --depth 1 \
  --branch stable \
  "$HOME/flutter"

export PATH="$HOME/flutter/bin:$PATH"

flutter --version

echo "=== Downloading macOS artifacts ==="
flutter precache --macos

echo "=== Installing Flutter dependencies ==="
flutter pub get

echo "=== Generating macOS build configuration ==="
# AdMob OAuth client (Desktop type): Xcode Cloud secret environment variables.
: "${ADMOB_OAUTH_CLIENT_ID:?Set ADMOB_OAUTH_CLIENT_ID in the Xcode Cloud workflow}"
: "${ADMOB_OAUTH_CLIENT_SECRET:?Set ADMOB_OAUTH_CLIENT_SECRET in the Xcode Cloud workflow}"
flutter build macos --release --config-only \
  --dart-define=ADMOB_OAUTH_CLIENT_ID="$ADMOB_OAUTH_CLIENT_ID" \
  --dart-define=ADMOB_OAUTH_CLIENT_SECRET="$ADMOB_OAUTH_CLIENT_SECRET"

echo "=== Post-clone completed successfully ==="
