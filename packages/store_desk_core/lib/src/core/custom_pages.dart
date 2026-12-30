import 'listing_text.dart';
import 'models.dart';
import 'screenshots.dart';

// Páginas de producto personalizadas de App Store (spec
// paginas-personalizadas): lo que hay en la tienda y el borrador local.

/// Límites de App Store Connect (2026-12).
/// https://developer.apple.com/help/app-store-connect/create-custom-product-pages/configure-multiple-product-page-versions
const kAppleMaxCustomPages = 70;
const kApplePagePromoLimit = 170;

/// Estados de `appCustomProductPageVersions` que usa Store Desk.
const kPageApproved = 'APPROVED';
const _editableStates = {'PREPARE_FOR_SUBMISSION', 'REJECTED'};

/// Una versión de una página: sus textos y capturas se revisan juntos.
class CustomPageVersion {
  const CustomPageVersion(
      {required this.id, this.number = '', this.state = '', this.deepLink});
  final String id;
  final String number;
  final String state;
  final String? deepLink;

  /// Sus textos, capturas y enlace se pueden cambiar.
  bool get editable => _editableStates.contains(state);
  bool get approved => state == kPageApproved;
}

/// Una página personalizada, con sus versiones de la más nueva a la más
/// antigua.
class CustomPage {
  CustomPage({
    required this.id,
    required this.name,
    this.url,
    this.visible = false,
    List<CustomPageVersion> versions = const [],
  }) : versions = List.unmodifiable(versions);
  final String id;
  final String name;
  final String? url;
  final bool visible;
  final List<CustomPageVersion> versions;

  /// La que se enseña y se edita.
  CustomPageVersion? get latest => versions.firstOrNull;

  /// La que ven los clientes, si hay alguna.
  CustomPageVersion? get live => versions.where((v) => v.approved).firstOrNull;

  /// Se ve ahora en App Store.
  bool get published => visible && live != null;

  /// Se puede preparar otra versión: la última ya está aprobada.
  bool get canStartVersion => latest == null || latest!.approved;
}

/// Un idioma de una versión de página (o de una versión de la app, cuando
/// sirve de punto de partida).
class PageLocale {
  PageLocale({
    required this.id,
    this.promo = '',
    List<AppleShotPlacement> shots = const [],
    List<String> keywords = const [],
  })  : shots = List.unmodifiable(shots),
        keywords = List.unmodifiable(keywords);
  final String id;
  final String promo;
  final List<AppleShotPlacement> shots;

  /// Ids de `appKeywords`.
  final List<String> keywords;
}

typedef PageContent = Map<String, PageLocale>;

/// Los cambios sin aplicar de una página.
class PageEdit {
  PageEdit({
    this.name,
    this.deepLink,
    Map<String, DraftValue> promo = const {},
    Set<String> newLocales = const {},
    Map<String, Map<String, bool>> keywords = const {},
    Map<ShotSlot, List<String>> shots = const {},
  })  : promo = Map.unmodifiable(promo),
        newLocales = Set.unmodifiable(newLocales),
        keywords = Map.unmodifiable({
          for (final e in keywords.entries)
            if (e.value.isNotEmpty)
              e.key: Map<String, bool>.unmodifiable(e.value)
        }),
        shots = Map.unmodifiable({
          for (final e in shots.entries)
            e.key: List<String>.unmodifiable(e.value)
        });

  final DraftValue? name;
  final DraftValue? deepLink;
  final Map<String, DraftValue> promo;

  /// Idiomas que se añadirán a la página.
  final Set<String> newLocales;

  /// idioma → palabra → true si se asigna, false si se quita.
  final Map<String, Map<String, bool>> keywords;

  /// Como el borrador de Capturas: ids de la biblioteca, en orden.
  final Map<ShotSlot, List<String>> shots;

  bool get isEmpty =>
      name == null &&
      deepLink == null &&
      promo.isEmpty &&
      newLocales.isEmpty &&
      keywords.isEmpty &&
      shots.isEmpty;

  PageEdit _with({
    DraftValue? Function()? name,
    DraftValue? Function()? deepLink,
    Map<String, DraftValue>? promo,
    Set<String>? newLocales,
    Map<String, Map<String, bool>>? keywords,
    Map<ShotSlot, List<String>>? shots,
  }) =>
      PageEdit(
        name: name == null ? this.name : name(),
        deepLink: deepLink == null ? this.deepLink : deepLink(),
        promo: promo ?? this.promo,
        newLocales: newLocales ?? this.newLocales,
        keywords: keywords ?? this.keywords,
        shots: shots ?? this.shots,
      );

  /// Volver al valor de la tienda quita el cambio.
  static DraftValue? _value(DraftValue? now, String store, String value) =>
      value == store
          ? null
          : DraftValue(base: now?.base ?? store, value: value);

  PageEdit withName(String store, String value) =>
      _with(name: () => _value(name, store, value));
  PageEdit withoutName() => _with(name: () => null);

  PageEdit withDeepLink(String store, String value) =>
      _with(deepLink: () => _value(deepLink, store, value));
  PageEdit withoutDeepLink() => _with(deepLink: () => null);

  PageEdit withPromo(String locale, String store, String value) {
    final v = _value(promo[locale], store, value);
    return _with(promo: {
      for (final e in promo.entries)
        if (e.key != locale) e.key: e.value,
      if (v != null) locale: v,
    });
  }

  PageEdit withLocale(String locale, {String promo = ''}) =>
      _with(newLocales: {...newLocales, locale}).withPromo(locale, '', promo);

  /// Quita todo lo de un idioma del borrador.
  PageEdit withoutLocale(String locale) => _with(
        newLocales: {...newLocales}..remove(locale),
        promo: Map.of(promo)..remove(locale),
        keywords: Map.of(keywords)..remove(locale),
        shots: {
          for (final e in shots.entries)
            if (e.key.locale != locale) e.key: e.value
        },
      );

  /// El idioma ya está en la tienda; lo demás suyo sigue pendiente.
  PageEdit localeCreated(String locale) => _with(
      newLocales: {...newLocales}..remove(locale),
      promo: Map.of(promo)..remove(locale));

  /// Asigna ([on]) o quita una palabra; [stored] es si ya está asignada.
  PageEdit withKeyword(String locale, String word,
      {required bool on, required bool stored}) {
    final words = {...?keywords[locale]}..remove(word);
    if (on != stored) words[word] = on;
    return _with(keywords: {...keywords, locale: words});
  }

  PageEdit withoutKeywords(String locale, Iterable<String> words) =>
      _with(keywords: {
        ...keywords,
        locale: {
          for (final e in (keywords[locale] ?? const <String, bool>{}).entries)
            if (!words.contains(e.key)) e.key: e.value
        }
      });

  PageEdit withShots(ShotSlot slot, List<String> ids) =>
      _with(shots: {...shots, slot: ids});
  PageEdit withoutShots(ShotSlot slot) =>
      _with(shots: Map.of(shots)..remove(slot));

  Map<String, Object?> toJson() {
    Object v(DraftValue d) => {'base': d.base, 'value': d.value};
    return {
      if (name != null) 'name': v(name!),
      if (deepLink != null) 'deepLink': v(deepLink!),
      if (promo.isNotEmpty)
        'promo': {for (final e in promo.entries) e.key: v(e.value)},
      if (newLocales.isNotEmpty) 'newLocales': [...newLocales],
      if (keywords.isNotEmpty) 'keywords': keywords,
      if (shots.isNotEmpty)
        'shots': {for (final e in shots.entries) e.key.toKeyString(): e.value},
    };
  }

  factory PageEdit.fromJson(Map<String, Object?> j) {
    DraftValue v(Object o) => DraftValue(
        base: '${(o as Map)['base'] ?? ''}', value: '${o['value'] ?? ''}');
    Map<Object?, Object?> map(String k) => (j[k] as Map?) ?? const {};
    return PageEdit(
      name: j['name'] == null ? null : v(j['name']!),
      deepLink: j['deepLink'] == null ? null : v(j['deepLink']!),
      promo: {for (final e in map('promo').entries) '${e.key}': v(e.value!)},
      newLocales: {
        for (final x in (j['newLocales'] as List?) ?? const []) '$x'
      },
      keywords: {
        for (final e in map('keywords').entries)
          '${e.key}': {
            for (final w in (e.value as Map).entries)
              '${w.key}': w.value == true
          }
      },
      shots: {
        for (final e in map('shots').entries)
          ShotSlot.parse('${e.key}'): [for (final x in e.value as List) '$x']
      },
    );
  }
}

/// Los cambios sin aplicar de las páginas de una app, por id de página.
class PagesDraft {
  PagesDraft([Map<String, PageEdit> pages = const {}])
      : pages = Map.unmodifiable({
          for (final e in pages.entries)
            if (!e.value.isEmpty) e.key: e.value
        });
  final Map<String, PageEdit> pages;

  bool get isEmpty => pages.isEmpty;
  PageEdit of(String id) => pages[id] ?? PageEdit();

  PagesDraft withPage(String id, PageEdit Function(PageEdit) change) =>
      PagesDraft({...pages, id: change(of(id))});
  PagesDraft withoutPage(String id) => PagesDraft(Map.of(pages)..remove(id));

  /// Al unir dos apps: gana lo de esta.
  PagesDraft fillFrom(PagesDraft other) =>
      PagesDraft({...other.pages, ...pages});

  Map<String, Object?> toJson() =>
      {for (final e in pages.entries) e.key: e.value.toJson()};

  factory PagesDraft.fromJson(Map<String, Object?> j) => PagesDraft({
        for (final e in j.entries)
          e.key: PageEdit.fromJson((e.value as Map).cast<String, Object?>())
      });
}

/// Una página con su contenido leído y su borrador encima.
class CustomPageView {
  CustomPageView(this.page, PageContent content, this.edit)
      : content = Map.unmodifiable(content);
  final CustomPage page;
  final PageContent content;
  final PageEdit edit;

  String get name => edit.name?.value ?? page.name;
  String get storedDeepLink => page.latest?.deepLink ?? '';
  String get deepLink => edit.deepLink?.value ?? storedDeepLink;

  /// Los idiomas de la tienda y los nuevos.
  List<String> get locales => [
        ...content.keys,
        for (final l in edit.newLocales)
          if (!content.containsKey(l)) l
      ];

  bool isNewLocale(String l) => !content.containsKey(l);
  String storedPromo(String l) => content[l]?.promo ?? '';
  String promo(String l) => edit.promo[l]?.value ?? storedPromo(l);
  bool hasKeyword(String l, String word) =>
      content[l]?.keywords.contains(word) ?? false;

  /// Las palabras que quedarían asignadas.
  List<String> keywords(String l) {
    final change = edit.keywords[l] ?? const <String, bool>{};
    return [
      for (final w in content[l]?.keywords ?? const <String>[])
        if (change[w] != false) w,
      for (final e in change.entries)
        if (e.value && !hasKeyword(l, e.key)) e.key,
    ];
  }

  bool localeChanged(String l) =>
      edit.newLocales.contains(l) ||
      edit.promo.containsKey(l) ||
      edit.keywords.containsKey(l) ||
      edit.shots.keys.any((s) => s.locale == l);
}

/// Un enlace profundo válido: con esquema y destino.
bool validDeepLink(String s) {
  final u = Uri.tryParse(s.trim());
  return u != null &&
      u.hasScheme &&
      !s.trim().contains(RegExp(r'\s')) &&
      (u.host.isNotEmpty || u.path.isNotEmpty || u.hasAuthority);
}

/// La ranura de capturas de una página.
ShotSlot pageShotSlot(String locale, String group) =>
    ShotSlot(Store.apple, locale, group);
