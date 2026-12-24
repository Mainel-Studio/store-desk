import '../core/game_services.dart';
import '../core/listing_locales.dart';
import '../core/models.dart';

// Llevar un logro o leaderboard de una tienda a la otra (spec juegos). Solo
// calcula el borrador: no envía nada.

/// Los idiomas que se pueden elegir en cada tienda.
List<String> gameStoreLocales(Store store) => switch (store) {
      Store.apple => kAppleListingLocales,
      Store.google => kGoogleListingLocales,
      Store.microsoft => const [],
    };

const _sameLanguage = {
  'zh-Hans': 'zh-CN',
  'zh-Hant': 'zh-TW',
  'es-MX': 'es-419',
};

/// El código de [locale] en [to]: el mismo, su equivalente o el único de su
/// idioma. Null si no hay uno claro.
String? gameLocaleFor(Store to, String locale) {
  final all = gameStoreLocales(to);
  if (all.contains(locale)) return locale;
  for (final e in _sameLanguage.entries) {
    final other = e.key == locale
        ? e.value
        : e.value == locale
            ? e.key
            : null;
    if (other != null && all.contains(other)) return other;
  }
  final lang = locale.split('-').first;
  final same = all.where((l) => l.split('-').first == lang).toList();
  return same.length == 1 ? same.single : null;
}

/// Un id de Apple a partir del nombre: solo letras, números y puntos.
String suggestGameId(LinkedApp app, String name, Iterable<String> taken) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp('[áàâä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[íìîï]'), 'i')
      .replaceAll(RegExp('[óòôö]'), 'o')
      .replaceAll(RegExp('[úùûü]'), 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final prefix = app.bundleId == null ? '' : '${app.bundleId}.';
  final base = '$prefix${slug.isEmpty ? 'item' : slug}';
  var id = base;
  for (var n = 2; taken.contains(id); n++) {
    id = '${base}_$n';
  }
  return id;
}

const _sharedData = [
  GameField.points,
  GameField.hidden,
  GameField.sort,
  GameField.scoreMin,
  GameField.scoreMax,
];

/// Un elemento nuevo para [to] con lo que tiene [from] en la otra tienda.
GameItemDraft copyGameItem(GameView from, Store to,
    {required String vendorId}) {
  final fields = gameFields(to, from.kind);
  var out = GameItemDraft();
  final data = {
    ...gameDefaults(to, from.kind),
    for (final f in _sharedData)
      if (fields.contains(f) && from.value(f).isNotEmpty) f: from.value(f),
    if (to == Store.apple) ...{
      GameField.referenceName: from.title,
      GameField.vendorId: vendorId,
    },
  };
  for (final e in data.entries) {
    out = out.withData(e.key, '', e.value);
  }
  for (final l in from.locales) {
    final locale = gameLocaleFor(to, l);
    if (locale == null) continue;
    for (final e in gameTextsFor(from, l, to).entries) {
      out = out.withText(locale, e.key, '', e.value);
    }
  }
  return out;
}

/// Los textos de [from] en [locale], con los campos de [to].
Map<GameField, String> gameTextsFor(GameView from, String locale, Store to) {
  final own = gameFields(from.store, from.kind);
  return {
    for (final f in gameFields(to, from.kind))
      if (f.localized && f != GameField.formatterOverride)
        // Google no tiene la descripción de «conseguido»: se parte de la
        // otra para no dejarla vacía.
        if (from.text(locale, own.contains(f) ? f : GameField.description)
            case final t when t.isNotEmpty)
          if (own.contains(f) || f == GameField.earned) f: t,
  };
}
