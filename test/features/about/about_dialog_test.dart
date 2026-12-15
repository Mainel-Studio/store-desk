import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/about/about_dialog.dart';

void main() {
  test('la versión del menú se lee con o sin compilación', () {
    expect(DeskVersion.fromArguments({'version': '1.0.2', 'build': '1'}).label,
        '1.0.2 (1)');
    expect(DeskVersion.fromArguments({'version': '1.0.2'}).label, '1.0.2');
    expect(DeskVersion.fromArguments(null).label, '');
  });
}
