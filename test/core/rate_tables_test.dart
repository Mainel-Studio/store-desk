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
      final data = _withTable().copyWith(apps: [
        const LinkedApp(id: 'x', name: 'X'),
        const LinkedApp(id: 'y', name: 'Y'),
      ]);
      final using = data.copyWith(apps: [
        data.apps.first
            .copyWith(settings: const PricingSettings().withRateTable('wb')),
        data.apps.last,
      ]);
      expect(using.appsUsingTable('wb').map((a) => a.name), ['X']);
      final after = using.deleteRateTable('wb');
      expect(after.rateTable('wb'), isNull);
      expect(after.apps.first.settings.rateTableId, isNull);
      expect(after.ratesFor(after.apps.first.settings.rateTableId).tableId,
          kBuiltInRateTableId);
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

    test('las monedas válidas incluyen las de fábrica y las de Google', () {
      expect(kKnownCurrencies, containsAll(['EUR', 'MXN', 'USD']));
    });
  });
}
