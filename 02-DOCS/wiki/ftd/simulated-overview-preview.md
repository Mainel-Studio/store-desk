---
author: manelfera
branch: main
status: done
---
# Simulated overview preview

## Intent

Open the Windows preview with populated App Store and Google Play overview cards.

## Scope

Use synthetic publication status, downloads, gross revenue, and ratings for Demo Notes and Demo Focus. Keep the preview in memory and use a local refresher.

## Checklist

- [x] Build the preview and verify the Overview renders the sample metrics.
- [x] Launch the rebuilt Windows preview.

- [x] Build and launch the repository demo entry point.
- [x] Document the run and build commands in the README.

## Evidence

Dart analysis found no issues. The preview widget test passed with the versioned entry point, and the Windows profile build succeeded. The Store Desk process opened a main window. The rsc risk command could not read its local cache in the sandbox.

## Next

Use the demo commands in the repository README to run or build the preview.
