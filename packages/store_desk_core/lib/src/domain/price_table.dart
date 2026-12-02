import '../core/countries.dart';
import '../core/local_data.dart';
import '../core/models.dart';

/// De dónde sale el tipo de cambio de una fila. Sigue el mismo orden que
/// `computeRows`: tienda (si se usa) → Ajustes → tabla de respaldo → USD = 1.
enum FxSource { store, settings, fallback, usd, none }

extension FxSourceLabel on FxSource {
  String get csv => switch (this) {
        FxSource.store => 'store',
        FxSource.settings => 'settings',
        FxSource.fallback => 'fallback',
        FxSource.usd => 'usd',
        FxSource.none => '',
      };
}

FxSource fxSourceFor(String iso2, ProductPricingData data, LocalData local,
    {required String? rateTableId}) {
  if (local.useStoreFx && data.storeFx[iso2] != null) return FxSource.store;
  final cur = data.currencies[iso2];
  if (cur == null) return FxSource.none;
  // «settings»: el valor viene de la tabla en uso (antes, de Ajustes).
  if (local.ratesFor(rateTableId).hasOwnFx(cur)) return FxSource.settings;
  // USD vale 1 siempre (la tabla también dice 1): no es un respaldo dudoso.
  if (cur == 'USD') return FxSource.usd;
  if (kFallbackFx[cur] != null) return FxSource.fallback;
  return FxSource.none;
}

/// Países con propuesta cuyo tipo de cambio no viene de la tienda aunque se
/// pidió usarlo (la tienda no lo dio): se calcularon con Ajustes o con la
/// tabla de respaldo. Vacío si no se usa el de la tienda o no falta ninguno.
List<PriceRow> rowsOnFallbackFx(
    List<PriceRow> rows, ProductPricingData data, LocalData local,
    {required String? rateTableId}) {
  if (!local.useStoreFx) return const [];
  return [
    for (final r in rows)
      if (r.proposed != null &&
          const {FxSource.settings, FxSource.fallback}.contains(
              fxSourceFor(r.iso2, data, local, rateTableId: rateTableId)))
        r
  ];
}

const csvColumns = [
  'store',
  'app',
  'product_name',
  'product_id',
  'store_product_id',
  'base_option',
  'country',
  'iso2',
  'iso3',
  'currency',
  'current',
  'proposed',
  'proposed_usd',
  'factor',
  'plr',
  'changes',
  'apple_price_point_id',
  'fx_source',
];

/// Tabla de precios en CSV (UTF-8 con BOM para que Excel lea los acentos,
/// `,`, comillas RFC 4180, punto decimal).
String pricesCsv({
  required LinkedApp app,
  required StoreProduct product,
  required ProductPricingData data,
  required LocalData local,
  required List<PriceRow> rows,
  required String? rateTableId,
}) {
  final out = StringBuffer()..write('\uFEFF${csvColumns.join(',')}\r\n');
  for (final r in rows) {
    final cur = r.proposed?.currency ??
        r.current?.currency ??
        data.currencies[r.iso2] ??
        '';
    final cells = [
      product.store == Store.apple ? 'apple' : 'google',
      app.name,
      product.name,
      product.productId,
      product.id,
      product.googleSubId ?? '',
      r.country,
      r.iso2,
      r.iso3,
      cur,
      r.current == null ? '' : _num(r.current!.amount),
      r.proposed == null
          ? ''
          : r.proposed!.amount.toStringAsFixed(r.proposed!.decimals),
      r.proposedUsd == null ? '' : r.proposedUsd!.toStringAsFixed(2),
      r.factor.toStringAsFixed(4),
      _num(r.plr),
      r.changes ? 'yes' : 'no',
      r.proposedApplePointId ?? '',
      fxSourceFor(r.iso2, data, local, rateTableId: rateTableId).csv,
    ];
    out.write('${cells.map(_cell).join(',')}\r\n');
  }
  return out.toString();
}

/// Hasta 3 decimales (JOD), sin ceros sobrantes: 4.990 → 4.99, 5.000 → 5.
String _num(double v) {
  var s = v.toStringAsFixed(3);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

String _cell(String v) {
  if (v.contains(RegExp(r'[",\r\n]'))) return '"${v.replaceAll('"', '""')}"';
  return v;
}

/// Nombre de archivo sugerido: `app-tienda-producto.csv`, sin caracteres raros.
String csvFileName(LinkedApp app, StoreProduct product) {
  String clean(String s) => s
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final store = product.store == Store.apple ? 'apple' : 'google';
  var name = clean(app.name).replaceAll(RegExp(r'^[._]+'), '');
  if (name.isEmpty) name = 'store_desk';
  final opt = product.googleSubId == null ? '' : '-${product.googleSubId}';
  return '$name-$store-${clean(product.productId)}${clean(opt)}.csv';
}
