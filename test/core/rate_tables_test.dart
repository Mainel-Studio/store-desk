import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/core/countries.dart';
import 'package:store_desk/src/core/pricing_engine.dart';
import 'package:store_desk/src/core/rate_tables.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/models.dart';

final _day1 = DateTime(2026, 12, 1);
final _day2 = DateTime(2026, 12, 2);

Country _country(String iso2) => kCountries.firstWhere((c) => c.iso2 == iso2);

LocalData _withTable() => const LocalData().createRateTable(
      id: 'wb',
      name: 'Banco Mundial 2025',
      source: 'ICP 2025',
      plr: {'MX': 0.5},
      fx: {'MXN': 18.0},
      now: _day1,
    );

void main() {
  group('migración de los valores de Ajustes', () {
    test('CA-1: valores editados pasan a «Personalizada» v1 por defecto', () {
      final mx = _country('MX');
      final data = LocalData.fromJson({
        'plrOverrides': {'MX': 0.45, 'US': 1.0},
        'fxOverrides': {'MXN': 19.5},
      });
      expect(data.rateTables, hasLength(1));
      final t = data.rateTables.single;
      expect(t.id, kCustomRateTableId);
      expect(t.name, 'Personalizada');
      expect(t.versions.single.number, 1);
      // US = 1.0 es el valor de fábrica: no cuenta como editado.
      expect(t.versions.single.plr, {'MX': 0.45});
      expect(t.versions.single.fx, {'MXN': 19.5});
      expect(data.defaultRateTableId, kCustomRateTableId);
      final rates = data.ratesFor(null);
      expect(rates.plrFor(mx), 0.45);
      expect(rates.fxFor('MXN'), 19.5);
    });

    test('CA-1: basta con haber editado solo índices o solo tipos de cambio',
        () {
      final onlyPlr = LocalData.fromJson({
        'plrOverrides': {'MX': 0.45},
        'fxOverrides': <String, Object>{},
      });
      expect(onlyPlr.ratesFor(null).plr, {'MX': 0.45});
      final onlyFx = LocalData.fromJson({
        'plrOverrides': <String, Object>{},
        'fxOverrides': {'MXN': 19.5},
      });
      expect(onlyFx.ratesFor(null).fx, {'MXN': 19.5});
    });

    test('un JSON editado a mano no mete valores imposibles ni tablas vacías',
        () {
      final data = LocalData.fromJson({
        'rateTables': [
          {
            'id': 'a',
            'name': 'A',
            'versions': [
              {
                'number': 1,
                'date': '2026-12-01T00:00:00.000',
                'plr': {'MX': -1, 'BR': 0.4, 'AR': 'x'},
                'fx': {'MXN': 0},
              }
            ],
          },
          {'id': 'a', 'name': 'Repetida', 'versions': []},
          {'id': 'vacia', 'name': 'Vacía', 'versions': []},
        ],
        'defaultRateTableId': 'vacia',
      });
      expect(data.rateTables.map((t) => t.name), ['A']);
      expect(data.rateTable('a')!.latest.plr, {'BR': 0.4});
      expect(data.rateTable('a')!.latest.fx, isEmpty);
      expect(data.defaultRateTableId, kBuiltInRateTableId);
    });

    test('CA-2: sin valores editados solo existe la integrada', () {
      final data = LocalData.fromJson({
        'plrOverrides': {'US': 1.0},
        'fxOverrides': <String, Object>{},
      });
      expect(data.rateTables, isEmpty);
      expect(data.defaultRateTableId, kBuiltInRateTableId);
      expect(data.ratesFor(null).tableId, kBuiltInRateTableId);
      expect(data.ratesFor(null).version, 0);
    });

    test('con tablas guardadas, las claves antiguas se ignoran al leer', () {
      final saved = _withTable().toJson();
      saved['plrOverrides'] = {'MX': 0.1};
      final back = LocalData.fromJson(saved);
      expect(back.rateTables.single.id, 'wb');
      expect(back.ratesFor('wb').plrFor(_country('MX')), 0.5);
    });

    test('toJson sigue escribiendo las claves antiguas de la tabla por defecto',
        () {
      final data = _withTable().setDefaultRateTable('wb');
      final j = data.toJson();
      expect(j['plrOverrides'], {'MX': 0.5});
      expect(j['fxOverrides'], {'MXN': 18.0});
    });

    test('ida y vuelta por JSON conserva tablas, versiones y por defecto', () {
      final data = _withTable()
          .saveRateVersion('wb', plr: {'MX': 0.55}, fx: {}, now: _day2)
          .setDefaultRateTable('wb');
      final back = LocalData.fromJson(data.toJson());
      final t = back.rateTables.single;
      expect(t.name, 'Banco Mundial 2025');
      expect(t.source, 'ICP 2025');
      expect(t.versions.map((v) => v.number), [1, 2]);
      expect(t.versions.last.date, _day2);
      expect(t.versions.first.plr, {'MX': 0.5});
      expect(back.defaultRateTableId, 'wb');
    });
  });

  group('versiones', () {
    test('CA-3: guardar un cambio crea la versión 2 y conserva la 1', () {
      final data = _withTable().saveRateVersion('wb',
          plr: {'MX': 0.6}, fx: {'MXN': 18.0}, now: _day2);
      final t = data.rateTable('wb')!;
      expect(t.versions, hasLength(2));
      expect(t.latest.number, 2);
      expect(t.latest.date, _day2);
      expect(t.versions.first.plr, {'MX': 0.5});
      expect(data.ratesFor('wb').version, 2);
      expect(data.ratesFor('wb').plrFor(_country('MX')), 0.6);
    });

    test('CA-3: cambiar solo un tipo de cambio o añadir un código es cambio',
        () {
      final fxOnly = _withTable().saveRateVersion('wb',
          plr: {'MX': 0.5}, fx: {'MXN': 19.0}, now: _day2);
      expect(fxOnly.rateTable('wb')!.versions, hasLength(2));
      final added = _withTable().saveRateVersion('wb',
          plr: {'MX': 0.5, 'BR': 0.3}, fx: {'MXN': 18.0}, now: _day2);
      expect(added.rateTable('wb')!.versions, hasLength(2));
    });

    test('restaurar: guardar la v1 otra vez crea la v3 igual que la v1', () {
      var data = _withTable()
          .saveRateVersion('wb', plr: {'MX': 0.6}, fx: {}, now: _day2);
      final v1 = data.ratesOfVersion('wb', 1);
      expect(v1.version, 1);
      data = data.saveRateVersion('wb', plr: v1.plr, fx: v1.fx, now: _day2);
      expect(data.ratesFor('wb').version, 3);
      expect(data.ratesFor('wb').plr, {'MX': 0.5});
      expect(data.ratesFor('wb').fx, {'MXN': 18.0});
    });

    test('CA-4: guardar sin cambios no crea versión', () {
      final data = _withTable();
      final again = data.saveRateVersion('wb',
          plr: {'MX': 0.5}, fx: {'MXN': 18.0}, now: _day2);
      expect(again.rateTable('wb')!.versions, hasLength(1));
    });

    test('los valores iguales a fábrica no se guardan', () {
      final data = _withTable().saveRateVersion('wb',
          plr: {'MX': 0.5, 'US': 1.0},
          fx: {'MXN': 18.0, 'USD': 1.0},
          now: _day2);
      expect(data.rateTable('wb')!.versions, hasLength(1));
    });

    test('CA-8: la integrada no admite versiones ni se borra', () {
      const data = LocalData();
      expect(
          () => data.saveRateVersion(kBuiltInRateTableId,
              plr: {'MX': 0.1}, fx: {}, now: _day1),
          throwsStateError);
      expect(() => data.deleteRateTable(kBuiltInRateTableId), throwsStateError);
    });
  });

  group('qué tabla usa cada app', () {
    test('CA-5: sin tabla elegida, la app usa la por defecto', () {
      final data = _withTable().setDefaultRateTable('wb');
      const settings = PricingSettings();
      final rates = data.ratesFor(settings.rateTableId);
      expect(rates.tableId, 'wb');
      expect(rates.tableName, 'Banco Mundial 2025');
      expect(rates.plrFor(_country('MX')), 0.5);
      expect(rates.fxFor('MXN'), 18.0);
      // Lo que la tabla no cambia viene de fábrica.
      expect(rates.plrFor(_country('BR')), _country('BR').plr);
      expect(rates.fxFor('EUR'), kFallbackFx['EUR']);
    });

    test('CA-6: con tabla elegida, cambiar la por defecto no la afecta', () {
      final data = _withTable()
          .createRateTable(
              id: 'b', name: 'B', source: '', plr: {}, fx: {}, now: _day1)
          .setDefaultRateTable('b');
      expect(data.ratesFor('wb').tableId, 'wb');
    });

    test('CA-7: borrar una tabla en uso devuelve sus apps a la por defecto',
        () {
      final data = _withTable()
          .createRateTable(
              id: 'b', name: 'B', source: '', plr: {}, fx: {}, now: _day1)
          .copyWith(apps: [
        const LinkedApp(id: 'x', name: 'X'),
        const LinkedApp(id: 'y', name: 'Y'),
        const LinkedApp(id: 'z', name: 'Z'),
      ]);
      final using = data.copyWith(apps: [
        data.apps[0]
            .copyWith(settings: const PricingSettings().withRateTable('wb')),
        data.apps[1],
        data.apps[2]
            .copyWith(settings: const PricingSettings().withRateTable('b')),
      ]);
      expect(using.appsUsingTable('wb').map((a) => a.name), ['X']);
      final after = using.deleteRateTable('wb');
      expect(after.rateTable('wb'), isNull);
      expect(after.apps.first.settings.rateTableId, isNull);
      expect(after.ratesFor(after.apps.first.settings.rateTableId).tableId,
          kBuiltInRateTableId);
      // Las que usaban otra tabla la conservan.
      expect(after.apps.last.settings.rateTableId, 'b');
    });

    test('elegir la integrada da los de fábrica aunque la por defecto sea otra',
        () {
      final data = _withTable().setDefaultRateTable('wb');
      final rates = data.ratesFor(kBuiltInRateTableId);
      expect(rates.isBuiltIn, isTrue);
      expect(rates.plrFor(_country('MX')), _country('MX').plr);
    });

    test('borrar la tabla por defecto no se permite', () {
      final data = _withTable().setDefaultRateTable('wb');
      expect(() => data.deleteRateTable('wb'), throwsStateError);
    });

    test('una tabla desconocida resuelve a la por defecto', () {
      final data = _withTable().setDefaultRateTable('wb');
      expect(data.ratesFor('gone').tableId, 'wb');
    });

    test('rateTableId viaja en los ajustes de la app y se puede quitar', () {
      final s = const PricingSettings().withRateTable('wb');
      expect(PricingSettings.fromJson(s.toJson()).rateTableId, 'wb');
      expect(s.withRateTable(null).rateTableId, isNull);
      expect(s.copyWith(intensity: 40).rateTableId, 'wb');
      const custom = PricingSettings(
          intensity: 30,
          minFactor: 0.5,
          maxFactor: 1.1,
          ending: 'r',
          googleExtendedLimit: true);
      final picked = custom.withRateTable('wb').toJson()..remove('rateTableId');
      expect(picked, custom.toJson());
    });
  });

  group('historial', () {
    test('CA-11: la entrada guarda nombre y versión como texto', () {
      final e = HistoryEntry(
        date: _day1,
        appId: 'x',
        productKey: 'k',
        productName: 'X · coins',
        store: Store.apple,
        changed: 1,
        failed: 0,
        details: const [],
        rateTableName: 'Banco Mundial 2025',
        rateTableVersion: 2,
      );
      final back = HistoryEntry.fromJson(e.toJson());
      expect(back.rateTableName, 'Banco Mundial 2025');
      expect(back.rateTableVersion, 2);
    });

    test('CA-11: las entradas antiguas no tienen tabla', () {
      final old = HistoryEntry.fromJson({
        'date': '2026-11-01T10:00:00.000',
        'appId': 'x',
        'store': 'apple',
      });
      expect(old.rateTableName, isNull);
      expect(old.rateTableVersion, isNull);
    });
  });

  group('CSV', () {
    test('CA-12: solo las líneas válidas, con el número de ignoradas', () {
      final r = parseRateLines(
        'MX;0.5\nzz;1\nBR;abc\nAR;0\nCL; 0,52 \n\n# nota\nus;1.0',
        validCodes: kCountries.map((c) => c.iso2).toSet(),
      );
      expect(r.values, {'MX': 0.5, 'CL': 0.52, 'US': 1.0});
      // zz (desconocido), BR (no numérico), AR (≤ 0), «# nota». Las vacías no cuentan.
      expect(r.ignored, 4);
    });

    test('CA-12: importar mezcla sobre lo que se edita y cuenta lo ignorado',
        () {
      final r = mergeRateLines('MX;0.5\nBR;0.4', 'BR;0.45\nCL;0.6\nZZ;1',
          validCodes: kCountries.map((c) => c.iso2).toSet());
      expect(r.text.split('\n'), ['MX;0.5', 'BR;0.45', 'CL;0.6']);
      expect(r.imported, 2);
      expect(r.ignored, 1);
    });

    test('valores lejanos a fábrica: índices ×2, tipos de cambio ×3', () {
      final mx = _country('MX').plr; // 0.6
      final mxn = kFallbackFx['MXN']!;
      final far = farFromFactory({
        'MX': mx * 2.01, // lejos
        'BR': _country('BR').plr * 2, // justo en el límite: no avisa
        'AR': _country('AR').plr / 2.01, // lejos
        'ZZ': 99, // sin fábrica: no se compara
      }, {
        'MXN': mxn * 2.9, // dentro para tipos de cambio
        'ILS': 9.9, // fábrica 3.3: justo ×3; 3.3 × 3 redondea a 9.899…
        'ARS': 1 / kFallbackFx['ARS']!, // relación invertida: lejos
      });
      expect(far.map((v) => v.code), ['MX', 'AR', 'ARS']);
      expect(far.first.factory, mx);
    });

    test('NaN e infinito no son valores válidos', () {
      final r = parseRateLines('MX;NaN\nBR;Infinity\nAR;1e400\nCL;-0,5',
          validCodes: kCountries.map((c) => c.iso2).toSet());
      expect(r.values, isEmpty);
      expect(r.ignored, 4);
    });

    test('las monedas válidas incluyen las de fábrica y las de Google', () {
      expect(kKnownCurrencies, containsAll(['EUR', 'MXN', 'USD']));
    });
  });
}
