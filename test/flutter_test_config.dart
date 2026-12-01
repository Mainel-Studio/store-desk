import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Widget tests read the Spanish UI: macOS in Spanish, so «System» language
/// resolves to Spanish. Tests that check English set the language themselves.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localesTestValue = const [Locale('es')];
  await testMain();
}
