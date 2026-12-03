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
flutter build macos --release --config-only

echo "=== Post-clone completed successfully ==="
