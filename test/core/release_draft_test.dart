import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Borrador de versión (spec gestion-de-versiones, fase 2, CA-8): vive solo
// en el archivo local y sigue a la app al quitarla, unirla y separarla.

ReleaseDraft _both() => ReleaseDraft(
      versionString: '2.3.0',
      applePlatform: 'IOS',
      appleBuildId: 'build-77',
      appleBuildVersion: '77',
      appleReleaseType: 'SCHEDULED',
      appleEarliestReleaseDate: DateTime.utc(2026, 12, 20, 8),
      applePhased: true,
      google: true,
      googleVersionCodes: const ['43'],
      googleName: '43 (2.3.0)',
      googleNotes: const {'es-ES': 'Novedades.'},
    );

ReleaseDraft _appleOnly(String v) =>
    ReleaseDraft(versionString: v, applePlatform: 'IOS');
ReleaseDraft _googleOnly(String v) => ReleaseDraft(
    versionString: v, google: true, googleVersionCodes: const ['9']);

void main() {
  test('JSON de ida y vuelta conserva todo', () {
    final back = ReleaseDraft.fromJson(_both().toJson());
    expect(back.toJson(), _both().toJson());
    expect(back.appleEarliestReleaseDate, DateTime.utc(2026, 12, 20, 8));
    expect(back.apple, isTrue);
    expect(back.google, isTrue);
  });

  test('un borrador mínimo no escribe campos vacíos', () {
    expect(
        ReleaseDraft(versionString: '1.0').toJson(), {'versionString': '1.0'});
  });

  test('copyWith puede poner un campo a null', () {
    final d =
        _both().copyWith(applePhased: () => null, appleBuildId: () => null);
    expect(d.applePhased, isNull);
    expect(d.appleBuildId, isNull);
    expect(d.googleName, '43 (2.3.0)');
  });

  test('appleOnly y googleOnly reparten las tiendas', () {
    final a = _both().appleOnly!;
    expect(a.google, isFalse);
    expect(a.appleBuildId, 'build-77');
    final g = _both().googleOnly!;
    expect(g.apple, isFalse);
    expect(g.googleVersionCodes, ['43']);
    expect(_appleOnly('1').googleOnly, isNull);
    expect(_googleOnly('1').appleOnly, isNull);
  });

  group('en LocalData', () {
    test('sobrevive al JSON; un archivo viejo carga sin borradores', () {
      final d = LocalData(releaseDrafts: {'a1': _both()});
      final back = LocalData.fromJson(d.toJson());
      expect(back.releaseDrafts['a1']!.toJson(), _both().toJson());
      final old = const LocalData().toJson();
      expect(old.containsKey('releaseDrafts'), isFalse);
      expect(LocalData.fromJson(old).releaseDrafts, isEmpty);
    });

    test('quitar la app quita su borrador', () {
      final d = LocalData(
        apps: const [LinkedApp(id: 'a1', name: 'A')],
        releaseDrafts: {'a1': _both()},
      ).deleteApp('a1');
      expect(d.releaseDrafts, isEmpty);
    });

    test('unir: gana la que queda y la otra tienda se suma', () {
      final moved = LocalData(releaseDrafts: {'g1': _googleOnly('2.0')})
          .mergeListingData('a1', 'g1');
      expect(moved.releaseDrafts.keys, ['a1']);
      expect(moved.releaseDrafts['a1']!.google, isTrue);

      final summed = LocalData(releaseDrafts: {
        'a1': _appleOnly('3.0'),
        'g1': _googleOnly('2.0'),
      }).mergeListingData('a1', 'g1');
      final d = summed.releaseDrafts['a1']!;
      expect(d.versionString, '3.0', reason: 'el número de la que queda');
      expect(d.apple, isTrue);
      expect(d.googleVersionCodes, ['9']);

      final kept = LocalData(releaseDrafts: {
        'a1': _both(),
        'g1': _googleOnly('2.0'),
      }).mergeListingData('a1', 'g1');
      expect(kept.releaseDrafts['a1']!.googleVersionCodes, ['43']);
    });

    test('separar: App Store se queda, Google pasa a la app nueva', () {
      final d = LocalData(releaseDrafts: {'a1': _both()})
          .splitListingData('a1', 'n1');
      expect(d.releaseDrafts['a1']!.google, isFalse);
      expect(d.releaseDrafts['a1']!.appleBuildId, 'build-77');
      expect(d.releaseDrafts['n1']!.apple, isFalse);
      expect(d.releaseDrafts['n1']!.googleName, '43 (2.3.0)');

      final onlyApple = LocalData(releaseDrafts: {'a1': _appleOnly('1')})
          .splitListingData('a1', 'n1');
      expect(onlyApple.releaseDrafts.keys, ['a1']);
    });

    test('cambiar la selección o los accesos conserva el borrador', () {
      final d = LocalData(releaseDrafts: {'a1': _both()});
      expect(d.withSelection('a1', null).releaseDrafts.keys, ['a1']);
      expect(d.withReportAccess(appleVendorNumber: '1').releaseDrafts.keys,
          ['a1']);
    });
  });
}
