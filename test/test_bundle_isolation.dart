import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs after each test file in `all_tests_bundle.dart` (see
/// scripts/generate_test_bundle.py) to undo global state that a separate
/// `flutter test` process per file used to reset for free.
Future<void> resetBetweenTestFiles() async {
  // Cached asset futures belong to the fake-async zone of the widget test
  // that first loaded them; reused by a later file they never complete.
  rootBundle.clear();
  // Window size, locale and platform a file set without undoing them. The
  // locale goes back to what flutter_test_config.dart sets: Spanish.
  final binding = TestWidgetsFlutterBinding.instance;
  binding.platformDispatcher.clearAllTestValues();
  binding.platformDispatcher.localesTestValue = const [Locale('es')];
  for (final view in binding.platformDispatcher.views) {
    view.reset();
  }
  debugDefaultTargetPlatformOverride = null;
}
