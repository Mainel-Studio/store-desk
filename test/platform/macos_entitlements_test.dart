import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// El enlace de AdMob recibe la vuelta de Google en 127.0.0.1: el sandbox de
// macOS necesita `network.server` en Debug y en Release (spec
// admob-enlace-arreglos, CA3).
void main() {
  for (final name in ['DebugProfile', 'Release']) {
    test('$name.entitlements permite el servidor local', () {
      final xml = File('macos/Runner/$name.entitlements').readAsStringSync();
      expect(
          RegExp(r'<key>com\.apple\.security\.network\.server</key>\s*<true/>')
              .hasMatch(xml),
          isTrue);
    });
  }
}
