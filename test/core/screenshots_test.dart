import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/test_images.dart';

// Biblioteca y borrador de capturas (spec gestion-de-versiones, fase 5, T12).

LibraryImage _img(String id, {int w = 1290, int h = 2796}) => LibraryImage(
      id: id,
      fileName: '$id.png',
      format: 'png',
      width: w,
      height: h,
      fileSize: 1000,
      hasAlpha: false,
      addedAt: DateTime.utc(2026, 12, 10),
    );

const _appleSlot =
    ShotSlot(Store.apple, 'es-ES', 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE');
const _googleSlot = ShotSlot(Store.google, 'es-ES', 'phoneScreenshots');

AppScreenshots _shots() => AppScreenshots(
      library: [_img('a'), _img('b')],
      draft: {
        _appleSlot: const ['a', 'b'],
        _googleSlot: const ['b'],
      },
      appleAssets: const {'a': 'asset-a'},
    );

void main() {
  group('readImageHeader', () {
    test('PNG: medidas y alfa por tipo de color o por tRNS', () {
      final plain = readImageHeader(testPng(1290, 2796))!;
      expect([plain.format, plain.width, plain.height, plain.hasAlpha],
          ['png', 1290, 2796, false]);
      expect(readImageHeader(testPng(10, 20, alpha: true))!.hasAlpha, isTrue);
      expect(readImageHeader(testPng(10, 20, trns: true))!.hasAlpha, isTrue);
    });

    test('JPEG: medidas del SOF', () {
      final j = readImageHeader(testJpeg(2048, 2732))!;
      expect([j.format, j.width, j.height, j.hasAlpha],
          ['jpeg', 2048, 2732, false]);
    });

    test('otro formato o un fichero cortado: null', () {
      expect(
          readImageHeader(Uint8List.fromList('GIF89a....'.codeUnits)), isNull);
      expect(readImageHeader(testPng(10, 10).sublist(0, 20)), isNull);
    });
  });

  group('AppScreenshots', () {
    test('JSON de ida y vuelta', () {
      final back = AppScreenshots.fromJson(_shots().toJson());
      expect(back.toJson(), _shots().toJson());
      expect(back.draft[_appleSlot], ['a', 'b']);
      expect(ShotSlot.parse(_googleSlot.toKeyString()), _googleSlot);
    });

    test('la misma imagen no se guarda dos veces', () {
      expect(_shots().withImage(_img('a')).library, hasLength(2));
      expect(_shots().withImage(_img('c')).library, hasLength(3));
    });

    test('quitar una imagen la saca de todas las ranuras', () {
      final s = _shots().withoutImage('b');
      expect(s.library.map((i) => i.id), ['a']);
      expect(s.draft[_appleSlot], ['a']);
      expect(s.draft[_googleSlot], isEmpty);
    });

    test('una ranura vacía es un cambio; quitarla la deja sin tocar', () {
      expect(
          _shots().withSlot(_googleSlot, const []).draft[_googleSlot], isEmpty);
      expect(_shots().withoutSlot(_googleSlot).draft.containsKey(_googleSlot),
          isFalse);
    });
  });

  group('en LocalData', () {
    test('sobrevive al JSON; un archivo viejo carga sin capturas', () {
      final d = LocalData(screenshots: {'a1': _shots()});
      expect(LocalData.fromJson(d.toJson()).screenshots['a1']!.toJson(),
          _shots().toJson());
      expect(
          LocalData.fromJson(const LocalData().toJson()).screenshots, isEmpty);
    });

    test('quitar la app quita sus capturas', () {
      final d = LocalData(
        apps: const [LinkedApp(id: 'a1', name: 'A')],
        screenshots: {'a1': _shots()},
      ).deleteApp('a1');
      expect(d.screenshots, isEmpty);
    });

    test('unir: gana la que queda y se suman imágenes, ranuras y assets', () {
      final other = AppScreenshots(
        library: [_img('a'), _img('c')],
        draft: {
          _appleSlot: const ['c'],
          const ShotSlot(Store.google, 'en-US', 'phoneScreenshots'): const [
            'c'
          ],
        },
        appleAssets: const {'c': 'asset-c'},
      );
      final m = LocalData(screenshots: {'a1': _shots(), 'g1': other})
          .mergeListingData('a1', 'g1')
          .screenshots;
      expect(m.keys, ['a1']);
      final s = m['a1']!;
      expect(s.library.map((i) => i.id), ['a', 'b', 'c']);
      expect(s.draft[_appleSlot], ['a', 'b'], reason: 'la que queda gana');
      expect(s.draft, hasLength(3));
      expect(s.appleAssets, {'a': 'asset-a', 'c': 'asset-c'});
    });

    test('separar: la biblioteca va a las dos; App Store se queda, Google pasa',
        () {
      final d = LocalData(screenshots: {'a1': _shots()})
          .splitListingData('a1', 'n1')
          .screenshots;
      expect(d['a1']!.draft.keys, [_appleSlot]);
      expect(d['a1']!.appleAssets, {'a': 'asset-a'});
      expect(d['n1']!.draft.keys, [_googleSlot]);
      expect(d['n1']!.appleAssets, isEmpty);
      expect(d['n1']!.library, hasLength(2));
    });
  });

  test('dispositivos de App Store: obligatorios primero, antiguos aparte', () {
    AppleShotGroup g(String id, String platform, String? dc) => AppleShotGroup(
        id: id, platform: platform, displayClass: dc, maxCount: 10, specs: []);
    final old = g('HB', 'IPHONE_APP_STORE', 'IPHONE_HOME_BUTTON_LARGE_DISPLAY');
    final large =
        g('DIL', 'IPHONE_APP_STORE', 'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY');
    final ipad = g('IPAD', 'IPAD_APP_STORE', 'IPAD_13_DISPLAY');
    final ipad11 = g('IPAD11', 'IPAD_APP_STORE', 'IPAD_11_DISPLAY');
    final duo = g('DUO_OUTER', 'IPHONE_APP_STORE', 'IPHONE_DUO');
    final medium =
        g('DIM', 'IPHONE_APP_STORE', 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY');
    final mac = g('MAC', 'MAC_APP_STORE', 'DEFAULT');

    expect([medium, ipad, mac].every((x) => x.required), isTrue);
    expect([large, duo, old, ipad11].any((x) => x.required), isFalse);
    expect([old, ipad11].any((x) => x.main), isFalse);
    expect([large, duo, mac].every((x) => x.main), isTrue);
    expect(
        sortAppleShotGroups([old, large, ipad11, ipad, duo, medium])
            .map((x) => x.id),
        ['DIM', 'IPAD', 'DIL', 'DUO_OUTER', 'HB', 'IPAD11']);
  });
}
