import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

const _pulseA = AppleApp('111', 'Orbit Notes', 'com.example.orbit');
const _pulseG = GoogleApp('com.example.orbit', 'Orbit Notes');
const _tilesA = AppleApp('222', 'Pixel Garden', 'com.example.pixel');
const _tilesG = GoogleApp('com.example.pixel.android', 'Pixel Garden');
const _onlyG = GoogleApp('com.example.droid', '');

/// Genera ids previsibles: n1, n2...
String Function() _ids() {
  var n = 0;
  return () => 'n${++n}';
}

ImportChoice _pick(ImportCandidate c, {bool merge = true}) =>
    ImportChoice(c, selected: true, acceptMerge: merge);

void main() {
  group('buildCandidates', () {
    test('CA-2: mismo identificador → una app con unión sugerida', () {
      final cs = buildCandidates(const [], const [_pulseA], const [_pulseG]);
      expect(cs, hasLength(1));
      expect(cs.single.apple?.id, '111');
      expect(cs.single.google?.packageName, 'com.example.orbit');
      expect(cs.single.suggested, isTrue);
      expect(cs.single.alreadyAdded, isFalse);
    });

    test('identificadores distintos → dos candidatos sin sugerencia', () {
      final cs = buildCandidates(const [], const [_tilesA], const [_tilesG]);
      expect(cs, hasLength(2));
      expect(cs.every((c) => !c.suggested), isTrue);
    });

    test('ordena por nombre y el nombre cae al paquete si no hay título', () {
      final cs =
          buildCandidates(const [], const [_tilesA, _pulseA], const [_onlyG]);
      expect(cs.map((c) => c.name),
          ['com.example.droid', 'Orbit Notes', 'Pixel Garden']);
    });

    test('CA-5: una app ya registrada aparece como ya añadida', () {
      const reg = LinkedApp(
          id: 'a',
          name: 'Pulse',
          appleAppId: '111',
          bundleId: 'com.example.orbit',
          googlePackage: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      expect(cs, hasLength(1));
      expect(cs.single.existing?.id, 'a');
      expect(cs.single.alreadyAdded, isTrue);
      expect(cs.single.suggested, isFalse);
    });

    test('CA-6: registrada solo con Apple + Google igual → completar esa', () {
      const reg = LinkedApp(
          id: 'a',
          name: 'Pulse',
          appleAppId: '111',
          bundleId: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      expect(cs, hasLength(1));
      expect(cs.single.existing?.id, 'a');
      expect(cs.single.suggested, isTrue);
      expect(cs.single.alreadyAdded, isFalse);
    });

    test('registrada solo con Google + Apple igual → completar esa', () {
      const reg =
          LinkedApp(id: 'g', name: 'Pulse', googlePackage: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      expect(cs, hasLength(1));
      expect(cs.single.existing?.id, 'g');
      expect(cs.single.suggested, isTrue);
      expect(cs.single.alreadyAdded, isFalse,
          reason: 'le falta la parte de Apple');
    });

    test('un paquete vacío guardado cuenta como sin Google', () {
      const reg = LinkedApp(
          id: 'a',
          name: 'Pulse',
          appleAppId: '111',
          bundleId: 'com.example.orbit',
          googlePackage: '');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      expect(cs, hasLength(1));
      expect(cs.single.suggested, isTrue);
      expect(cs.single.existing?.id, 'a');
    });

    test('no sugiere un Google que ya está unido a otra app', () {
      const reg = LinkedApp(
          id: 'x',
          name: 'Otra',
          appleAppId: '999',
          googlePackage: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      expect(cs.where((c) => c.suggested), isEmpty);
      expect(cs, hasLength(2));
      expect(cs.firstWhere((c) => c.google != null).alreadyAdded, isTrue,
          reason: 'ese Google ya está en la app x');
    });

    test('registrada en las dos, solo una tienda conectada → ya añadida', () {
      const reg = LinkedApp(
          id: 'a',
          name: 'Pulse',
          appleAppId: '111',
          googlePackage: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const []);
      expect(cs.single.alreadyAdded, isTrue);
    });
  });

  group('applyImport', () {
    test('CA-4: solo entran las marcadas', () {
      final cs = buildCandidates(const [], const [_pulseA, _tilesA], const []);
      final out = applyImport(const [], [
        ImportChoice(cs[0], selected: true, acceptMerge: true),
        ImportChoice(cs[1], selected: false, acceptMerge: true),
      ], _ids());
      expect(out.map((a) => a.name), ['Orbit Notes']);
      expect(out.single.appleAppId, '111');
      expect(out.single.bundleId, 'com.example.orbit');
      expect(out.single.id, 'n1');
    });

    test('unión aceptada → una app con las dos tiendas', () {
      final cs = buildCandidates(const [], const [_pulseA], const [_pulseG]);
      final out = applyImport(const [], [_pick(cs.single)], _ids());
      expect(out, hasLength(1));
      expect((out.single.appleAppId, out.single.googlePackage),
          ('111', 'com.example.orbit'));
    });

    test('CA-3: unión rechazada → dos apps separadas', () {
      final cs = buildCandidates(const [], const [_pulseA], const [_pulseG]);
      final out =
          applyImport(const [], [_pick(cs.single, merge: false)], _ids());
      expect(out, hasLength(2));
      expect(
          out.where((a) => a.appleAppId == '111').single.googlePackage, isNull);
      expect(
          out
              .where((a) => a.googlePackage == 'com.example.orbit')
              .single
              .appleAppId,
          isNull);
    });

    test('app solo de Google toma el paquete como nombre si no hay título', () {
      final cs = buildCandidates(const [], const [], const [_onlyG]);
      final out = applyImport(const [], [_pick(cs.single)], _ids());
      expect(out.single.name, 'com.example.droid');
      expect(out.single.googlePackage, 'com.example.droid');
    });

    test('CA-6: completar una registrada conserva id, precios y ajustes', () {
      const settings = PricingSettings(intensity: 42);
      const reg = LinkedApp(
          id: 'a',
          name: 'Mi Pulse',
          appleAppId: '111',
          bundleId: 'com.example.orbit',
          settings: settings,
          basePrices: {'apple:iap:1': 2.99});
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      final out = applyImport(const [reg], [_pick(cs.single)], _ids());
      expect(out, hasLength(1));
      final a = out.single;
      expect(a.id, 'a');
      expect(a.name, 'Mi Pulse');
      expect(a.googlePackage, 'com.example.orbit');
      expect(a.appleAppId, '111');
      expect(a.settings.intensity, 42);
      expect(a.basePrices, {'apple:iap:1': 2.99});
    });

    test(
        'completar rechazado → la registrada sigue igual y Google entra aparte',
        () {
      const reg = LinkedApp(
          id: 'a',
          name: 'Pulse',
          appleAppId: '111',
          bundleId: 'com.example.orbit');
      final cs = buildCandidates(const [reg], const [_pulseA], const [_pulseG]);
      final out =
          applyImport(const [reg], [_pick(cs.single, merge: false)], _ids());
      expect(out, hasLength(2));
      expect(out.first.id, 'a');
      expect(out.first.googlePackage, isNull);
      expect(out.last.googlePackage, 'com.example.orbit');
    });

    test('CA-5: importar dos veces no duplica', () {
      final ids = _ids();
      var apps = <LinkedApp>[];
      for (var i = 0; i < 2; i++) {
        final cs = buildCandidates(
            apps, const [_pulseA, _tilesA], const [_pulseG, _tilesG]);
        apps = applyImport(apps, [for (final c in cs) _pick(c)], ids);
      }
      expect(apps, hasLength(3));
    });

    test('las apps registradas que no llegan se conservan', () {
      const old = LinkedApp(id: 'z', name: 'Retirada', appleAppId: '000');
      final out = applyImport(const [old], const [], _ids());
      expect(out.single.id, 'z');
    });
  });

  group('mergeApps', () {
    const apple = LinkedApp(
        id: 'a',
        name: 'Pulse iOS',
        appleAppId: '111',
        bundleId: 'com.example.orbit',
        settings: PricingSettings(intensity: 30),
        basePrices: {'apple:iap:1': 1.99});
    const google = LinkedApp(
        id: 'g',
        name: 'Pulse Android',
        googlePackage: 'com.example.orbit.android',
        settings: PricingSettings(intensity: 80),
        basePrices: {'google:iap:x:buy': 2.49});

    test('CA-7: conserva id, nombre y ajustes de origen; junta precios', () {
      final m = mergeApps(apple, google);
      expect(m.id, 'a');
      expect(m.name, 'Pulse iOS');
      expect(m.settings.intensity, 30);
      expect(m.appleAppId, '111');
      expect(m.bundleId, 'com.example.orbit');
      expect(m.googlePackage, 'com.example.orbit.android');
      expect(m.basePrices, {'apple:iap:1': 1.99, 'google:iap:x:buy': 2.49});
    });

    test('desde Google también funciona', () {
      final m = mergeApps(google, apple);
      expect(m.id, 'g');
      expect(m.appleAppId, '111');
      expect(m.settings.intensity, 80);
    });

    test('canMerge exige una tienda distinta en cada una', () {
      expect(canMerge(apple, google), isTrue);
      expect(
          canMerge(const LinkedApp(id: 'a1', name: 'a1', appleAppId: '1'),
              const LinkedApp(id: 'a2', name: 'a2', appleAppId: '2')),
          isFalse);
      expect(
          canMerge(const LinkedApp(id: 'g1', name: 'g1', googlePackage: 'p'),
              const LinkedApp(id: 'g2', name: 'g2', googlePackage: 'q')),
          isFalse);
      expect(canMerge(apple, apple), isFalse);
      expect(canMerge(mergeApps(apple, google), google), isFalse);
    });

    test('mergeLosesSettings avisa solo si la otra tiene ajustes propios', () {
      expect(mergeLosesSettings(apple, google), isTrue);
      expect(
          mergeLosesSettings(
              apple, const LinkedApp(id: 'n', name: 'n', googlePackage: 'p')),
          isFalse);
    });

    test('unir rechaza apps incompatibles', () {
      expect(() => mergeApps(apple, apple), throwsArgumentError);
    });
  });

  group('splitApp', () {
    const both = LinkedApp(
        id: 'a',
        name: 'Pulse',
        appleAppId: '111',
        bundleId: 'com.example.orbit',
        googlePackage: 'com.example.orbit',
        settings: PricingSettings(intensity: 55),
        basePrices: {'apple:iap:1': 1.99, 'google:sub:s:base': 4.99});

    test('CA-8: la original queda con Apple; la nueva se lleva Google', () {
      final (apple, google) = splitApp(both, 'n1');
      expect(apple.id, 'a');
      expect(apple.googlePackage, isNull);
      expect(apple.appleAppId, '111');
      expect(apple.basePrices, {'apple:iap:1': 1.99});
      expect(apple.settings.intensity, 55);

      expect(google.id, 'n1');
      expect(google.appleAppId, isNull);
      expect(google.bundleId, isNull);
      expect(google.googlePackage, 'com.example.orbit');
      expect(google.basePrices, {'google:sub:s:base': 4.99});
      expect(google.settings.intensity, 55);
      expect(google.name, 'Pulse');
    });

    test('separar una app de una sola tienda es un error', () {
      expect(
          () => splitApp(
              const LinkedApp(id: 'x', name: 'x', appleAppId: '1'), 'n'),
          throwsArgumentError);
    });
  });

  group('unir y separar con cualquier tienda', () {
    const apple = LinkedApp(
        id: 'a', name: 'Store Desk', appleAppId: '111', bundleId: 'com.x');
    const ms = LinkedApp(
        id: 'm',
        name: 'Otro nombre',
        microsoftStoreId: '9N1',
        basePrices: {'microsoft:app:x': 2.0});
    const google = LinkedApp(id: 'g', name: 'G', googlePackage: 'com.x');

    test('Apple con Microsoft, desde cualquiera de las dos', () {
      expect(canMerge(apple, ms), isTrue);
      expect(canMerge(ms, apple), isTrue);
      final m = mergeApps(ms, apple);
      expect(m.id, 'm');
      expect(m.appleAppId, '111');
      expect(m.bundleId, 'com.x');
      expect(m.microsoftStoreId, '9N1');
      expect(m.linkedStores, [Store.apple, Store.microsoft]);
    });

    test('una app de dos tiendas se une con la tercera', () {
      final ag = mergeApps(apple, google);
      expect(missingStores(ag), [Store.microsoft]);
      expect(canMerge(ag, ms), isTrue);
      final all = mergeApps(ms, ag);
      expect(all.linkedStores, Store.values);
      expect(missingStores(all), isEmpty);
    });

    test('no se unen si comparten alguna tienda', () {
      final ag = mergeApps(apple, google);
      expect(canMerge(ag, apple.copyWith(name: 'x')), isFalse);
      expect(canMerge(ag, const LinkedApp(id: 'e', name: 'vacía')), isFalse);
    });

    test('separar Microsoft deja el resto en la original', () {
      final all = mergeApps(mergeApps(apple, google), ms);
      final (rest, gone) = splitApp(all, 'n', store: Store.microsoft);
      expect(rest.linkedStores, [Store.apple, Store.google]);
      expect(rest.basePrices, isEmpty);
      expect(gone.id, 'n');
      expect(gone.linkedStores, [Store.microsoft]);
      expect(gone.basePrices, {'microsoft:app:x': 2.0});
    });

    test('separar Apple se lleva también el bundle id', () {
      final am = mergeApps(apple, ms);
      final (rest, gone) = splitApp(am, 'n', store: Store.apple);
      expect(rest.appleAppId, isNull);
      expect(rest.bundleId, isNull);
      expect(rest.microsoftStoreId, '9N1');
      expect(gone.appleAppId, '111');
      expect(gone.bundleId, 'com.x');
    });

    test('separar una tienda en la que no está es un error', () {
      expect(() => splitApp(mergeApps(apple, ms), 'n', store: Store.google),
          throwsArgumentError);
    });
  });

  group('replaceAfterMerge / replaceAfterSplit', () {
    test('unir quita la otra y deja la unida en el sitio de la de origen', () {
      const a = LinkedApp(id: 'a', name: 'A', appleAppId: '1');
      const b = LinkedApp(id: 'b', name: 'B');
      const g = LinkedApp(id: 'g', name: 'G', googlePackage: 'p');
      final out = replaceAfterMerge(const [a, b, g], mergeApps(a, g), 'g');
      expect(out.map((x) => x.id), ['a', 'b']);
      expect(out.first.googlePackage, 'p');
    });

    test('separar deja la nueva justo detrás de la original', () {
      const a =
          LinkedApp(id: 'a', name: 'A', appleAppId: '1', googlePackage: 'p');
      const b = LinkedApp(id: 'b', name: 'B');
      final out = replaceAfterSplit(const [a, b], splitApp(a, 'n'));
      expect(out.map((x) => x.id), ['a', 'n', 'b']);
    });
  });

  group('Microsoft Store al recuperar', () {
    const ms = MicrosoftApp(id: '9N1', name: 'orbit notes ');
    const other = MicrosoftApp(id: '9N2', name: 'Solo Windows');

    test('se propone unida a la app que se llama igual', () {
      final cs = buildCandidates(
          const [], const [_pulseA], const [_pulseG], const [ms, other]);
      final orbit = cs.firstWhere((c) => c.apple != null);
      expect(orbit.google, isNotNull);
      expect(orbit.microsoft?.id, '9N1');
      expect(orbit.suggested, isTrue);
      final solo = cs.firstWhere((c) => c.microsoft?.id == '9N2');
      expect(solo.apple, isNull);
      expect(solo.name, 'Solo Windows');

      final apps =
          applyImport(const [], [for (final c in cs) _pick(c)], _ids());
      expect(apps.map((a) => (a.name, a.microsoftStoreId)),
          [('Orbit Notes', '9N1'), ('Solo Windows', '9N2')]);
      expect(apps.first.googlePackage, 'com.example.orbit');
    });

    test('separadas: cada tienda en su app', () {
      final cs =
          buildCandidates(const [], const [_pulseA], const [], const [ms]);
      final apps = applyImport(
          const [], [for (final c in cs) _pick(c, merge: false)], _ids());
      expect(apps.map((a) => (a.appleAppId, a.microsoftStoreId)),
          [('111', null), (null, '9N1')]);
    });

    test('completa una app registrada con su nombre, y no la repite', () {
      const reg = LinkedApp(id: 'r', name: 'Orbit Notes', appleAppId: '111');
      final cs =
          buildCandidates(const [reg], const [_pulseA], const [], const [ms]);
      final c = cs.single;
      expect(c.existing?.id, 'r');
      expect(c.alreadyAdded, isFalse);
      final apps = applyImport(const [reg], [_pick(c)], _ids());
      expect(apps.single.microsoftStoreId, '9N1');

      final again =
          buildCandidates(apps, const [_pulseA], const [], const [ms]);
      expect(again.single.alreadyAdded, isTrue);
    });
  });
}
