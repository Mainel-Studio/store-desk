import 'package:store_desk/src/data/local/local_store.dart';

/// Datos locales cuya tabla por defecto lleva estos índices y tipos de cambio:
/// lo que antes eran los valores editados en Ajustes.
LocalData localWithRates({
  Map<String, double> plr = const {},
  Map<String, double> fx = const {},
  bool useStoreFx = true,
}) =>
    LocalData(useStoreFx: useStoreFx)
        .createRateTable(
            id: 'test',
            name: 'Test',
            source: '',
            plr: plr,
            fx: fx,
            now: DateTime(2026, 12, 1))
        .setDefaultRateTable('test');
