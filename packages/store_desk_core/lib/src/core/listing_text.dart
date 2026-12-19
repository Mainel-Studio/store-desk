import 'models.dart';

/// Dónde vive un campo de la ficha en la tienda (decide cuándo es editable).
enum ListingScope { appInfo, version, always, google, microsoft }

/// Campos de texto de la ficha, por tienda, con su límite y su clave de API.
enum ListingField {
  appleName(Store.apple, 30, ListingScope.appInfo, 'name'),
  appleSubtitle(Store.apple, 30, ListingScope.appInfo, 'subtitle'),
  appleDescription(Store.apple, 4000, ListingScope.version, 'description'),
  appleKeywords(Store.apple, 100, ListingScope.version, 'keywords'),
  applePromotionalText(
      Store.apple, 170, ListingScope.always, 'promotionalText'),
  appleWhatsNew(Store.apple, 4000, ListingScope.version, 'whatsNew'),

  /// URL de la política de privacidad (localización de la info de la app).
  applePrivacyPolicyUrl(
      Store.apple, 255, ListingScope.appInfo, 'privacyPolicyUrl'),

  /// URL de soporte (localización de la versión).
  appleSupportUrl(Store.apple, 255, ListingScope.version, 'supportUrl'),
  googleTitle(Store.google, 30, ListingScope.google, 'title'),
  googleShortDescription(
      Store.google, 80, ListingScope.google, 'shortDescription'),
  googleFullDescription(
      Store.google, 4000, ListingScope.google, 'fullDescription'),

  /// Descripción de Microsoft Store (texto sin formato, hasta 10 000).
  microsoftDescription(
      Store.microsoft, 10000, ListingScope.microsoft, 'description'),

  /// Descripción corta (Xbox y algunas vistas; se ven 270 primeros).
  microsoftShortDescription(
      Store.microsoft, 1000, ListingScope.microsoft, 'shortDescription'),

  /// Características: una por línea, hasta 20 de 200 caracteres.
  microsoftFeatures(Store.microsoft, kMicrosoftMaxFeatures * 201 - 1,
      ListingScope.microsoft, 'features'),

  /// Palabras clave: una por línea, hasta 7 de 40 caracteres y 21 palabras.
  microsoftKeywords(Store.microsoft, kMicrosoftMaxKeywords * 41 - 1,
      ListingScope.microsoft, 'keywords'),

  /// Novedades de esta versión (antes «Notas de la versión»).
  microsoftReleaseNotes(
      Store.microsoft, 1500, ListingScope.microsoft, 'releaseNotes');

  const ListingField(this.store, this.limit, this.scope, this.apiKey);

  final Store store;

  /// Máximo de caracteres Unicode (runas) que admite la tienda.
  final int limit;
  final ListingScope scope;

  /// Nombre del atributo en la API de la tienda.
  final String apiKey;

  static List<ListingField> forStore(Store s) =>
      values.where((f) => f.store == s).toList(growable: false);

  /// En Microsoft Store el campo es una lista: en Store Desk, una por línea.
  bool get isLineList => this == microsoftFeatures || this == microsoftKeywords;
}

// Límites de Microsoft Store (Partner Center, «Add and edit Store listing
// info» y «Add additional information»).
const kMicrosoftMaxFeatures = 20;
const kMicrosoftFeatureLength = 200;
const kMicrosoftMaxKeywords = 7;
const kMicrosoftKeywordLength = 40;
const kMicrosoftKeywordWords = 21;

/// Las líneas no vacías de un campo de lista, sin espacios en los extremos.
List<String> listingLines(String s) => [
      for (final l in s.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ];

/// Longitud como la cuenta la tienda: runas Unicode, no bytes ni unidades UTF-16.
int listingLength(String s) => s.runes.length;

/// Estados de App Store en los que se pueden editar los textos.
const kAppleEditableStates = {
  'PREPARE_FOR_SUBMISSION',
  'DEVELOPER_REJECTED',
  'REJECTED',
  'METADATA_REJECTED',
  'INVALID_BINARY',
};

bool isEditableState(String? state) =>
    state != null && kAppleEditableStates.contains(state);

Map<K, V> _frozen<K, V>(Map<K, V> m) => Map.unmodifiable(Map<K, V>.of(m));

Map<ListingField, String> _valuesFromJson(Object? json) {
  final out = <ListingField, String>{};
  for (final e in ((json as Map?) ?? const {}).entries) {
    final f = ListingField.values.byName(e.key as String);
    out[f] = e.value as String;
  }
  return out;
}

Map<String, String> _valuesToJson(Map<ListingField, String> v) =>
    {for (final e in v.entries) e.key.name: e.value};

class AppleInfoRef {
  const AppleInfoRef({required this.id, this.state});
  final String id;
  final String? state;

  Map<String, Object?> toJson() => {'id': id, 'state': state};
  factory AppleInfoRef.fromJson(Map<String, Object?> j) =>
      AppleInfoRef(id: j['id'] as String, state: j['state'] as String?);
}

class AppleVersionRef {
  const AppleVersionRef({
    required this.id,
    required this.platform,
    required this.versionString,
    this.state,
  });
  final String id;
  final String platform;
  final String versionString;
  final String? state;

  Map<String, Object?> toJson() => {
        'id': id,
        'platform': platform,
        'versionString': versionString,
        'state': state,
      };
  factory AppleVersionRef.fromJson(Map<String, Object?> j) => AppleVersionRef(
        id: j['id'] as String,
        platform: j['platform'] as String,
        versionString: j['versionString'] as String,
        state: j['state'] as String?,
      );
}

/// Textos de un idioma de App Store y los ids de sus localizaciones.
class AppleLocaleTexts {
  AppleLocaleTexts({
    required Map<ListingField, String> values,
    this.infoLocId,
    this.versionLocId,
  }) : values = _frozen(values);
  final Map<ListingField, String> values;
  final String? infoLocId;
  final String? versionLocId;

  Map<String, Object?> toJson() => {
        'values': _valuesToJson(values),
        'infoLocId': infoLocId,
        'versionLocId': versionLocId,
      };
  factory AppleLocaleTexts.fromJson(Map<String, Object?> j) => AppleLocaleTexts(
        values: _valuesFromJson(j['values']),
        infoLocId: j['infoLocId'] as String?,
        versionLocId: j['versionLocId'] as String?,
      );
}

/// Lectura de la ficha de App Store (inmutable).
class AppleListingSnapshot {
  AppleListingSnapshot({
    this.editableInfo,
    this.liveInfo,
    this.editableVersion,
    this.liveVersion,
    List<String> platforms = const [],
    this.platform,
    Map<String, AppleLocaleTexts> locales = const {},
  })  : platforms = List.unmodifiable(platforms),
        locales = _frozen(locales);

  final AppleInfoRef? editableInfo;
  final AppleInfoRef? liveInfo;
  final AppleVersionRef? editableVersion;
  final AppleVersionRef? liveVersion;
  final List<String> platforms;
  final String? platform;
  final Map<String, AppleLocaleTexts> locales;

  /// Nombre y subtítulo se pueden editar.
  bool get infoEditable =>
      editableInfo != null && isEditableState(editableInfo!.state);

  /// Descripción, keywords y novedades se pueden editar.
  bool get versionEditable =>
      editableVersion != null && isEditableState(editableVersion!.state);

  Map<String, Object?> toJson() => {
        'editableInfo': editableInfo?.toJson(),
        'liveInfo': liveInfo?.toJson(),
        'editableVersion': editableVersion?.toJson(),
        'liveVersion': liveVersion?.toJson(),
        'platforms': platforms,
        'platform': platform,
        'locales': {for (final e in locales.entries) e.key: e.value.toJson()},
      };

  factory AppleListingSnapshot.fromJson(Map<String, Object?> j) {
    AppleInfoRef? info(String k) => j[k] == null
        ? null
        : AppleInfoRef.fromJson((j[k] as Map).cast<String, Object?>());
    AppleVersionRef? ver(String k) => j[k] == null
        ? null
        : AppleVersionRef.fromJson((j[k] as Map).cast<String, Object?>());
    return AppleListingSnapshot(
      editableInfo: info('editableInfo'),
      liveInfo: info('liveInfo'),
      editableVersion: ver('editableVersion'),
      liveVersion: ver('liveVersion'),
      platforms: ((j['platforms'] as List?) ?? const []).cast<String>(),
      platform: j['platform'] as String?,
      locales: {
        for (final e in ((j['locales'] as Map?) ?? const {}).entries)
          e.key as String: AppleLocaleTexts.fromJson(
              (e.value as Map).cast<String, Object?>()),
      },
    );
  }
}

/// Lectura de la ficha de Microsoft Store (inmutable). Los textos son los del
/// envío pendiente si hay uno; si no, los del último publicado.
class MicrosoftListingSnapshot {
  MicrosoftListingSnapshot({
    required this.storeId,
    this.submissionId,
    this.pendingSubmissionId,
    this.pendingStatus,
    Map<String, Map<ListingField, String>> locales = const {},
  }) : locales = Map.unmodifiable({
          for (final e in locales.entries) e.key: _frozen(e.value),
        });

  /// ID de Microsoft Store de la app (9N...).
  final String storeId;

  /// Envío del que salen los textos.
  final String? submissionId;

  /// Envío en curso, si lo hay.
  final String? pendingSubmissionId;

  /// Estado del envío en curso (PendingCommit, Certification...).
  final String? pendingStatus;
  final Map<String, Map<ListingField, String>> locales;

  /// Se puede escribir: no hay envío en curso o aún está sin confirmar.
  bool get editable =>
      pendingSubmissionId == null || pendingStatus == kMicrosoftPendingCommit;

  Map<String, Object?> toJson() => {
        'storeId': storeId,
        'submissionId': submissionId,
        'pendingSubmissionId': pendingSubmissionId,
        'pendingStatus': pendingStatus,
        'locales': {
          for (final e in locales.entries) e.key: _valuesToJson(e.value),
        },
      };

  factory MicrosoftListingSnapshot.fromJson(Map<String, Object?> j) =>
      MicrosoftListingSnapshot(
        storeId: j['storeId'] as String,
        submissionId: j['submissionId'] as String?,
        pendingSubmissionId: j['pendingSubmissionId'] as String?,
        pendingStatus: j['pendingStatus'] as String?,
        locales: {
          for (final e in ((j['locales'] as Map?) ?? const {}).entries)
            e.key as String: _valuesFromJson(e.value),
        },
      );
}

/// Publicación manual de un envío: certificado, espera a que se publique a
/// mano en Partner Center.
const kMicrosoftManualPublish = 'Manual';

/// Estado de un envío de Microsoft Store que aún se puede cambiar.
const kMicrosoftPendingCommit = 'PendingCommit';

/// Los textos de un idioma de un envío de Microsoft (`listings[idioma]`).
/// Las listas (características, palabras clave) quedan una por línea.
Map<ListingField, String> microsoftListingTexts(Object? listing) {
  final base = (listing is Map ? listing['baseListing'] : null);
  if (base is! Map) return const {};
  final out = <ListingField, String>{};
  for (final f in ListingField.forStore(Store.microsoft)) {
    final v = base[f.apiKey];
    if (v is String) {
      out[f] = v;
    } else if (v is List) {
      out[f] = [
        for (final x in v)
          if (x is String) x
      ].join('\n');
    }
  }
  return out;
}

/// El valor que espera la API para [f] a partir del texto del borrador.
Object microsoftApiValue(ListingField f, String text) =>
    f.isLineList ? listingLines(text) : text;

/// Lectura de la ficha de Google Play (inmutable).
class GoogleListingSnapshot {
  GoogleListingSnapshot({
    this.defaultLanguage,
    Map<String, Map<ListingField, String>> locales = const {},
  }) : locales = Map.unmodifiable({
          for (final e in locales.entries) e.key: _frozen(e.value),
        });

  final String? defaultLanguage;
  final Map<String, Map<ListingField, String>> locales;

  Map<String, Object?> toJson() => {
        'defaultLanguage': defaultLanguage,
        'locales': {
          for (final e in locales.entries) e.key: _valuesToJson(e.value),
        },
      };

  factory GoogleListingSnapshot.fromJson(Map<String, Object?> j) =>
      GoogleListingSnapshot(
        defaultLanguage: j['defaultLanguage'] as String?,
        locales: {
          for (final e in ((j['locales'] as Map?) ?? const {}).entries)
            e.key as String: _valuesFromJson(e.value),
        },
      );
}

/// Celda del borrador: tienda, plataforma (solo App Store), idioma y campo.
class DraftKey {
  const DraftKey({
    required this.store,
    this.platform,
    required this.locale,
    required this.field,
  });
  final Store store;
  final String? platform;
  final String locale;
  final ListingField field;

  /// Forma estable en texto, apta como clave de un mapa JSON.
  String toKeyString() =>
      '${store.name}|${platform ?? ''}|$locale|${field.name}';

  factory DraftKey.parse(String s) {
    final p = s.split('|');
    if (p.length != 4) throw FormatException('DraftKey inválida: $s');
    return DraftKey(
      store: Store.values.byName(p[0]),
      platform: p[1].isEmpty ? null : p[1],
      locale: p[2],
      field: ListingField.values.byName(p[3]),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DraftKey &&
      other.store == store &&
      other.platform == platform &&
      other.locale == locale &&
      other.field == field;

  @override
  int get hashCode => Object.hash(store, platform, locale, field);

  @override
  String toString() => 'DraftKey(${toKeyString()})';
}

/// Valor editado; `base` es el valor de la tienda al empezar a editar.
class DraftValue {
  const DraftValue({required this.base, required this.value});
  final String base;
  final String value;

  @override
  bool operator ==(Object other) =>
      other is DraftValue && other.base == base && other.value == value;

  @override
  int get hashCode => Object.hash(base, value);
}

/// Versión de App Store que se creará al aplicar («Preparar versión»).
class PendingVersion {
  const PendingVersion({required this.platform, required this.versionString});
  final String platform;
  final String versionString;

  @override
  bool operator ==(Object other) =>
      other is PendingVersion &&
      other.platform == platform &&
      other.versionString == versionString;

  @override
  int get hashCode => Object.hash(platform, versionString);
}

/// Borrador de textos de una app (inmutable).
class ListingDraft {
  ListingDraft({
    Map<DraftKey, DraftValue> edits = const {},
    Map<(Store, String), String?> newLocales = const {},
    this.pendingVersion,
  })  : edits = _frozen(edits),
        newLocales = _frozen(newLocales);

  final Map<DraftKey, DraftValue> edits;

  /// (tienda, idioma) -> idioma del que se copió (si se copió).
  final Map<(Store, String), String?> newLocales;
  final PendingVersion? pendingVersion;

  bool get isEmpty =>
      edits.isEmpty && newLocales.isEmpty && pendingVersion == null;

  ListingDraft copyWith({
    Map<DraftKey, DraftValue>? edits,
    Map<(Store, String), String?>? newLocales,
    PendingVersion? pendingVersion,
    bool clearPendingVersion = false,
  }) =>
      ListingDraft(
        edits: edits ?? this.edits,
        newLocales: newLocales ?? this.newLocales,
        pendingVersion: clearPendingVersion
            ? null
            : (pendingVersion ?? this.pendingVersion),
      );

  /// Guarda la edición; si vuelve al valor de la tienda, quita la entrada.
  ///
  /// [current] es el valor que tiene la tienda ahora, si ya no es [base]
  /// (se recargó y cambió): la entrada solo se quita al igualarlo, y volver a
  /// la base sigue siendo un cambio que se conserva con su base original.
  ListingDraft withEdit(DraftKey key, String base, String value,
      {String? current}) {
    final next = Map<DraftKey, DraftValue>.of(edits);
    if (value == (current ?? base)) {
      next.remove(key);
    } else {
      next[key] = DraftValue(base: base, value: value);
    }
    return copyWith(edits: next);
  }

  ListingDraft discardField(DraftKey key) =>
      copyWith(edits: Map.of(edits)..remove(key));

  ListingDraft discardLocale(Store store, String locale) => copyWith(
        edits: Map.of(edits)
          ..removeWhere((k, _) => k.store == store && k.locale == locale),
        newLocales: Map.of(newLocales)..remove((store, locale)),
      );

  /// Descarta todo lo de una tienda; la versión pendiente es de App Store.
  ListingDraft discardStore(Store store) => copyWith(
        edits: Map.of(edits)..removeWhere((k, _) => k.store == store),
        newLocales: Map.of(newLocales)..removeWhere((k, _) => k.$1 == store),
        clearPendingVersion: store == Store.apple,
      );

  ListingDraft withNewLocale(Store store, String locale, String? copiedFrom) =>
      copyWith(newLocales: Map.of(newLocales)..[(store, locale)] = copiedFrom);

  ListingDraft withPendingVersion(PendingVersion? v) =>
      copyWith(pendingVersion: v, clearPendingVersion: v == null);

  Map<String, Object?> toJson() => {
        'edits': {
          for (final e in edits.entries)
            e.key.toKeyString(): {'base': e.value.base, 'value': e.value.value},
        },
        'newLocales': [
          for (final e in newLocales.entries)
            {
              'store': e.key.$1.name,
              'locale': e.key.$2,
              'copiedFrom': e.value,
            },
        ],
        'pendingVersion': pendingVersion == null
            ? null
            : {
                'platform': pendingVersion!.platform,
                'versionString': pendingVersion!.versionString,
              },
      };

  factory ListingDraft.fromJson(Map<String, Object?> j) {
    final pv = j['pendingVersion'] as Map?;
    return ListingDraft(
      edits: {
        for (final e in ((j['edits'] as Map?) ?? const {}).entries)
          DraftKey.parse(e.key as String): DraftValue(
            base: (e.value as Map)['base'] as String,
            value: (e.value as Map)['value'] as String,
          ),
      },
      newLocales: {
        for (final n in ((j['newLocales'] as List?) ?? const []))
          (
            Store.values.byName((n as Map)['store'] as String),
            n['locale'] as String,
          ): n['copiedFrom'] as String?,
      },
      pendingVersion: pv == null
          ? null
          : PendingVersion(
              platform: pv['platform'] as String,
              versionString: pv['versionString'] as String,
            ),
    );
  }
}

/// Si el campo se puede editar ahora (o tras preparar la versión pendiente).
bool fieldEditable(
  ListingField f,
  AppleListingSnapshot? apple,
  ListingDraft draft,
) {
  final pending = draft.pendingVersion != null;
  return switch (f.scope) {
    ListingScope.google || ListingScope.microsoft => true,
    ListingScope.appInfo => (apple?.infoEditable ?? false) || pending,
    ListingScope.version => (apple?.versionEditable ?? false) || pending,
    ListingScope.always =>
      apple?.editableVersion != null || apple?.liveVersion != null || pending,
  };
}

enum ListingIssueKind {
  overLimit(true),
  missingRequired(true),
  duplicateKeyword(false),
  keywordInNameOrSubtitle(false),
  spaceAfterComma(false),

  /// Idioma nuevo de App Store sin URL de privacidad o de soporte.
  missingUrl(false),

  /// Lista de Microsoft con más líneas de las que admite (detalle: n/máx).
  tooManyLines(true),

  /// Una línea de una lista de Microsoft pasa del límite (detalle: línea).
  lineTooLong(true),

  /// Las palabras clave de Microsoft suman más de 21 palabras (detalle: n).
  tooManyWords(true);

  const ListingIssueKind(this.blocking);

  /// Un problema bloqueante saca el cambio de la simulación; un aviso no.
  final bool blocking;
}

class ListingIssue {
  const ListingIssue(this.kind, [this.detail]);
  final ListingIssueKind kind;
  final String? detail;

  @override
  bool operator ==(Object other) =>
      other is ListingIssue && other.kind == kind && other.detail == detail;

  @override
  int get hashCode => Object.hash(kind, detail);

  @override
  String toString() => 'ListingIssue($kind, $detail)';
}

const _appleRequired = [
  ListingField.appleName,
  ListingField.appleDescription,
];

/// URL que un idioma nuevo de App Store debería llevar: App Store no las
/// copia de otro idioma y las pide al enviar a revisión (Manel,
/// 2026-12-10). Es un aviso: el idioma se puede crear sin ellas.
const _appleUrls = [
  ListingField.applePrivacyPolicyUrl,
  ListingField.appleSupportUrl,
];
const _googleRequired = [
  ListingField.googleTitle,
  ListingField.googleShortDescription,
  ListingField.googleFullDescription,
];
const _microsoftRequired = [ListingField.microsoftDescription];

final _wordSplit = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

Set<String> _words(String s) =>
    s.toLowerCase().split(_wordSplit).where((w) => w.isNotEmpty).toSet();

/// Problemas de una lista de Microsoft (características o palabras clave).
List<ListingIssue> microsoftListIssues(ListingField f, String value) {
  final lines = listingLines(value);
  final (max, length) = f == ListingField.microsoftFeatures
      ? (kMicrosoftMaxFeatures, kMicrosoftFeatureLength)
      : (kMicrosoftMaxKeywords, kMicrosoftKeywordLength);
  return [
    if (lines.length > max)
      ListingIssue(ListingIssueKind.tooManyLines, '${lines.length}/$max'),
    for (final l in lines)
      if (listingLength(l) > length)
        ListingIssue(
            ListingIssueKind.lineTooLong, '$l (${listingLength(l)}/$length)'),
    if (f == ListingField.microsoftKeywords)
      if (lines
              .expand((l) => l.split(_wordSplit))
              .where((w) => w.isNotEmpty)
              .length
          case final n when n > kMicrosoftKeywordWords)
        ListingIssue(
            ListingIssueKind.tooManyWords, '$n/$kMicrosoftKeywordWords'),
  ];
}

/// Valida el borrador: errores (bloquean) y avisos (no bloquean) por celda.
Map<DraftKey, List<ListingIssue>> validateListing({
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
  required ListingDraft draft,
}) {
  final out = <DraftKey, List<ListingIssue>>{};
  void add(DraftKey k, ListingIssue i) => (out[k] ??= []).add(i);

  String? effective(DraftKey k) {
    final d = draft.edits[k];
    if (d != null) return d.value;
    return switch (k.store) {
      Store.apple => apple?.locales[k.locale]?.values[k.field],
      Store.google => google?.locales[k.locale]?[k.field],
      Store.microsoft => microsoft?.locales[k.locale]?[k.field],
    };
  }

  for (final e in draft.edits.entries) {
    final k = e.key;
    if (listingLength(e.value.value) > k.field.limit) {
      add(
        k,
        ListingIssue(
          ListingIssueKind.overLimit,
          '${listingLength(e.value.value)}/${k.field.limit}',
        ),
      );
    }
    if (k.field.isLineList) {
      for (final i in microsoftListIssues(k.field, e.value.value)) {
        add(k, i);
      }
      continue;
    }
    if (k.field != ListingField.appleKeywords) continue;

    final value = e.value.value;
    if (RegExp(r'\s,|,\s').hasMatch(value)) {
      add(k, const ListingIssue(ListingIssueKind.spaceAfterComma));
    }
    final terms = value
        .split(',')
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList();
    // Repetida = la misma palabra en dos sitios del campo, aunque esté en
    // términos distintos («photo editor,photo filter» repite «photo»).
    final seen = <String>{};
    final reported = <String>{};
    for (final t in terms) {
      for (final w in t.split(_wordSplit).where((w) => w.isNotEmpty)) {
        if (!seen.add(w) && reported.add(w)) {
          add(k, ListingIssue(ListingIssueKind.duplicateKeyword, w));
        }
      }
    }
    DraftKey sibling(ListingField f) => DraftKey(
          store: k.store,
          platform: k.platform,
          locale: k.locale,
          field: f,
        );
    final titleWords = {
      ..._words(effective(sibling(ListingField.appleName)) ?? ''),
      ..._words(effective(sibling(ListingField.appleSubtitle)) ?? ''),
    };
    final hit = <String>{};
    for (final t in terms) {
      for (final w in _words(t)) {
        if (titleWords.contains(w) && hit.add(w)) {
          add(k, ListingIssue(ListingIssueKind.keywordInNameOrSubtitle, w));
        }
      }
    }
  }

  for (final nl in draft.newLocales.keys) {
    final (store, locale) = nl;
    final required = switch (store) {
      Store.apple => _appleRequired,
      Store.google => _googleRequired,
      Store.microsoft => _microsoftRequired,
    };
    for (final f in required) {
      final key = DraftKey(
        store: store,
        // Con versión pendiente, sus textos van a la plataforma de esa versión.
        platform: store == Store.apple
            ? (draft.pendingVersion?.platform ?? apple?.platform)
            : null,
        locale: locale,
        field: f,
      );
      final v = draft.edits[key]?.value ?? '';
      if (v.trim().isEmpty) {
        add(key, ListingIssue(ListingIssueKind.missingRequired, f.name));
      }
    }
    if (store != Store.apple) continue;
    for (final f in _appleUrls) {
      final key = DraftKey(
        store: store,
        platform: draft.pendingVersion?.platform ?? apple?.platform,
        locale: locale,
        field: f,
      );
      if ((draft.edits[key]?.value ?? '').trim().isEmpty) {
        add(key, ListingIssue(ListingIssueKind.missingUrl, f.name));
      }
    }
  }
  return out;
}

/// Reparte un borrador al separar una app: lo de [store] (por defecto
/// Google Play) va a la nueva; el resto, con la versión pendiente de Apple
/// si Apple no se va, se queda en la original.
(ListingDraft rest, ListingDraft moved) splitListingDraft(ListingDraft d,
        {Store store = Store.google}) =>
    (
      ListingDraft(
        edits: {
          for (final e in d.edits.entries)
            if (e.key.store != store) e.key: e.value,
        },
        newLocales: {
          for (final e in d.newLocales.entries)
            if (e.key.$1 != store) e.key: e.value,
        },
        pendingVersion: store == Store.apple ? null : d.pendingVersion,
      ),
      ListingDraft(
        edits: {
          for (final e in d.edits.entries)
            if (e.key.store == store) e.key: e.value,
        },
        newLocales: {
          for (final e in d.newLocales.entries)
            if (e.key.$1 == store) e.key: e.value,
        },
        pendingVersion: store == Store.apple ? d.pendingVersion : null,
      ),
    );

/// Última lectura de Google Play que hizo la app, con su fecha.
class CachedGoogleListing {
  CachedGoogleListing({required this.snapshot, required this.readAt});
  final GoogleListingSnapshot snapshot;
  final DateTime readAt;

  Map<String, Object?> toJson() => {
        'snapshot': snapshot.toJson(),
        'readAt': readAt.toUtc().toIso8601String(),
      };

  factory CachedGoogleListing.fromJson(Map<String, Object?> j) =>
      CachedGoogleListing(
        snapshot: GoogleListingSnapshot.fromJson(
            (j['snapshot'] as Map).cast<String, Object?>()),
        readAt: DateTime.parse(j['readAt'] as String).toUtc(),
      );
}

// ------------------------------------------------------------ Marcadores

/// Id de la versión de App Store que crea el mismo Aplicar (plan §0).
const kNewVersionId = '{versión nueva}';

/// Id de la edición de Google Play que abre el mismo Aplicar (plan §0).
const kGoogleEditId = '{edición}';

/// Id del envío de Microsoft Store que crea (o reutiliza) el mismo Aplicar.
const kMicrosoftSubmissionId = '{envío}';

/// Id de la localización de [locale] en la versión que crea el mismo Aplicar.
String newVersionLocId(String locale) {
  if (locale.isEmpty || locale.contains(RegExp(r'[{}/]'))) {
    throw ArgumentError.value(locale, 'locale', 'no vale para un marcador');
  }
  return '{versión nueva/$locale}';
}

/// Id de la info de app que crea el mismo Aplicar con la versión nueva.
const kNewInfoId = '{info nueva}';

/// Id de la localización de info de [locale] en la info que crea el mismo
/// Aplicar.
String newInfoLocId(String locale) {
  if (locale.isEmpty || locale.contains(RegExp(r'[{}/]'))) {
    throw ArgumentError.value(locale, 'locale', 'no vale para un marcador');
  }
  return '{info nueva/$locale}';
}

final _placeholderPattern =
    RegExp(r'\{(?:(?:versión|info) nueva(?:/[^{}/]+)?|edición|envío)\}');

/// True si [s] es exactamente un marcador.
bool isListingPlaceholder(String s) {
  final m = _placeholderPattern.matchAsPrefix(s);
  return m != null && m.end == s.length;
}

/// Un segmento de ruta seguro: codificado, y nunca vacío, `.` ni `..`
/// (Uri.parse quitaría esos y la petición iría a otra ruta).
String encodeListingSegment(String s) {
  if (s.isEmpty || s == '.' || s == '..') {
    throw ArgumentError.value(s, 'segment', 'no vale como segmento de ruta');
  }
  return Uri.encodeComponent(s);
}

/// True si la URL de [w] lleva un marcador (también codificado con `%`) o si
/// un campo `id` del cuerpo es un marcador. El texto de la ficha nunca cuenta:
/// lo que escribe el usuario no se interpreta.
bool writeRequestHasPlaceholder(WriteRequest w) =>
    _placeholderPattern.hasMatch(w.url) ||
    _placeholderPattern.hasMatch(_decodedOrSelf(w.url)) ||
    _hasIdPlaceholder(w.body);

String _decodedOrSelf(String s) {
  try {
    return Uri.decodeFull(s);
  } on ArgumentError {
    return s;
  } on FormatException {
    return s;
  }
}

bool _hasIdPlaceholder(Object? v) => switch (v) {
      Map m => m.entries.any((e) =>
          (e.key == 'id' &&
              e.value is String &&
              isListingPlaceholder(e.value)) ||
          _hasIdPlaceholder(e.value)),
      List l => l.any(_hasIdPlaceholder),
      _ => false,
    };

/// Cambia cada marcador por su valor: en la URL, codificado como segmento;
/// en el cuerpo, solo en campos `id` cuyo valor entero es un marcador. El
/// texto de la ficha no se toca. Un marcador sin valor lanza [StateError]
/// y un valor que no vale como segmento lanza [ArgumentError]: nunca se
/// envía una petición con un marcador ni con una ruta cambiada.
WriteRequest resolveListingPlaceholders(
    WriteRequest w, Map<String, String> values) {
  String valueOf(String placeholder) {
    final v = values[placeholder];
    if (v == null) throw StateError('Falta el valor de $placeholder.');
    return v;
  }

  final url = w.url.replaceAllMapped(
      _placeholderPattern, (m) => encodeListingSegment(valueOf(m[0]!)));
  Object? walk(Object? v) {
    Object? slot(Object? key, Object? value) =>
        key == 'id' && value is String && isListingPlaceholder(value)
            ? valueOf(value)
            : walk(value);
    return switch (v) {
      Map<String, dynamic> m => <String, dynamic>{
          for (final e in m.entries) e.key: slot(e.key, e.value)
        },
      Map m => {for (final e in m.entries) e.key: slot(e.key, e.value)},
      List<dynamic> l => <dynamic>[for (final x in l) walk(x)],
      _ => v,
    };
  }

  return WriteRequest(w.method, url, walk(w.body) as Map<String, dynamic>);
}
