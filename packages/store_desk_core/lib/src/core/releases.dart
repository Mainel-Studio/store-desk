// Versiones de App Store y lanzamientos de Google Play (spec
// gestion-de-versiones, fase 1). Lógica pura: sin HTTP ni Flutter.

/// Build enlazada a una versión de App Store.
class AppleBuildRef {
  const AppleBuildRef({
    required this.id,
    required this.version,
    this.uploadedDate,
    this.processingState,
  });

  final String id;

  /// Número de build (`CFBundleVersion`).
  final String version;
  final DateTime? uploadedDate;

  /// PROCESSING, FAILED, INVALID o VALID.
  final String? processingState;

  Map<String, Object?> toJson() => {
        'id': id,
        'version': version,
        'uploadedDate': uploadedDate?.toUtc().toIso8601String(),
        'processingState': processingState,
      };
}

/// Despliegue en 7 días de una versión de App Store.
class ApplePhasedRelease {
  const ApplePhasedRelease({
    required this.id,
    required this.state,
    this.currentDayNumber,
    this.startDate,
  });

  final String id;

  /// INACTIVE, ACTIVE, PAUSED o COMPLETE.
  final String state;

  /// Día del despliegue, de 1 a 7.
  final int? currentDayNumber;
  final DateTime? startDate;

  Map<String, Object?> toJson() => {
        'id': id,
        'state': state,
        'currentDayNumber': currentDayNumber,
        'startDate': startDate?.toUtc().toIso8601String(),
      };
}

/// Una versión de App Store, tal como la devuelve la tienda.
class AppleStoreVersion {
  const AppleStoreVersion({
    required this.id,
    required this.platform,
    required this.versionString,
    this.state,
    this.releaseType,
    this.earliestReleaseDate,
    this.createdDate,
    this.build,
    this.phasedRelease,
  });

  final String id;
  final String platform;
  final String versionString;

  /// `appVersionState` o, si falta, el obsoleto `appStoreState`.
  final String? state;

  /// MANUAL, AFTER_APPROVAL o SCHEDULED.
  final String? releaseType;
  final DateTime? earliestReleaseDate;
  final DateTime? createdDate;
  final AppleBuildRef? build;
  final ApplePhasedRelease? phasedRelease;

  ReleaseStatus get status => appleReleaseStatus(state, phasedRelease?.state);

  /// Porcentaje de actualizaciones automáticas que ya la reciben, o null si
  /// aún no se publica.
  int? get rolloutPercent => appleRolloutPercent(this);

  Map<String, Object?> toJson() => {
        'id': id,
        'platform': platform,
        'versionString': versionString,
        'state': state,
        'status': status.name,
        'releaseType': releaseType,
        'earliestReleaseDate': earliestReleaseDate?.toUtc().toIso8601String(),
        'createdDate': createdDate?.toUtc().toIso8601String(),
        'build': build?.toJson(),
        'phasedRelease': phasedRelease?.toJson(),
        'rolloutPercent': rolloutPercent,
      };
}

/// Un lanzamiento de una pista de Google Play.
class GoogleTrackRelease {
  GoogleTrackRelease({
    required this.track,
    this.name,
    List<String> versionCodes = const [],
    required this.status,
    this.userFraction,
    Map<String, String> releaseNotes = const {},
    this.raw,
  })  : versionCodes = List.unmodifiable(versionCodes),
        releaseNotes = Map.unmodifiable(releaseNotes);

  /// El lanzamiento tal como lo devolvió Google. Al preparar un borrador en la
  /// misma pista, los demás lanzamientos se envían así, sin tocar nada
  /// (gestion-de-versiones, fase 2).
  final Map<String, Object?>? raw;

  /// production, beta, alpha, internal o el nombre de una pista propia.
  final String track;
  final String? name;
  final List<String> versionCodes;

  /// draft, inProgress, halted o completed.
  final String status;

  /// Fracción de usuarios (0-1) en un despliegue por fases.
  final double? userFraction;

  /// Notas de la versión por idioma (BCP-47).
  final Map<String, String> releaseNotes;

  ReleaseStatus get statusKind => googleReleaseStatus(status);

  /// Porcentaje de usuarios que lo reciben, o null si es un borrador.
  int? get rolloutPercent => switch (status) {
        'completed' => 100,
        'inProgress' || 'halted' => userFraction == null
            ? 100
            : (userFraction! * 100).clamp(0, 100).round(),
        _ => null,
      };

  /// Número de versión visible: «2.3.0» de «23 (2.3.0)», o el nombre tal cual.
  String? get versionLabel => googleVersionLabel(name);

  Map<String, Object?> toJson() => {
        'track': track,
        'name': name,
        'versionCodes': versionCodes,
        'status': status,
        'userFraction': userFraction,
        'releaseNotes': releaseNotes,
        if (raw != null) 'raw': raw,
      };

  /// JSON para la CLI y el MCP: el guardado más el estado común y el %.
  Map<String, Object?> toQueryJson() => {
        ...toJson()..remove('raw'),
        'statusKind': statusKind.name,
        'rolloutPercent': rolloutPercent,
      };

  factory GoogleTrackRelease.fromJson(Map<String, Object?> j) =>
      GoogleTrackRelease(
        track: j['track'] as String,
        name: j['name'] as String?,
        versionCodes: [
          for (final c in (j['versionCodes'] as List?) ?? const []) '$c'
        ],
        status: j['status'] as String,
        userFraction: (j['userFraction'] as num?)?.toDouble(),
        releaseNotes: {
          for (final e in ((j['releaseNotes'] as Map?) ?? const {}).entries)
            '${e.key}': '${e.value}',
        },
        raw: (j['raw'] as Map?)?.cast<String, Object?>(),
      );
}

/// Lanzamientos de todas las pistas de una app de Google Play.
class GoogleTracksSnapshot {
  GoogleTracksSnapshot(List<GoogleTrackRelease> releases,
      {List<String> bundleVersionCodes = const [],
      List<String> trackNames = const []})
      : releases = List.unmodifiable(releases),
        bundleVersionCodes = List.unmodifiable(bundleVersionCodes),
        trackNames = List.unmodifiable(trackNames);

  final List<GoogleTrackRelease> releases;

  /// versionCodes de los AAB subidos a la app (`edits.bundles`).
  final List<String> bundleVersionCodes;

  /// Nombres de todas las pistas de la app, también las que no tienen
  /// lanzamientos (las cerradas propias incluidas). Vacío en lecturas
  /// guardadas antes de que se leyeran.
  final List<String> trackNames;

  /// Pistas en las que se puede preparar un lanzamiento: las cuatro de
  /// siempre y las que haya en la app, en ese orden.
  List<String> get selectableTracks => {
        ...kGoogleStandardTracks,
        ...trackNames,
        for (final r in releases) r.track,
      }.toList();

  /// Lanzamientos de [track].
  List<GoogleTrackRelease> inTrack(String track) => [
        for (final r in releases)
          if (r.track == track) r
      ];

  Map<String, Object?> toJson() => {
        'releases': [for (final r in releases) r.toJson()],
        if (bundleVersionCodes.isNotEmpty)
          'bundleVersionCodes': bundleVersionCodes,
        if (trackNames.isNotEmpty) 'trackNames': trackNames,
      };

  factory GoogleTracksSnapshot.fromJson(Map<String, Object?> j) =>
      GoogleTracksSnapshot([
        for (final r in ((j['releases'] as List?) ?? const []).whereType<Map>())
          GoogleTrackRelease.fromJson(r.cast<String, Object?>()),
      ], bundleVersionCodes: [
        for (final c in (j['bundleVersionCodes'] as List?) ?? const []) '$c'
      ], trackNames: [
        for (final c in (j['trackNames'] as List?) ?? const []) '$c'
      ]);
}

/// Última lectura de las pistas de Google hecha por la app de escritorio. La
/// CLI y el MCP la usan para no abrir nunca una edición en Google.
class CachedGoogleTracks {
  CachedGoogleTracks({required this.snapshot, required this.readAt});
  final GoogleTracksSnapshot snapshot;
  final DateTime readAt;

  Map<String, Object?> toJson() => {
        'snapshot': snapshot.toJson(),
        'readAt': readAt.toUtc().toIso8601String(),
      };

  factory CachedGoogleTracks.fromJson(Map<String, Object?> j) =>
      CachedGoogleTracks(
        snapshot: GoogleTracksSnapshot.fromJson(
            (j['snapshot'] as Map).cast<String, Object?>()),
        readAt: DateTime.parse(j['readAt'] as String).toUtc(),
      );
}

// ------------------------------------------------------------------ Estados

/// Estado común de una versión en cualquier tienda. Siempre sale de lo que
/// dice la tienda; [other] guarda los estados que no encajan.
enum ReleaseStatus {
  draft,
  inReview,
  rejected,
  readyToRelease,
  releasing,
  paused,
  released,
  replaced,
  other,
}

const _appleDraft = {
  'PREPARE_FOR_SUBMISSION',
  'DEVELOPER_REJECTED',
  'READY_FOR_REVIEW',
  'WAITING_FOR_EXPORT_COMPLIANCE',
  'MISSING_SCREENSHOT',
};
const _appleInReview = {'WAITING_FOR_REVIEW', 'IN_REVIEW'};
const _appleRejected = {'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'};
const _appleReady = {
  'PENDING_DEVELOPER_RELEASE',
  'PENDING_APPLE_RELEASE',
  'ACCEPTED',
  'PROCESSING_FOR_DISTRIBUTION',
  'PENDING_CONTRACT',
};
const _appleLive = {'READY_FOR_DISTRIBUTION', 'READY_FOR_SALE'};

/// Estado común de una versión de App Store a partir de su estado y del de
/// su despliegue en 7 días.
ReleaseStatus appleReleaseStatus(String? state, String? phasedState) {
  if (state == null) return ReleaseStatus.other;
  if (_appleDraft.contains(state)) return ReleaseStatus.draft;
  if (_appleInReview.contains(state)) return ReleaseStatus.inReview;
  if (_appleRejected.contains(state)) return ReleaseStatus.rejected;
  if (_appleReady.contains(state)) return ReleaseStatus.readyToRelease;
  if (state == 'REPLACED_WITH_NEW_VERSION') return ReleaseStatus.replaced;
  if (_appleLive.contains(state)) {
    return switch (phasedState) {
      'ACTIVE' => ReleaseStatus.releasing,
      'PAUSED' => ReleaseStatus.paused,
      _ => ReleaseStatus.released,
    };
  }
  return ReleaseStatus.other;
}

/// Estado común de un lanzamiento de Google Play.
ReleaseStatus googleReleaseStatus(String status) => switch (status) {
      'draft' => ReleaseStatus.draft,
      'inProgress' => ReleaseStatus.releasing,
      'halted' => ReleaseStatus.paused,
      'completed' => ReleaseStatus.released,
      _ => ReleaseStatus.other,
    };

/// Porcentaje de cada día del despliegue en 7 días de Apple.
const kApplePhasedPercents = [1, 2, 5, 10, 20, 50, 100];

int? appleRolloutPercent(AppleStoreVersion v) {
  final status = v.status;
  if (status == ReleaseStatus.replaced) return 100;
  if (status != ReleaseStatus.released &&
      status != ReleaseStatus.releasing &&
      status != ReleaseStatus.paused) {
    return null;
  }
  final phased = v.phasedRelease;
  if (phased == null ||
      phased.state == 'COMPLETE' ||
      phased.state == 'INACTIVE') {
    return 100;
  }
  final day = phased.currentDayNumber;
  if (day == null || day < 1) return kApplePhasedPercents.first;
  return kApplePhasedPercents[(day - 1).clamp(0, 6)];
}

final _nameWithVersion = RegExp(r'\(([^()]+)\)\s*$');

/// Número visible de un lanzamiento de Google: lo de dentro del último
/// paréntesis («23 (2.3.0)» → «2.3.0»), o el nombre tal cual. Null si no hay
/// nombre.
String? googleVersionLabel(String? name) {
  final n = name?.trim();
  if (n == null || n.isEmpty) return null;
  final m = _nameWithVersion.firstMatch(n);
  final inner = m?.group(1)?.trim();
  return (inner == null || inner.isEmpty) ? n : inner;
}

// ---------------------------------------------------------------- Agrupación

/// Una versión de Store Desk: el mismo número en las dos tiendas.
class VersionRow {
  VersionRow({
    required this.version,
    List<AppleStoreVersion> apple = const [],
    List<GoogleTrackRelease> google = const [],
  })  : apple = List.unmodifiable(apple),
        google = List.unmodifiable(google);

  /// Número visible, o null para lanzamientos de Google sin nombre.
  final String? version;
  final List<AppleStoreVersion> apple;
  final List<GoogleTrackRelease> google;

  Map<String, Object?> toJson() => {
        'version': version,
        'apple': [for (final v in apple) v.toJson()],
        'google': [for (final r in google) r.toQueryJson()],
      };
}

/// Orden de las pistas de Google dentro de una fila.
const _trackOrder = ['production', 'beta', 'alpha', 'internal'];

int _trackRank(String t) {
  final i = _trackOrder.indexOf(t);
  return i < 0 ? _trackOrder.length : i;
}

/// Compara números de versión de mayor a menor: por componentes numéricos
/// («2.10» va antes que «2.9»); lo que no es número va detrás, por texto.
int compareVersionsDesc(String? a, String? b) {
  if (a == b) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  final pa = _numericParts(a);
  final pb = _numericParts(b);
  if (pa == null && pb == null) return b.compareTo(a);
  if (pa == null) return 1;
  if (pb == null) return -1;
  for (var i = 0; i < pa.length || i < pb.length; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return y.compareTo(x);
  }
  return b.compareTo(a);
}

List<int>? _numericParts(String v) {
  final parts = v.split('.');
  final out = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null) return null;
    out.add(n);
  }
  return out;
}

/// Junta las versiones de App Store y los lanzamientos de Google por número
/// de versión, de la más nueva a la más antigua. Con [applePlatform], solo
/// las versiones de App Store de esa plataforma.
List<VersionRow> buildVersionRows({
  List<AppleStoreVersion> apple = const [],
  List<GoogleTrackRelease> google = const [],
  String? applePlatform,
}) {
  final appleBy = <String?, List<AppleStoreVersion>>{};
  final googleBy = <String?, List<GoogleTrackRelease>>{};
  for (final v in apple) {
    if (applePlatform != null && v.platform != applePlatform) continue;
    appleBy.putIfAbsent(v.versionString, () => []).add(v);
  }
  for (final r in google) {
    googleBy.putIfAbsent(r.versionLabel, () => []).add(r);
  }
  final keys = {...appleBy.keys, ...googleBy.keys}.toList()
    ..sort(compareVersionsDesc);
  return [
    for (final k in keys)
      VersionRow(
        version: k,
        apple: [...?appleBy[k]]
          ..sort((a, b) => a.platform.compareTo(b.platform)),
        google: [...?googleBy[k]]
          ..sort((a, b) => _trackRank(a.track).compareTo(_trackRank(b.track))),
      ),
  ];
}

// ------------------------------------------------------- Versión o app

/// Si un dato viaja con la versión o es de toda la app (tabla de la spec).
enum VersionScope { version, app, none }

/// Datos que la pantalla «Versiones» etiqueta.
enum VersionDatum {
  binary,
  whatsNew,
  description,
  keywords,
  nameAndSubtitle,
  screenshots,
  reviewDetails,
  rollout,
}

/// Alcance de cada dato en App Store y en Google Play (spec
/// gestion-de-versiones, «Lo que es de la versión y lo que es de la app»).
const Map<VersionDatum, (VersionScope apple, VersionScope google)>
    kVersionScope = {
  VersionDatum.binary: (VersionScope.version, VersionScope.version),
  VersionDatum.whatsNew: (VersionScope.version, VersionScope.version),
  VersionDatum.description: (VersionScope.version, VersionScope.app),
  VersionDatum.keywords: (VersionScope.version, VersionScope.none),
  VersionDatum.nameAndSubtitle: (VersionScope.app, VersionScope.app),
  VersionDatum.screenshots: (VersionScope.version, VersionScope.app),
  VersionDatum.reviewDetails: (VersionScope.version, VersionScope.none),
  VersionDatum.rollout: (VersionScope.version, VersionScope.version),
};

// ------------------------------------------------------------ Borrador

/// Límite de las notas de un lanzamiento de Google Play, por idioma.
const kGoogleReleaseNotesLimit = 500;

/// Las pistas que tiene toda app de Google Play: prueba interna, cerrada
/// (alpha), abierta (beta) y producción.
const kGoogleStandardTracks = ['internal', 'alpha', 'beta', 'production'];

/// Un Android App Bundle (.aab) elegido en el Mac para subirlo con la
/// versión. Lo que dice su manifiesto se lee al elegirlo; al enviar se
/// comprueba que el archivo sigue siendo el mismo ([sha256]).
class GoogleBundleFile {
  const GoogleBundleFile({
    required this.path,
    required this.packageName,
    required this.versionCode,
    this.versionName,
    required this.size,
    required this.sha256,
  });

  /// Ruta del archivo en el Mac.
  final String path;
  final String packageName;
  final String versionCode;
  final String? versionName;

  /// Tamaño en bytes.
  final int size;

  /// SHA-256 en hexadecimal (minúsculas).
  final String sha256;

  /// Nombre del archivo, sin carpetas.
  String get fileName => path.split(RegExp(r'[/\\]')).last;

  Map<String, Object?> toJson() => {
        'path': path,
        'packageName': packageName,
        'versionCode': versionCode,
        if (versionName != null) 'versionName': versionName,
        'size': size,
        'sha256': sha256,
      };

  factory GoogleBundleFile.fromJson(Map<String, Object?> j) => GoogleBundleFile(
        path: j['path'] as String,
        packageName: j['packageName'] as String,
        versionCode: '${j['versionCode']}',
        versionName: j['versionName'] as String?,
        size: (j['size'] as num).toInt(),
        sha256: j['sha256'] as String,
      );

  @override
  bool operator ==(Object other) =>
      other is GoogleBundleFile &&
      other.path == path &&
      other.packageName == packageName &&
      other.versionCode == versionCode &&
      other.versionName == versionName &&
      other.size == size &&
      other.sha256 == sha256;

  @override
  int get hashCode =>
      Object.hash(path, packageName, versionCode, versionName, size, sha256);
}

/// Versión que Manel está preparando (gestion-de-versiones, fase 2). Vive
/// solo en el archivo local hasta Aplicar. Las novedades de App Store y el
/// alta de la versión no están aquí: son del borrador de «Textos»
/// (`ListingDraft.pendingVersion` y `appleWhatsNew`).
class ReleaseDraft {
  ReleaseDraft({
    required this.versionString,
    this.applePlatform,
    this.appleBuildId,
    this.appleBuildVersion,
    this.appleReleaseType,
    this.appleEarliestReleaseDate,
    this.applePhased,
    this.google = false,
    List<String> googleVersionCodes = const [],
    this.googleName,
    Map<String, String> googleNotes = const {},
    this.googleTrack = 'production',
    this.googleBundle,
  })  : googleVersionCodes = List.unmodifiable(googleVersionCodes),
        googleNotes = Map.unmodifiable(googleNotes);

  final String versionString;

  /// Plataforma de App Store de la versión; null si no se prepara en Apple.
  final String? applePlatform;
  final String? appleBuildId;

  /// Número de la build elegida, solo para mostrarlo.
  final String? appleBuildVersion;

  /// MANUAL, AFTER_APPROVAL o SCHEDULED; null deja el que tenga la versión.
  final String? appleReleaseType;
  final DateTime? appleEarliestReleaseDate;

  /// true activa el despliegue en 7 días, false lo quita; null no lo toca.
  final bool? applePhased;

  /// Si se prepara un lanzamiento (siempre en borrador) en Google Play.
  final bool google;
  final List<String> googleVersionCodes;
  final String? googleName;
  final Map<String, String> googleNotes;

  /// Pista del lanzamiento: `internal`, `alpha`, `beta`, `production` o una
  /// pista cerrada propia.
  final String googleTrack;

  /// .aab que se sube con el lanzamiento; null si solo se usan versionCodes
  /// que ya están en Google Play. Su versionCode va en [googleVersionCodes].
  final GoogleBundleFile? googleBundle;

  bool get apple => applePlatform != null;

  ReleaseDraft copyWith({
    String? versionString,
    String? Function()? applePlatform,
    String? Function()? appleBuildId,
    String? Function()? appleBuildVersion,
    String? Function()? appleReleaseType,
    DateTime? Function()? appleEarliestReleaseDate,
    bool? Function()? applePhased,
    bool? google,
    List<String>? googleVersionCodes,
    String? Function()? googleName,
    Map<String, String>? googleNotes,
    String? googleTrack,
    GoogleBundleFile? Function()? googleBundle,
  }) =>
      ReleaseDraft(
        versionString: versionString ?? this.versionString,
        applePlatform:
            applePlatform == null ? this.applePlatform : applePlatform(),
        appleBuildId: appleBuildId == null ? this.appleBuildId : appleBuildId(),
        appleBuildVersion: appleBuildVersion == null
            ? this.appleBuildVersion
            : appleBuildVersion(),
        appleReleaseType: appleReleaseType == null
            ? this.appleReleaseType
            : appleReleaseType(),
        appleEarliestReleaseDate: appleEarliestReleaseDate == null
            ? this.appleEarliestReleaseDate
            : appleEarliestReleaseDate(),
        applePhased: applePhased == null ? this.applePhased : applePhased(),
        google: google ?? this.google,
        googleVersionCodes: googleVersionCodes ?? this.googleVersionCodes,
        googleName: googleName == null ? this.googleName : googleName(),
        googleNotes: googleNotes ?? this.googleNotes,
        googleTrack: googleTrack ?? this.googleTrack,
        googleBundle: googleBundle == null ? this.googleBundle : googleBundle(),
      );

  /// Solo lo de App Store (al separar una app, se queda en la original).
  ReleaseDraft? get appleOnly => apple
      ? ReleaseDraft(
          versionString: versionString,
          applePlatform: applePlatform,
          appleBuildId: appleBuildId,
          appleBuildVersion: appleBuildVersion,
          appleReleaseType: appleReleaseType,
          appleEarliestReleaseDate: appleEarliestReleaseDate,
          applePhased: applePhased,
        )
      : null;

  /// Solo lo de Google Play (al separar una app, pasa a la nueva).
  ReleaseDraft? get googleOnly => google
      ? ReleaseDraft(
          versionString: versionString,
          google: true,
          googleVersionCodes: googleVersionCodes,
          googleName: googleName,
          googleNotes: googleNotes,
          googleTrack: googleTrack,
          googleBundle: googleBundle,
        )
      : null;

  /// Al unir dos apps: lo de esta gana; la tienda que esta no prepara se
  /// toma de [other] (una app solo de Apple y otra solo de Google suman).
  ReleaseDraft fillFrom(ReleaseDraft other) {
    var out = this;
    if (!apple && other.apple) {
      out = out.copyWith(
        applePlatform: () => other.applePlatform,
        appleBuildId: () => other.appleBuildId,
        appleBuildVersion: () => other.appleBuildVersion,
        appleReleaseType: () => other.appleReleaseType,
        appleEarliestReleaseDate: () => other.appleEarliestReleaseDate,
        applePhased: () => other.applePhased,
      );
    }
    if (!google && other.google) {
      out = out.copyWith(
        google: true,
        googleVersionCodes: other.googleVersionCodes,
        googleName: () => other.googleName,
        googleNotes: other.googleNotes,
        googleTrack: other.googleTrack,
        googleBundle: () => other.googleBundle,
      );
    }
    return out;
  }

  Map<String, Object?> toJson() => {
        'versionString': versionString,
        if (applePlatform != null) 'applePlatform': applePlatform,
        if (appleBuildId != null) 'appleBuildId': appleBuildId,
        if (appleBuildVersion != null) 'appleBuildVersion': appleBuildVersion,
        if (appleReleaseType != null) 'appleReleaseType': appleReleaseType,
        if (appleEarliestReleaseDate != null)
          'appleEarliestReleaseDate':
              appleEarliestReleaseDate!.toUtc().toIso8601String(),
        if (applePhased != null) 'applePhased': applePhased,
        if (google) 'google': true,
        if (googleVersionCodes.isNotEmpty)
          'googleVersionCodes': googleVersionCodes,
        if (googleName != null) 'googleName': googleName,
        if (googleNotes.isNotEmpty) 'googleNotes': googleNotes,
        if (googleTrack != 'production') 'googleTrack': googleTrack,
        if (googleBundle != null) 'googleBundle': googleBundle!.toJson(),
      };

  factory ReleaseDraft.fromJson(Map<String, Object?> j) => ReleaseDraft(
        versionString: j['versionString'] as String,
        applePlatform: j['applePlatform'] as String?,
        appleBuildId: j['appleBuildId'] as String?,
        appleBuildVersion: j['appleBuildVersion'] as String?,
        appleReleaseType: j['appleReleaseType'] as String?,
        appleEarliestReleaseDate: j['appleEarliestReleaseDate'] == null
            ? null
            : DateTime.parse(j['appleEarliestReleaseDate'] as String).toUtc(),
        applePhased: j['applePhased'] as bool?,
        google: j['google'] == true,
        googleVersionCodes: [
          for (final c in (j['googleVersionCodes'] as List?) ?? const []) '$c'
        ],
        googleName: j['googleName'] as String?,
        googleNotes: {
          for (final e in ((j['googleNotes'] as Map?) ?? const {}).entries)
            '${e.key}': '${e.value}',
        },
        googleTrack: j['googleTrack'] as String? ?? 'production',
        googleBundle: j['googleBundle'] is Map
            ? GoogleBundleFile.fromJson(
                (j['googleBundle'] as Map).cast<String, Object?>())
            : null,
      );
}
