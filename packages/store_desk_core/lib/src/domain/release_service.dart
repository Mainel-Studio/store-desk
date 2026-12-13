import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/write_progress.dart';
import '../core/models.dart';
import '../core/releases.dart';
import '../core/api_exception.dart';
import '../ports/release_writing.dart';
import 'listing_preview.dart';
import 'listing_service.dart';

// Preparar una versión (spec gestion-de-versiones, fase 2). Nada de aquí
// envía a revisión ni publica: no existe ningún paso que lo haga.

/// Pasos propios de Versiones (los de textos son de [ListingPlan]).
enum ReleaseStepKind {
  appleReleaseType,
  appleAttachBuild,
  applePhasedOn,
  applePhasedOff,
  googleInsertEdit,
  googleUploadBundle,
  googleUpdateTrack,
  googleCommit,
}

class ReleaseStep {
  const ReleaseStep({
    required this.store,
    required this.kind,
    required this.request,
    this.before,
    this.after,
    this.track,
  });
  final Store store;
  final ReleaseStepKind kind;
  final WriteRequest request;

  /// Pista de Google del lanzamiento (`googleUpdateTrack`).
  final String? track;

  /// Lo que hay y lo que quedará, en texto, para la confirmación.
  final String? before;
  final String? after;

  String toText() => '${store.name} ${kind.name}\n${request.toText()}';
}

/// Lo que impide aplicar nada (se corrige en el borrador).
class ReleaseBlocker {
  const ReleaseBlocker(this.store, this.reason, [this.detail]);
  final Store store;

  /// Clave estable: la pantalla la traduce.
  final String reason;
  final String? detail;

  @override
  bool operator ==(Object other) =>
      other is ReleaseBlocker &&
      other.store == store &&
      other.reason == reason &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(store, reason, detail);

  @override
  String toString() =>
      'ReleaseBlocker(${store.name}, $reason${detail == null ? '' : ', $detail'})';
}

/// Lo que no hace falta o no se puede hacer, sin bloquear el resto.
class ReleaseSkip {
  const ReleaseSkip(this.store, this.reason, [this.detail]);
  final Store store;
  final String reason;
  final String? detail;

  @override
  bool operator ==(Object other) =>
      other is ReleaseSkip &&
      other.store == store &&
      other.reason == reason &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(store, reason, detail);

  @override
  String toString() =>
      'ReleaseSkip(${store.name}, $reason${detail == null ? '' : ', $detail'})';
}

class ReleasePlan {
  ReleasePlan({
    required this.draft,
    ListingPlan? listing,
    List<ReleaseStep> steps = const [],
    List<ReleaseBlocker> blockers = const [],
    List<ReleaseSkip> skipped = const [],
    this.appleVersion,
    this.googleReplacedDraft,
    List<GoogleTrackRelease> googleKept = const [],
  })  : listing = listing ?? ListingPlan(),
        steps = List.unmodifiable(steps),
        blockers = List.unmodifiable(blockers),
        skipped = List.unmodifiable(skipped),
        googleKept = List.unmodifiable(googleKept);

  final ReleaseDraft draft;

  /// Alta de la versión y novedades de App Store, con el motor de «Textos».
  final ListingPlan listing;
  final List<ReleaseStep> steps;
  final List<ReleaseBlocker> blockers;
  final List<ReleaseSkip> skipped;

  /// Versión editable de App Store que se prepara; null si se crea.
  final AppleStoreVersion? appleVersion;

  /// Borrador de la pista de Google que el nuevo sustituye.
  final GoogleTrackRelease? googleReplacedDraft;

  /// Lanzamientos de la pista que se conservan tal cual.
  final List<GoogleTrackRelease> googleKept;

  bool get isEmpty => listing.steps.isEmpty && steps.isEmpty;
  bool get canApply => blockers.isEmpty && !isEmpty;

  String toText() => [
        listing.toText(),
        for (final s in steps) s.toText(),
        for (final b in blockers) 'block $b',
        for (final s in skipped) 'skip $s',
      ].join('\n--\n');

  @override
  bool operator ==(Object other) =>
      other is ReleasePlan && other.toText() == toText();

  @override
  int get hashCode => toText().hashCode;
}

/// Versión editable de [platform], si la hay.
AppleStoreVersion? editableAppleVersion(
        List<AppleStoreVersion> versions, String platform) =>
    versions
        .where((v) => v.platform == platform && isEditableState(v.state))
        .firstOrNull;

/// El borrador de «Textos» reducido a lo que toca Versiones: el alta de la
/// versión y las novedades de App Store de esa plataforma.
ListingDraft releaseListingDraft(ListingDraft texts, ReleaseDraft draft,
    {required bool createVersion}) {
  final platform = draft.applePlatform;
  return ListingDraft(
    edits: {
      for (final e in texts.edits.entries)
        if (e.key.store == Store.apple &&
            e.key.field == ListingField.appleWhatsNew &&
            (e.key.platform == null || e.key.platform == platform))
          e.key: e.value,
    },
    pendingVersion: createVersion && platform != null
        ? PendingVersion(platform: platform, versionString: draft.versionString)
        : null,
  );
}

/// Calcula qué se enviaría. Solo construye peticiones.
ReleasePlan planRelease(
  LinkedApp app, {
  required ReleaseDraft draft,
  ListingDraft? texts,
  AppleListingSnapshot? appleListing,
  List<AppleStoreVersion>? appleVersions,
  GoogleTracksSnapshot? googleTracks,
  required ReleaseRequests requests,
}) {
  final blockers = <ReleaseBlocker>[];
  final skipped = <ReleaseSkip>[];
  final steps = <ReleaseStep>[];
  var listing = ListingPlan();
  AppleStoreVersion? editable;
  GoogleTrackRelease? replaced;
  var kept = const <GoogleTrackRelease>[];

  if (draft.versionString.trim().isEmpty) {
    blockers.add(const ReleaseBlocker(Store.apple, 'noVersionString'));
  }

  // ------------------------------------------------------------ App Store
  final platform = draft.applePlatform;
  if (platform != null) {
    final appId = app.appleAppId;
    if (appId == null) {
      blockers.add(const ReleaseBlocker(Store.apple, 'noAppleApp'));
    } else if (appleVersions == null || appleListing == null) {
      blockers.add(const ReleaseBlocker(Store.apple, 'noAppleReading'));
    } else {
      editable = editableAppleVersion(appleVersions, platform);
      final pending = texts?.pendingVersion;
      if (editable != null && editable.versionString != draft.versionString) {
        // Solo cabe una versión editable por plataforma.
        blockers.add(ReleaseBlocker(
            Store.apple, 'otherEditableVersion', editable.versionString));
      } else if (pending != null &&
          (pending.platform != platform ||
              pending.versionString != draft.versionString)) {
        blockers.add(ReleaseBlocker(Store.apple, 'textsPendingVersionDiffers',
            '${pending.platform} ${pending.versionString}'));
      } else if (editable == null &&
          appleVersions.any((v) =>
              v.platform == platform &&
              v.versionString == draft.versionString)) {
        blockers.add(ReleaseBlocker(
            Store.apple, 'versionAlreadyExists', draft.versionString));
      } else {
        final create = editable == null;
        listing = previewListingPlan(
          requests: requests.listing,
          app,
          apple: appleListing,
          draft: releaseListingDraft(texts ?? ListingDraft(), draft,
              createVersion: create),
        ).plan;
        for (final s in listing.skipped) {
          skipped.add(ReleaseSkip(Store.apple, s.reason, s.key.locale));
        }
        final versionId = editable?.id ?? kNewVersionId;
        _planAppleOwn(draft, editable, versionId, steps, blockers, skipped,
            requests.apple);
      }
    }
  }

  // ---------------------------------------------------------- Google Play
  if (draft.google) {
    final pkg = app.googlePackage;
    final track = draft.googleTrack.trim();
    final bundle = draft.googleBundle;
    if (pkg == null) {
      blockers.add(const ReleaseBlocker(Store.google, 'noGoogleApp'));
    } else if (googleTracks == null) {
      blockers.add(const ReleaseBlocker(Store.google, 'noGoogleReading'));
    } else if (track.isEmpty) {
      blockers.add(const ReleaseBlocker(Store.google, 'noTrack'));
    } else {
      final inTrack = googleTracks.inTrack(track);
      kept = [
        for (final r in inTrack)
          if (r.status != 'draft') r
      ];
      replaced = inTrack.where((r) => r.status == 'draft').firstOrNull;
      final before = blockers.length;
      final codes = draft.googleVersionCodes;
      if (bundle != null) {
        if (bundle.packageName != pkg) {
          blockers.add(ReleaseBlocker(
              Store.google, 'bundleOtherPackage', bundle.packageName));
        }
        if (googleTracks.bundleVersionCodes.contains(bundle.versionCode)) {
          // Google no deja subir dos veces el mismo versionCode: se elige
          // el que ya está sin subir nada.
          blockers.add(ReleaseBlocker(
              Store.google, 'bundleAlreadyUploaded', bundle.versionCode));
        }
        if (!codes.contains(bundle.versionCode)) {
          blockers.add(ReleaseBlocker(
              Store.google, 'bundleCodeNotInRelease', bundle.versionCode));
        }
      }
      if (codes.isEmpty) {
        blockers.add(const ReleaseBlocker(Store.google, 'noVersionCodes'));
      }
      for (final c in codes) {
        if (int.tryParse(c) == null) {
          blockers.add(ReleaseBlocker(Store.google, 'badVersionCode', c));
        } else if (c == bundle?.versionCode) {
          // El que se sube ahora: aún no está en Google Play.
        } else if (googleTracks.bundleVersionCodes.isNotEmpty &&
            !googleTracks.bundleVersionCodes.contains(c)) {
          blockers.add(ReleaseBlocker(Store.google, 'unknownVersionCode', c));
        } else if (kept.any((r) => r.versionCodes.contains(c))) {
          blockers.add(ReleaseBlocker(
              Store.google,
              track == 'production' ? 'alreadyInProduction' : 'alreadyInTrack',
              c));
        }
      }
      for (final e in draft.googleNotes.entries) {
        if (listingLength(e.value) > kGoogleReleaseNotesLimit) {
          blockers.add(ReleaseBlocker(Store.google, 'notesTooLong', e.key));
        }
      }
      if (kept.any((r) => r.raw == null)) {
        // Una lectura guardada antes de la fase 2 no trae el JSON original:
        // sin él no se puede enviar la pista sin tocar lo demás.
        blockers.add(const ReleaseBlocker(Store.google, 'readingOutdated'));
      }
      if (blockers.length == before) {
        final release = googleDraftRelease(draft);
        if (bundle == null &&
            replaced != null &&
            _deepEq(replaced.raw, release)) {
          skipped.add(const ReleaseSkip(Store.google, 'unchanged'));
        } else {
          steps
            ..add(ReleaseStep(
              store: Store.google,
              kind: ReleaseStepKind.googleInsertEdit,
              request: requests.google.insertEdit(pkg),
            ))
            ..addAll([
              if (bundle != null)
                ReleaseStep(
                  store: Store.google,
                  kind: ReleaseStepKind.googleUploadBundle,
                  request:
                      requests.google.uploadBundle(pkg, kGoogleEditId, bundle),
                  after: '${bundle.fileName} · ${bundle.versionCode}',
                ),
            ])
            ..add(ReleaseStep(
              store: Store.google,
              kind: ReleaseStepKind.googleUpdateTrack,
              request: requests.google.updateTrack(pkg, kGoogleEditId, track,
                  [for (final r in kept) r.raw!, release]),
              before: replaced == null ? null : _googleLabel(replaced),
              after: '${release['name'] ?? codes.join(', ')}',
              track: track,
            ))
            ..add(ReleaseStep(
              store: Store.google,
              kind: ReleaseStepKind.googleCommit,
              request: requests.google.commit(pkg, kGoogleEditId),
            ));
        }
      }
    }
  }

  return ReleasePlan(
    draft: draft,
    listing: listing,
    steps: steps,
    blockers: blockers,
    skipped: skipped,
    appleVersion: editable,
    googleReplacedDraft: replaced,
    googleKept: kept,
  );
}

String _googleLabel(GoogleTrackRelease r) =>
    r.name ?? r.versionCodes.join(', ');

/// El lanzamiento borrador de Google, tal como se envía.
Map<String, Object?> googleDraftRelease(ReleaseDraft d) {
  final name = d.googleName?.trim();
  final langs = d.googleNotes.keys.toList()..sort();
  return {
    if (name != null && name.isNotEmpty) 'name': name,
    'versionCodes': d.googleVersionCodes,
    'status': 'draft',
    if (langs.isNotEmpty)
      'releaseNotes': [
        for (final l in langs) {'language': l, 'text': d.googleNotes[l]},
      ],
  };
}

void _planAppleOwn(
  ReleaseDraft draft,
  AppleStoreVersion? editable,
  String versionId,
  List<ReleaseStep> steps,
  List<ReleaseBlocker> blockers,
  List<ReleaseSkip> skipped,
  AppleReleaseRequests requests,
) {
  final type = draft.appleReleaseType;
  if (type != null) {
    final date = draft.appleEarliestReleaseDate;
    if (type == 'SCHEDULED' && date == null) {
      blockers.add(const ReleaseBlocker(Store.apple, 'scheduledWithoutDate'));
    } else if (editable != null &&
        editable.releaseType == type &&
        (type != 'SCHEDULED' ||
            editable.earliestReleaseDate?.toUtc() == date!.toUtc())) {
      skipped.add(const ReleaseSkip(Store.apple, 'releaseTypeUnchanged'));
    } else {
      steps.add(ReleaseStep(
        store: Store.apple,
        kind: ReleaseStepKind.appleReleaseType,
        request: requests.releaseType(versionId, type,
            earliestReleaseDate: type == 'SCHEDULED' ? date : null),
        before: editable?.releaseType,
        after: type,
      ));
    }
  }
  final build = draft.appleBuildId;
  if (build != null) {
    if (editable?.build?.id == build) {
      skipped.add(const ReleaseSkip(Store.apple, 'buildUnchanged'));
    } else {
      steps.add(ReleaseStep(
        store: Store.apple,
        kind: ReleaseStepKind.appleAttachBuild,
        request: requests.attachBuild(versionId, build),
        before: editable?.build?.version,
        after: draft.appleBuildVersion ?? build,
      ));
    }
  }
  final phased = draft.applePhased;
  final current = editable?.phasedRelease;
  if (phased == true) {
    if (current != null) {
      skipped.add(const ReleaseSkip(Store.apple, 'phasedUnchanged'));
    } else {
      steps.add(ReleaseStep(
        store: Store.apple,
        kind: ReleaseStepKind.applePhasedOn,
        request: requests.enablePhasedRelease(versionId),
      ));
    }
  } else if (phased == false && current != null) {
    if (current.state != 'INACTIVE') {
      skipped.add(ReleaseSkip(Store.apple, 'phasedStarted', current.state));
    } else {
      steps.add(ReleaseStep(
        store: Store.apple,
        kind: ReleaseStepKind.applePhasedOff,
        request: requests.disablePhasedRelease(current.id),
      ));
    }
  }
}

bool _deepEq(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_deepEq(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEq(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

// ---------------------------------------------------------------- Apply

enum ReleaseStepOutcome { ok, failed, conflict, skipped }

class ReleaseStepResult {
  const ReleaseStepResult({
    required this.step,
    required this.outcome,
    this.error,
    this.reason,
  });
  final ReleaseStep step;
  final ReleaseStepOutcome outcome;
  final ApiException? error;
  final String? reason;
}

class ReleaseApplyResult {
  const ReleaseApplyResult({
    required this.listing,
    this.perStep = const [],
    this.googleCleanupError,
  });
  final ListingApplyResult listing;
  final List<ReleaseStepResult> perStep;
  final ApiException? googleCleanupError;
}

typedef AppleVersionsReread = Future<List<AppleStoreVersion>> Function();
typedef GoogleTrackReread = Future<List<GoogleTrackRelease>> Function(
    String editId, String track);
typedef GoogleEditDelete = Future<void> Function(String editId);

/// Sube el .aab a la edición abierta y devuelve el versionCode que Google
/// le reconoce.
/// [onBytes] avisa de lo subido.
typedef GoogleBundleUpload = Future<String> Function(
    String editId, GoogleBundleFile file,
    {void Function(int sent, int total)? onBytes});

ApiException _asApi(Object e) => e is ApiException ? e : ApiException(0, '$e');

/// Ejecuta [plan] en orden: primero el alta de la versión y las novedades
/// (motor de «Textos»), luego los pasos propios de App Store y por último
/// Google. Nunca envía una petición con un marcador sin resolver.
///
/// App Store: si la versión se crea aquí, su id se busca releyendo las
/// versiones ([appleVersions]); cada paso falla o sale por su cuenta.
/// Google: si hay .aab, se sube primero ([googleUpload]) y su versionCode
/// tiene que ser el leído al elegirlo. Dentro de la edición se relee la
/// pista del lanzamiento ([googleTrack]);
/// si lo que no es borrador ya no es lo simulado, no se envía nada y la
/// edición se borra ([googleDeleteEdit]). Un fallo antes del commit también
/// la borra; un commit sin respuesta clara no (podría estar aplicado).
Future<ReleaseApplyResult> applyRelease(
  ReleasePlan plan, {
  required ListingSender appleSend,
  required ListingReread appleListingReread,
  required AppleVersionsReread appleVersions,
  required ListingSender googleSend,
  required GoogleTrackReread googleTrack,
  required GoogleEditDelete googleDeleteEdit,
  GoogleBundleUpload? googleUpload,
  required ReleaseRequests requests,
  WriteProgressFn? onProgress,
}) async {
  if (!plan.canApply) {
    throw StateError('El plan tiene bloqueos o está vacío.');
  }
  // Avance: una unidad por petición enviada (textos y pasos propios).
  final meter = WriteProgressMeter(
      plan.listing.steps.length + plan.steps.length, onProgress);
  appleSend = countedSend(appleSend, meter, Store.apple);
  googleSend = countedSend(googleSend, meter, Store.google);
  final listing = await applyListingChanges(
    requests: requests.listing,
    plan.listing,
    appleSend: appleSend,
    googleSend: (_) =>
        throw StateError('Versiones no escribe textos de Google'),
    appleReread: appleListingReread,
  );
  final results = <ReleaseStepResult>[];

  // ------------------------------------------------------- App Store
  final apple = [
    for (final s in plan.steps)
      if (s.store == Store.apple) s
  ];
  if (apple.isNotEmpty) {
    final values = <String, String>{};
    String? why;
    if (apple.any((s) => writeRequestHasPlaceholder(s.request))) {
      final create = listing.perStep
          .where((r) => r.step.kind == ListingStepKind.createVersion)
          .firstOrNull;
      if (create == null || create.outcome != ListingStepOutcome.ok) {
        why = 'createVersionFailed';
      } else {
        try {
          final v = (await appleVersions())
              .where((v) =>
                  v.platform == plan.draft.applePlatform &&
                  v.versionString == plan.draft.versionString &&
                  isEditableState(v.state))
              .firstOrNull;
          if (v == null) {
            why = 'newVersionNotFound';
          } else {
            values[kNewVersionId] = v.id;
          }
        } catch (e) {
          why = 'rereadFailed: ${_asApi(e).message}';
        }
      }
    }
    for (final s in apple) {
      var req = s.request;
      if (writeRequestHasPlaceholder(req)) {
        if (why != null) {
          results.add(ReleaseStepResult(
              step: s, outcome: ReleaseStepOutcome.skipped, reason: why));
          continue;
        }
        req = resolveListingPlaceholders(req, values);
        if (writeRequestHasPlaceholder(req)) {
          results.add(ReleaseStepResult(
              step: s,
              outcome: ReleaseStepOutcome.skipped,
              reason: 'unresolvedPlaceholder'));
          continue;
        }
      }
      try {
        await appleSend(req);
        results.add(ReleaseStepResult(step: s, outcome: ReleaseStepOutcome.ok));
      } catch (e) {
        results.add(ReleaseStepResult(
            step: s, outcome: ReleaseStepOutcome.failed, error: _asApi(e)));
      }
    }
  }

  // ------------------------------------------------------ Google Play
  final google = [
    for (final s in plan.steps)
      if (s.store == Store.google) s
  ];
  ApiException? cleanup;
  if (google.isNotEmpty) {
    cleanup = await _applyGoogle(plan, google, results, googleSend, googleTrack,
        googleDeleteEdit, googleUpload, meter);
  }
  meter.finish();
  return ReleaseApplyResult(
      listing: listing, perStep: results, googleCleanupError: cleanup);
}

Future<ApiException?> _applyGoogle(
  ReleasePlan plan,
  List<ReleaseStep> google,
  List<ReleaseStepResult> results,
  ListingSender send,
  GoogleTrackReread readTrack,
  GoogleEditDelete deleteEdit,
  GoogleBundleUpload? upload,
  WriteProgressMeter meter,
) async {
  final start = results.length;
  String? editId;
  var unknown = false;
  String? stopReason;

  for (final s in google) {
    if (stopReason != null) {
      results.add(ReleaseStepResult(
          step: s, outcome: ReleaseStepOutcome.skipped, reason: stopReason));
      continue;
    }
    try {
      if (s.kind == ReleaseStepKind.googleInsertEdit) {
        final resp = await send(s.request);
        final id = resp['id'];
        if (id is! String || id.isEmpty) {
          throw ApiException(0, 'Google no devolvió el id de la edición.');
        }
        editId = id;
        results.add(ReleaseStepResult(step: s, outcome: ReleaseStepOutcome.ok));
        continue;
      }
      final values = {kGoogleEditId: editId!};
      if (s.kind == ReleaseStepKind.googleUploadBundle) {
        final file = plan.draft.googleBundle!;
        if (upload == null) {
          throw StateError('No hay cómo subir el .aab.');
        }
        final code = await countedSend<GoogleBundleFile, String>(
            (f) => upload(editId!, f,
                onBytes: (sent, total) => meter.at(
                    store: Store.google,
                    target: '.aab ${total <= 0 ? 0 : sent * 100 ~/ total} %',
                    batch: meter.done + 1,
                    batches: meter.total)),
            meter,
            Store.google)(file);
        if (code != file.versionCode) {
          results.add(ReleaseStepResult(
              step: s,
              outcome: ReleaseStepOutcome.conflict,
              reason: 'bundleCodeChanged'));
          stopReason = 'bundleCodeChanged';
          continue;
        }
        results.add(ReleaseStepResult(step: s, outcome: ReleaseStepOutcome.ok));
        continue;
      }
      if (s.kind == ReleaseStepKind.googleUpdateTrack) {
        final fresh = await readTrack(editId, s.track ?? 'production');
        final now = [
          for (final r in fresh)
            if (r.status != 'draft') r.raw
        ];
        final then = [for (final r in plan.googleKept) r.raw];
        if (!_deepEq(now, then)) {
          results.add(ReleaseStepResult(
              step: s,
              outcome: ReleaseStepOutcome.conflict,
              reason: 'trackChanged'));
          stopReason = 'trackChanged';
          continue;
        }
      }
      await send(resolveListingPlaceholders(s.request, values));
      results.add(ReleaseStepResult(step: s, outcome: ReleaseStepOutcome.ok));
    } catch (e) {
      final err = _asApi(e);
      final commitUnknown = s.kind == ReleaseStepKind.googleCommit &&
          (err.status == 0 || err.status >= 500);
      unknown = unknown || commitUnknown;
      results.add(ReleaseStepResult(
          step: s,
          outcome: ReleaseStepOutcome.failed,
          error: err,
          reason: commitUnknown ? 'commitOutcomeUnknown' : null));
      stopReason = 'googleEditFailed';
    }
  }
  if (stopReason == null) return null;

  // Nada de Google queda aplicado: lo que salió bien se descarta con la
  // edición (salvo si no se sabe cómo acabó el commit).
  for (var i = start; i < results.length; i++) {
    if (results[i].outcome == ReleaseStepOutcome.ok) {
      results[i] = ReleaseStepResult(
          step: results[i].step,
          outcome: ReleaseStepOutcome.skipped,
          reason: unknown ? 'commitOutcomeUnknown' : 'editDiscarded');
    }
  }
  if (unknown || editId == null) return null;
  try {
    await deleteEdit(editId);
  } catch (e) {
    // Una edición sin confirmar caduca sola; el fallo no tapa el resultado.
    return _asApi(e);
  }
  return null;
}

/// El borrador de versión tras aplicar: lo que salió bien ya no hace falta
/// repetirlo. Null si no queda nada por preparar.
ReleaseDraft? releaseDraftAfterApply(ReleaseDraft d, ReleaseApplyResult r) {
  bool ok(ReleaseStepKind k) => r.perStep
      .any((s) => s.step.kind == k && s.outcome == ReleaseStepOutcome.ok);
  var next = d;
  if (ok(ReleaseStepKind.appleReleaseType)) {
    next = next.copyWith(
        appleReleaseType: () => null, appleEarliestReleaseDate: () => null);
  }
  if (ok(ReleaseStepKind.appleAttachBuild)) {
    next =
        next.copyWith(appleBuildId: () => null, appleBuildVersion: () => null);
  }
  if (ok(ReleaseStepKind.applePhasedOn) || ok(ReleaseStepKind.applePhasedOff)) {
    next = next.copyWith(applePhased: () => null);
  }
  final appleLeft = next.appleReleaseType != null ||
      next.appleBuildId != null ||
      next.applePhased != null ||
      r.listing.perStep.any((s) => s.outcome != ListingStepOutcome.ok);
  if (!appleLeft) next = next.copyWith(applePlatform: () => null);
  if (ok(ReleaseStepKind.googleCommit)) {
    next = next.copyWith(
        google: false,
        googleVersionCodes: const [],
        googleName: () => null,
        googleNotes: const {},
        googleTrack: 'production',
        googleBundle: () => null);
  }
  return next.apple || next.google ? next : null;
}

/// Guarda (o quita, con null) el borrador de versión de [appId].
LocalData withReleaseDraft(LocalData d, String appId, ReleaseDraft? draft) =>
    d.copyWith(
        releaseDrafts: draft == null
            ? (Map.of(d.releaseDrafts)..remove(appId))
            : {...d.releaseDrafts, appId: draft});

/// Una entrada de historial `versions` por tienda con pasos propios
/// enviados o fallidos (el alta y las novedades van al historial de textos).
/// Abrir la edición de Google no se cuenta: solo lo que cambia la tienda.
List<HistoryEntry> releaseHistoryEntries(
  LinkedApp app,
  ReleasePlan plan,
  ReleaseApplyResult r,
  DateTime now, {
  required String productName,
  required String Function(String reason) describe,
}) {
  final out = <HistoryEntry>[];
  for (final store in Store.values) {
    final details = <Map<String, dynamic>>[];
    for (final res in r.perStep) {
      final s = res.step;
      if (s.store != store || s.kind == ReleaseStepKind.googleInsertEdit) {
        continue;
      }
      if (res.outcome == ReleaseStepOutcome.skipped &&
          res.reason != 'editDiscarded' &&
          res.reason != 'commitOutcomeUnknown') {
        continue;
      }
      final unknown = res.reason == 'commitOutcomeUnknown';
      final ok = res.outcome == ReleaseStepOutcome.ok;
      details.add({
        'store': store.name,
        'step': s.kind.name,
        'version': plan.draft.versionString,
        'before': s.before ?? '',
        'after': s.after ?? '',
        if (s.track != null) 'track': s.track,
        'ok': unknown ? null : ok,
        if (unknown) 'outcome': 'unknown',
        'message': ok
            ? ''
            : res.error != null
                ? '${res.error}'
                : describe(res.reason ?? ''),
      });
    }
    if (details.isEmpty) continue;
    out.add(HistoryEntry(
      date: now,
      appId: app.id,
      productKey: 'versions',
      productName: productName,
      store: store,
      changed: details.where((d) => d['ok'] == true).length,
      failed: details.where((d) => d['ok'] == false).length,
      details: details,
      kind: 'versions',
    ));
  }
  return out;
}
