import 'dart:typed_data';

import '../core/listing_text.dart';
import '../core/local_data.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import '../core/write_progress.dart';
import '../core/api_exception.dart';
import '../ports/screenshot_writing.dart';

// Capturas (spec gestion-de-versiones, fase 5). Nada de aquí envía a
// revisión ni publica: en App Store las capturas viajan con la versión; en
// Google salen cuando Google aprueba la edición.

// ----------------------------------------------------------- Comprobación

/// Máximo de capturas por tipo en Google Play y mínimo para teléfono.
const kGoogleMaxShots = 8;
const kGoogleMinPhoneShots = 2;
const kGoogleMaxFileSize = 15 * 1024 * 1024;
const kGoogleMinSide = 320;
const kGoogleMaxSide = 3840;

/// Problemas de una imagen en una ranura de App Store. Vacío si vale.
List<String> appleImageIssues(LibraryImage img, AppleShotGroup g) {
  final out = <String>[];
  if (img.format != 'png' && img.format != 'jpeg') out.add('format');
  final fitting = [
    for (final s in g.specs)
      if (s.fits(img.width, img.height)) s
  ];
  if (fitting.isEmpty) {
    out.add('appleSize: ${g.specs.map((s) => s.sizeLabel).join(', ')}');
  } else {
    if (img.hasAlpha && !fitting.any((s) => s.alphaAllowed)) out.add('alpha');
    final max = fitting.map((s) => s.maxFileSize).whereType<int>();
    if (max.isNotEmpty && img.fileSize > max.reduce((a, b) => a > b ? a : b)) {
      out.add('tooBig');
    }
  }
  return out;
}

/// Medidas exactas de las imágenes promocionales de Google Play.
/// https://support.google.com/googleplay/android-developer/answer/9866151
const kGooglePromoSizes = {
  'featureGraphic': (1024, 500),
  'icon': (512, 512),
  'tvBanner': (1280, 720),
};

/// El icono de Google: PNG de 32 bits (con alfa), hasta 1 MB.
const kGoogleIconMaxFileSize = 1024 * 1024;

/// Cuántas imágenes caben en un tipo de Google.
int googleMaxImages(String type) =>
    kGooglePromoTypes.contains(type) ? 1 : kGoogleMaxShots;

/// Problemas de una imagen en un tipo de Google Play. Vacío si vale.
List<String> googleImageIssues(LibraryImage img,
    [String type = 'phoneScreenshots']) {
  final out = <String>[];
  final promo = kGooglePromoSizes[type];
  if (promo != null) {
    final (w, h) = promo;
    if (type == 'icon') {
      if (img.format != 'png') out.add('pngOnly');
      if (img.fileSize > kGoogleIconMaxFileSize) out.add('tooBig');
    } else {
      if (img.format != 'png' && img.format != 'jpeg') out.add('format');
      if (img.fileSize > kGoogleMaxFileSize) out.add('tooBig');
      if (img.hasAlpha) out.add('alpha');
    }
    if (img.width != w || img.height != h) out.add('exactSize: $w×$h');
    return out;
  }
  if (img.format != 'png' && img.format != 'jpeg') out.add('format');
  if (img.fileSize > kGoogleMaxFileSize) out.add('tooBig');
  final short = img.width < img.height ? img.width : img.height;
  final long = img.width < img.height ? img.height : img.width;
  if (short < kGoogleMinSide || long > kGoogleMaxSide) {
    out.add('googleSize');
  } else if (long > 2 * short) {
    out.add('googleRatio');
  }
  if (img.hasAlpha) out.add('alpha');
  return out;
}

// ------------------------------------------------------------------- Plan

/// Lo que hay en App Store para la versión que se prepara.
class AppleShotsState {
  AppleShotsState({
    required this.versionId,
    required this.versionString,
    required this.platform,
    required this.editable,
    required Map<String, String> localeIds,
    required List<AppleShotGroup> groups,
    required Map<String, List<AppleShotPlacement>> placements,
  })  : localeIds = Map.unmodifiable(localeIds),
        groups = List.unmodifiable(groups),
        placements = Map.unmodifiable(placements);

  final String versionId;
  final String versionString;
  final String platform;
  final bool editable;

  /// idioma → id de `appStoreVersionLocalizations`.
  final Map<String, String> localeIds;
  final List<AppleShotGroup> groups;

  /// id de localización → capturas colocadas, en orden.
  final Map<String, List<AppleShotPlacement>> placements;

  /// Grupo de una ranura del borrador ([AppleShotGroup.slotId]).
  AppleShotGroup? group(String slotId) =>
      groups.where((g) => g.slotId == slotId).firstOrNull;

  List<AppleShotPlacement> inSlot(String locale, String group) => [
        for (final p in placements[localeIds[locale]] ?? const [])
          if (p.slotId == group) p
      ];
}

enum ShotSlotStatus { change, unchanged, blocked }

/// Una ranura del borrador frente a la tienda.
class ShotSlotPlan {
  ShotSlotPlan({
    required this.slot,
    required List<String> want,
    required List<String> current,
    required this.status,
    List<String> issues = const [],
    List<String> toUpload = const [],
  })  : want = List.unmodifiable(want),
        current = List.unmodifiable(current),
        issues = List.unmodifiable(issues),
        toUpload = List.unmodifiable(toUpload);

  final ShotSlot slot;

  /// Imágenes de la biblioteca local, en orden.
  final List<String> want;

  /// Lo que hay ahora: ids de colocación (Apple) o de imagen (Google).
  final List<String> current;
  final ShotSlotStatus status;

  /// Motivos del bloqueo (`id-de-imagen: motivo` o motivo de la ranura).
  final List<String> issues;

  /// Imágenes que aún no están en la biblioteca de App Store.
  final List<String> toUpload;

  String toText() => '${slot.toKeyString()} ${status.name} '
      'want=${want.join(',')} current=${current.join(',')} '
      'upload=${toUpload.join(',')} issues=${issues.join(';')}';
}

class ShotPlan {
  ShotPlan(List<ShotSlotPlan> slots) : slots = List.unmodifiable(slots);
  final List<ShotSlotPlan> slots;

  List<ShotSlotPlan> get changes => [
        for (final s in slots)
          if (s.status == ShotSlotStatus.change) s
      ];
  List<ShotSlotPlan> get blocked => [
        for (final s in slots)
          if (s.status == ShotSlotStatus.blocked) s
      ];

  bool get canApply => changes.isNotEmpty;

  String toText() => slots.map((s) => s.toText()).join('\n');

  @override
  bool operator ==(Object other) =>
      other is ShotPlan && other.toText() == toText();

  @override
  int get hashCode => toText().hashCode;
}

/// Compara el borrador con lo que hay en las tiendas. Solo calcula.
/// Las ranuras bloqueadas no impiden aplicar las demás.
ShotPlan planScreenshots(
  LinkedApp app,
  AppScreenshots shots, {
  AppleShotsState? apple,
  GoogleShotsSnapshot? google,
}) {
  final assetToLocal = {
    for (final e in shots.appleAssets.entries) e.value: e.key
  };
  final out = <ShotSlotPlan>[];
  final keys = shots.draft.keys.toList()
    ..sort((a, b) => a.toKeyString().compareTo(b.toKeyString()));
  for (final slot in keys) {
    final want = shots.draft[slot]!;
    final missing = [
      for (final id in want)
        if (shots.image(id) == null) '$id: notInLibrary'
    ];
    ShotSlotPlan blocked(List<String> issues,
            [List<String> current = const []]) =>
        ShotSlotPlan(
            slot: slot,
            want: want,
            current: current,
            status: ShotSlotStatus.blocked,
            issues: issues);

    if (slot.store == Store.apple) {
      if (app.appleAppId == null) {
        out.add(blocked(const ['noAppleApp']));
        continue;
      }
      if (apple == null) {
        out.add(blocked(const ['noAppleReading']));
        continue;
      }
      if (!apple.editable) {
        out.add(blocked(const ['noEditableVersion']));
        continue;
      }
      final group = apple.group(slot.slot);
      if (group == null) {
        out.add(blocked(const ['unknownGroup']));
        continue;
      }
      if (!apple.localeIds.containsKey(slot.locale)) {
        out.add(blocked(const ['noLocale']));
        continue;
      }
      final placed = apple.inSlot(slot.locale, slot.slot);
      final current = [for (final p in placed) p.id];
      final issues = [
        ...missing,
        if (want.length > group.maxCount) 'tooMany: ${group.maxCount}',
        for (final id in want)
          if (shots.image(id) != null)
            for (final i in appleImageIssues(shots.image(id)!, group))
              '$id: $i',
      ];
      if (issues.isNotEmpty) {
        out.add(blocked(issues, current));
        continue;
      }
      final nowLocal = [
        for (final p in placed)
          (assetToLocal[p.imageId] ?? '?${p.imageId}')
              .replaceFirst('creative:', '')
      ];
      if (_same(nowLocal, want)) {
        out.add(ShotSlotPlan(
            slot: slot,
            want: want,
            current: current,
            status: ShotSlotStatus.unchanged));
        continue;
      }
      out.add(ShotSlotPlan(
        slot: slot,
        want: want,
        current: current,
        status: ShotSlotStatus.change,
        toUpload: [
          for (final id in want.toSet())
            if (!shots.appleAssets
                .containsKey(appleAssetKey(id, creative: group.creative)))
              id
        ],
      ));
    } else {
      if (app.googlePackage?.isNotEmpty != true) {
        out.add(blocked(const ['noGoogleApp']));
        continue;
      }
      if (google == null ||
          !google.shots.containsKey((slot.locale, slot.slot))) {
        out.add(blocked(const ['noGoogleReading']));
        continue;
      }
      final now = google.of(slot.locale, slot.slot);
      final current = [for (final s in now) s.id];
      final issues = [
        ...missing,
        if (!kGoogleImageTypes.contains(slot.slot)) 'unknownGroup',
        if (want.length > googleMaxImages(slot.slot))
          'tooMany: ${googleMaxImages(slot.slot)}',
        if (slot.slot == 'phoneScreenshots' &&
            want.isNotEmpty &&
            want.length < kGoogleMinPhoneShots)
          'tooFew: $kGoogleMinPhoneShots',
        for (final id in want)
          if (shots.image(id) != null)
            for (final i in googleImageIssues(shots.image(id)!, slot.slot))
              '$id: $i',
      ];
      if (issues.isNotEmpty) {
        out.add(blocked(issues, current));
        continue;
      }
      final nowSha = [for (final s in now) s.sha256 ?? '?${s.id}'];
      out.add(ShotSlotPlan(
        slot: slot,
        want: want,
        current: current,
        status: _same(nowSha, want)
            ? ShotSlotStatus.unchanged
            : ShotSlotStatus.change,
      ));
    }
  }
  return ShotPlan(out);
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

// ---------------------------------------------------------------- Apply

enum ShotOutcome { ok, failed, conflict, skipped }

class ShotSlotResult {
  const ShotSlotResult({
    required this.plan,
    required this.outcome,
    this.reason,
    this.error,
  });
  final ShotSlotPlan plan;
  final ShotOutcome outcome;
  final String? reason;
  final ApiException? error;
}

class ShotApplyResult {
  ShotApplyResult({
    required List<ShotSlotResult> slots,
    Map<String, String> newAppleAssets = const {},
    this.googleCleanupError,
  })  : slots = List.unmodifiable(slots),
        newAppleAssets = Map.unmodifiable(newAppleAssets);
  final List<ShotSlotResult> slots;

  /// Imágenes subidas en este Aplicar: id local → asset de App Store.
  final Map<String, String> newAppleAssets;
  final ApiException? googleCleanupError;
}

/// Lo que hace falta para escribir en App Store. Los tests lo sustituyen.
class AppleShotOps {
  const AppleShotOps({
    required this.libraryId,
    required this.send,
    required this.upload,
    required this.readAsset,
    required this.readPlacements,
  });
  final Future<String> Function() libraryId;
  final Future<Map<String, dynamic>> Function(WriteRequest) send;
  final Future<void> Function(List<UploadOperation>, Uint8List) upload;
  final Future<AppleLibraryAsset> Function(String assetId) readAsset;
  final Future<List<AppleShotPlacement>> Function(String versionLocId)
      readPlacements;
}

/// Lo que hace falta para escribir en Google Play. Los tests lo sustituyen.
class GoogleShotOps {
  const GoogleShotOps({
    required this.send,
    required this.list,
    required this.upload,
    required this.deleteEdit,
  });
  final Future<Map<String, dynamic>> Function(WriteRequest) send;
  final Future<List<GoogleShot>> Function(
      String editId, String locale, String type) list;
  final Future<GoogleShot> Function(String editId, String locale, String type,
      Uint8List bytes, String mimeType) upload;
  final Future<void> Function(String editId) deleteEdit;
}

ApiException _api(Object e) => e is ApiException ? e : ApiException(0, '$e');

/// Esperas entre lecturas del estado de un asset: 2, 4, 8, 16, 30, 30, 30 s
/// (unos 2 min en total). Si no termina, la ranura no se toca.
const kAssetPollDelays = [2, 4, 8, 16, 30, 30, 30];

/// Unidades de avance de una ranura. App Store: una por imagen subida (o
/// reutilizada) y otra por imagen colocada. Google: una por imagen subida y
/// una por comprobar la ranura. Una ranura que solo borra cuenta 1.
int shotSlotUnits(ShotSlotPlan s) => s.slot.store == Store.apple
    ? (s.want.isEmpty ? 1 : 2 * s.want.length)
    : s.want.length + 1;

/// App Store conserva lotes independientes. En Google, todos los lotes
/// seleccionados se preparan en una sola edición y requieren una confirmación
/// posterior a la validación. Sin confirmación no se abre una edición Play.
Future<ShotApplyResult> applyScreenshots(
  LinkedApp app,
  AppScreenshots shots,
  ShotPlan plan, {
  required AppleShotsState? apple,
  required ShotRequests requests,
  required Future<Uint8List> Function(LibraryImage) bytesOf,
  AppleShotOps? appleOps,
  GoogleShotOps? googleOps,
  Future<bool> Function(DateTime expiresAt)? confirmGoogle,
  Future<void> Function(Duration) wait = Future.delayed,
  WriteProgressFn? onProgress,
}) async {
  final results = <ShotSlotPlan, ShotSlotResult>{};
  final newAssets = <String, String>{};
  final batches = plan.changes;
  final appleBatches = batches.where((s) => s.slot.store == Store.apple);
  final googleBatches =
      batches.where((s) => s.slot.store == Store.google).toList();
  final meter = WriteProgressMeter(
      batches.fold(0, (n, s) => n + shotSlotUnits(s)), onProgress);
  final appleRun = _AppleRun(shots, newAssets, requests.apple);
  var end = 0;
  var batch = 0;

  int startSlot(ShotSlotPlan s) {
    final start = end;
    end += shotSlotUnits(s);
    meter.at(
        store: s.slot.store,
        locale: s.slot.locale,
        target: s.slot.slot,
        batch: ++batch,
        batches: batches.length);
    return start;
  }

  for (final s in appleBatches) {
    final start = startSlot(s);
    results[s] = appleOps == null || apple == null
        ? ShotSlotResult(
            plan: s, outcome: ShotOutcome.skipped, reason: 'noAppleReading')
        : await appleRun.slot(s, apple, appleOps, bytesOf, wait,
            (n) => meter.advanceTo(start + n));
    meter.advanceTo(end);
  }

  ApiException? cleanup;
  if (googleBatches.isNotEmpty) {
    final pkg = app.googlePackage;
    if (googleOps == null || pkg == null || confirmGoogle == null) {
      for (final s in googleBatches) {
        results[s] = ShotSlotResult(
            plan: s, outcome: ShotOutcome.skipped, reason: 'noGoogleReading');
      }
    } else {
      final (google, error) = await _applyGoogleBatch(pkg, shots, googleBatches,
          googleOps, requests.google, bytesOf, confirmGoogle, (s) {
        final start = startSlot(s);
        return (n) => meter.advanceTo(start + n);
      });
      for (final r in google) {
        results[r.plan] = r;
      }
      cleanup = error;
    }
  }
  meter.finish();

  return ShotApplyResult(
    slots: [for (final s in batches) results[s]!],
    newAppleAssets: newAssets,
    googleCleanupError: cleanup,
  );
}

/// Lo que comparten los lotes de App Store de un mismo Aplicar: los assets
/// subidos (una imagen se sube una vez) y los fallos de subida.
class _AppleRun {
  _AppleRun(this.shots, this.newAssets, this.requests)
      : assets = {...shots.appleAssets};

  final AppScreenshots shots;
  final AppleShotRequests requests;
  final Map<String, String> newAssets;

  /// Claves de `appleAssets`: una imagen puede tener un asset de capturas y
  /// otro creativo (cabecera y búsqueda).
  final Map<String, String> assets;
  final Map<String, Object> failedUpload = {};
  final Map<String, String> failedAsset = {};

  /// Assets subidos que App Store aún no ha terminado de procesar.
  final Set<String> processing = {};
  String? libraryId;

  ShotSlotResult _res(ShotSlotPlan s, ShotOutcome o,
          {String? reason, Object? error}) =>
      ShotSlotResult(
          plan: s,
          outcome: o,
          reason: reason,
          error: error == null ? null : _api(error));

  /// Un lote (idioma + dispositivo). [step] recibe las unidades hechas del
  /// lote (de 0 a [shotSlotUnits]).
  Future<ShotSlotResult> slot(
    ShotSlotPlan s,
    AppleShotsState apple,
    AppleShotOps ops,
    Future<Uint8List> Function(LibraryImage) bytesOf,
    Future<void> Function(Duration) wait,
    void Function(int) step,
  ) async {
    final group = apple.group(s.slot.slot)!;
    final locId = apple.localeIds[s.slot.locale]!;

    // 1. Lo que hay ahora tiene que ser lo simulado.
    try {
      final now = [
        for (final p in await ops.readPlacements(locId))
          if (p.slotId == s.slot.slot) p.id
      ];
      if (!_same(now, s.current)) {
        return _res(s, ShotOutcome.conflict, reason: 'storeChanged');
      }
    } catch (e) {
      return _res(s, ShotOutcome.failed, error: e);
    }

    // 2. Subir lo que falte de este lote.
    final keys = [
      for (final id in s.want) appleAssetKey(id, creative: group.creative)
    ];
    var done = 0;
    for (var i = 0; i < s.want.length; i++) {
      final key = keys[i];
      if (failedUpload.containsKey(key)) {
        return _res(s, ShotOutcome.failed,
            reason: 'uploadFailed', error: failedUpload[key]);
      }
      if (!assets.containsKey(key)) {
        final img = shots.image(s.want[i])!;
        try {
          libraryId ??= await ops.libraryId();
          final resp = await ops.send(requests.reserveImage(
              libraryId!, img.fileName, img.fileSize,
              category: group.category));
          final assetId = (resp['data'] as Map?)?['id'];
          if (assetId is! String || assetId.isEmpty) {
            throw ApiException(0, 'App Store no devolvió el id de la imagen.');
          }
          final bytes = await bytesOf(img);
          if (bytes.length != img.fileSize) {
            throw ApiException(0, 'El fichero de ${img.fileName} ha cambiado.');
          }
          await ops.upload(requests.uploadOperationsOf(resp), bytes);
          await ops.send(requests.commitImage(assetId));
          assets[key] = assetId;
          newAssets[key] = assetId;
          processing.add(assetId);
        } catch (e) {
          failedUpload[key] = e;
          return _res(s, ShotOutcome.failed, reason: 'uploadFailed', error: e);
        }
      }
      step(++done);
    }
    final ids = [for (final k in keys) assets[k]!];

    // 3. Esperar a que App Store procese las de este lote (también las que
    // subió otro lote y aún no estaban listas).
    final pending = {...ids.where(processing.contains)};
    for (final delay in [0, ...kAssetPollDelays]) {
      if (pending.isEmpty) break;
      if (delay > 0) await wait(Duration(seconds: delay));
      for (final a in [...pending]) {
        try {
          final st = await ops.readAsset(a);
          if (st.state == 'FAILED') {
            pending.remove(a);
            processing.remove(a);
            failedAsset[a] = st.stateDetail ?? 'FAILED';
          } else if (st.ready) {
            pending.remove(a);
            processing.remove(a);
          }
        } catch (_) {
          // Se vuelve a mirar en la siguiente espera.
        }
      }
    }
    final bad = ids.where(failedAsset.containsKey).firstOrNull;
    if (bad != null) {
      return _res(s, ShotOutcome.failed,
          reason: 'assetFailed: ${failedAsset[bad]}');
    }
    if (ids.any(pending.contains)) {
      return _res(s, ShotOutcome.skipped, reason: 'assetProcessing');
    }

    // 4. Quitar las viejas, colocar las nuevas, ordenar.
    var touched = false;
    try {
      for (final p in s.current) {
        await ops.send(requests.deletePlacement(p));
        touched = true;
      }
      final created = <String>[];
      for (final a in ids) {
        final resp = await ops.send(requests.createPlacement(locId, group.id, a,
            placementType: group.placementType));
        touched = true;
        final pid = (resp['data'] as Map?)?['id'];
        if (pid is! String || pid.isEmpty) {
          throw ApiException(0, 'App Store no devolvió el id de la captura.');
        }
        created.add(pid);
        step(++done);
      }
      if (created.length > 1) {
        await ops.send(requests.orderPlacements(locId, group.id, created));
      }
      return _res(s, ShotOutcome.ok);
    } catch (e) {
      return _res(s, ShotOutcome.failed,
          reason: touched ? 'partial' : null, error: e);
    }
  }
}

/// Prepara todos los lotes, valida y pide confirmación antes del único commit.
Future<(List<ShotSlotResult>, ApiException?)> _applyGoogleBatch(
  String pkg,
  AppScreenshots shots,
  List<ShotSlotPlan> slots,
  GoogleShotOps ops,
  GoogleShotRequests requests,
  Future<Uint8List> Function(LibraryImage) bytesOf,
  Future<bool> Function(DateTime) confirm,
  void Function(int) Function(ShotSlotPlan) startSlot,
) async {
  String? editId;
  var committed = false;
  var unknownCommit = false;
  var outcome = ShotOutcome.failed;
  String? reason;
  ApiException? error;
  ApiException? cleanup;
  try {
    final resp = await ops.send(requests.insertEdit(pkg));
    final id = resp['id'];
    if (id is! String || id.isEmpty) {
      throw ApiException(0, 'Google no devolvió el id de la edición.');
    }
    editId = id;
    final seconds = int.tryParse('${resp['expiryTimeSeconds']}');
    if (seconds == null || seconds < 0 || seconds > 8640000000000) {
      throw ApiException(0, 'Google no devolvió una caducidad válida.');
    }
    final expiresAt =
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

    if (!DateTime.now().isBefore(expiresAt)) {
      throw ApiException(0, 'La edición temporal de Google Play ha caducado.');
    }

    // Releer todos antes de tocar ninguna ranura de la edición.
    for (final s in slots) {
      final now = await ops.list(id, s.slot.locale, s.slot.slot);
      if (!_same([for (final x in now) x.id], s.current)) {
        outcome = ShotOutcome.conflict;
        reason = 'storeChanged';
        break;
      }
    }
    if (outcome != ShotOutcome.conflict) {
      for (final s in slots) {
        final step = startSlot(s);
        await ops
            .send(requests.deleteAllShots(pkg, id, s.slot.locale, s.slot.slot));
        final uploaded = <String>[];
        for (final imageId in s.want) {
          final img = shots.image(imageId)!;
          final shot = await ops.upload(
              id, s.slot.locale, s.slot.slot, await bytesOf(img), img.mimeType);
          uploaded.add(shot.id);
          step(uploaded.length);
        }
        final after = await ops.list(id, s.slot.locale, s.slot.slot);
        if (!_same([for (final x in after) x.id], uploaded)) {
          throw ApiException(
              0, 'Google no devolvió todas las imágenes en el orden esperado.');
        }
        step(uploaded.length + 1);
      }
      await ops.send(requests.validate(pkg, id));
      if (!DateTime.now().isBefore(expiresAt)) {
        throw ApiException(
            0, 'La edición temporal de Google Play ha caducado.');
      }
      if (!await confirm(expiresAt)) {
        outcome = ShotOutcome.skipped;
        reason = 'googleReviewNotConfirmed';
      } else {
        if (!DateTime.now().isBefore(expiresAt)) {
          throw ApiException(
              0, 'La edición temporal de Google Play ha caducado.');
        }
        try {
          await ops.send(requests.commit(pkg, id));
          committed = true;
          outcome = ShotOutcome.ok;
        } catch (e) {
          final err = _api(e);
          unknownCommit = err.status == 0 || err.status >= 500;
          if (unknownCommit) reason = 'commitOutcomeUnknown';
          rethrow;
        }
      }
    }
  } catch (e) {
    error = _api(e);
  } finally {
    if (editId != null && !committed && !unknownCommit) {
      try {
        await ops.deleteEdit(editId);
      } catch (e) {
        cleanup = _api(e);
      }
    }
  }

  return (
    [
      for (final s in slots)
        ShotSlotResult(plan: s, outcome: outcome, reason: reason, error: error),
    ],
    cleanup
  );
}

/// El borrador tras aplicar: fuera las ranuras aplicadas y las que ya
/// coincidían; dentro los assets subidos (aunque su ranura fallara, así no
/// se vuelven a subir).
AppScreenshots screenshotsAfterApply(
    AppScreenshots s, ShotPlan plan, ShotApplyResult r) {
  final done = <ShotSlot>{
    for (final x in r.slots)
      if (x.outcome == ShotOutcome.ok) x.plan.slot,
    for (final x in plan.slots)
      if (x.status == ShotSlotStatus.unchanged) x.slot,
  };
  return s.copyWith(
    draft: {
      for (final e in s.draft.entries)
        if (!done.contains(e.key) ||
            !plan.slots.any((p) => p.slot == e.key && _same(p.want, e.value)))
          e.key: e.value
    },
    appleAssets: {...s.appleAssets, ...r.newAppleAssets},
  );
}

/// Guarda (o quita, si queda vacío) lo de capturas de [appId].
LocalData withScreenshots(LocalData d, String appId, AppScreenshots? s) =>
    d.copyWith(
        screenshots: s == null || s.isEmpty
            ? (Map.of(d.screenshots)..remove(appId))
            : {...d.screenshots, appId: s});

/// Una entrada de historial `screenshots` por tienda con ranuras enviadas.
List<HistoryEntry> screenshotHistoryEntries(
  LinkedApp app,
  ShotApplyResult r,
  DateTime now, {
  required String productName,
  required String Function(String reason) describe,
}) {
  final out = <HistoryEntry>[];
  for (final store in Store.values) {
    final details = <Map<String, dynamic>>[
      for (final x in r.slots)
        if (x.plan.slot.store == store &&
            (x.outcome == ShotOutcome.ok || x.outcome == ShotOutcome.failed))
          {
            'store': store.name,
            'locale': x.plan.slot.locale,
            'slot': x.plan.slot.slot,
            'before': x.plan.current.length,
            'after': x.plan.want.length,
            'ok': x.reason == 'commitOutcomeUnknown'
                ? null
                : x.outcome == ShotOutcome.ok,
            if (x.reason == 'commitOutcomeUnknown') 'outcome': 'unknown',
            'message': x.outcome == ShotOutcome.ok
                ? ''
                : [
                    if (x.reason != null) describe(x.reason!),
                    if (x.error != null) '${x.error}',
                  ].join(' · '),
          },
    ];
    if (details.isEmpty) continue;
    out.add(HistoryEntry(
      date: now,
      appId: app.id,
      productKey: 'screenshots',
      productName: productName,
      store: store,
      changed: details.where((d) => d['ok'] == true).length,
      failed: details.where((d) => d['ok'] == false).length,
      details: details,
      kind: 'screenshots',
    ));
  }
  return out;
}

/// Ids de idioma de la versión de App Store, de la lectura de «Textos».
Map<String, String> appleVersionLocaleIds(AppleListingSnapshot s) => {
      for (final e in s.locales.entries)
        if (e.value.versionLocId != null) e.key: e.value.versionLocId!,
    };

/// Lee lo que hay en App Store para las capturas: la versión editable (o, si
/// no hay, la publicada, solo para verla), sus idiomas, los grupos de
/// capturas de su plataforma y lo colocado en cada idioma.
Future<AppleShotsState?> loadAppleShotsState({
  required Future<AppleListingSnapshot> Function() listing,
  required Future<List<AppleShotGroup>> Function() groups,
  required Future<List<AppleShotPlacement>> Function(String versionLocId)
      placements,
}) async {
  final l = await listing();
  final v = l.editableVersion ?? l.liveVersion;
  if (v == null) return null;
  final platform = l.platform ?? v.platform;
  final all = await groups();
  final localeIds = appleVersionLocaleIds(l);
  final placed = <String, List<AppleShotPlacement>>{};
  for (final id in localeIds.values) {
    placed[id] = await placements(id);
  }
  return AppleShotsState(
    versionId: v.id,
    versionString: v.versionString,
    platform: platform,
    editable: l.versionEditable,
    localeIds: localeIds,
    groups: appleShotGroupsFor(all, platform),
    placements: placed,
  );
}

/// Lee las capturas de Google Play de la ficha gastando pocas consultas
/// (cada ranura idioma + tipo es una consulta, y la cuota es diaria):
///
/// - el idioma por defecto ([defaultLanguage]), todos los tipos;
/// - los demás idiomas, solo los tipos que tienen imágenes en el idioma por
///   defecto (los demás suelen estar vacíos en toda la ficha) y los que
///   tienen borrador en ese idioma.
///
/// Las ranuras que no se leen quedan «sin leer» en el resultado, no vacías.
/// Sin idioma por defecto conocido, se leen todos los tipos de todos.
/// [read] lee unas ranuras en una sola edición (ver
/// `readShotSlots` del cliente de Google).
Future<GoogleShotsSnapshot> readGoogleListingShots({
  required Future<GoogleShotsSnapshot> Function(List<(String, String)> slots)
      read,
  required List<String> languages,
  String? defaultLanguage,
  Iterable<ShotSlot> draft = const [],
}) async {
  if (defaultLanguage == null || !languages.contains(defaultLanguage)) {
    final all = await read([
      for (final lang in languages)
        for (final type in kGoogleImageTypes) (lang, type)
    ]);
    return GoogleShotsSnapshot(all.shots, locales: languages.toSet());
  }
  final first = await read(
      [for (final type in kGoogleImageTypes) (defaultLanguage, type)]);
  final used = {
    for (final type in kGoogleImageTypes)
      if (first.of(defaultLanguage, type).isNotEmpty) type
  };
  final drafted = <(String, String)>{
    for (final s in draft)
      if (s.store == Store.google && kGoogleImageTypes.contains(s.slot))
        (s.locale, s.slot)
  };
  final rest = <(String, String)>[
    for (final lang in languages)
      if (lang != defaultLanguage)
        for (final type in kGoogleImageTypes)
          if (used.contains(type) || drafted.contains((lang, type)))
            (lang, type)
  ];
  final second = await read(rest);
  return GoogleShotsSnapshot({...first.shots, ...second.shots},
      locales: languages.toSet());
}

/// Las ranuras de Google con borrador en [languages] (las de otros idiomas
/// no se pueden leer: la ficha no tiene ese idioma).
List<(String, String)> googleDraftSlots(
        AppScreenshots shots, List<String> languages) =>
    [
      for (final s in shots.draft.keys)
        if (s.store == Store.google &&
            kGoogleImageTypes.contains(s.slot) &&
            languages.contains(s.locale))
          (s.locale, s.slot)
    ];
