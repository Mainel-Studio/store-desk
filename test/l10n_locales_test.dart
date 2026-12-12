import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/l10n_locales.dart';
import 'package:store_desk_core/store_desk_core.dart';

void main() {
  test('idioma con país, sin país y con escritura', () {
    expect(localeNameIn('es', 'es-ES'), 'Español (España)');
    expect(localeNameIn('en', 'es-ES'), 'Spanish (Spain)');
    expect(localeNameIn('es', 'ja'), 'Japonés');
    expect(localeNameIn('es', 'es-419'), 'Español (Latinoamérica)');
    expect(localeNameIn('en', 'zh-Hans'), 'Chinese (Simplified)');
  });

  test('un código desconocido se devuelve tal cual', () {
    expect(localeNameIn('es', 'xx-YY'), 'xx-YY');
  });

  test('todos los idiomas de las dos tiendas tienen nombre', () {
    for (final ui in ['es', 'en']) {
      for (final code in {...kAppleListingLocales, ...kGoogleListingLocales}) {
        final name = localeNameIn(ui, code);
        expect(name, isNot(code), reason: '$code en $ui');
        // El país también se conoce: no queda su código entre paréntesis.
        final region = code.contains('-') ? code.split('-')[1] : null;
        if (region != null) {
          expect(name, isNot(endsWith('($region)')), reason: '$code en $ui');
        }
      }
    }
  });
}
