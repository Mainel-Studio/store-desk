import '../core/api_exception.dart';
import '../core/listing_text.dart'
    show kMicrosoftManualPublish, kMicrosoftPendingCommit;
import '../core/zip_store.dart';
import '../ports/submission_writing.dart';

// Envíos de Microsoft Store desde Versiones: ver el envío en curso, subir
// un paquete MSIX y mandarlo a certificación. Store Desk no publica: el envío
// lleva siempre publicación manual (sale cuando Manel lo publique en Partner
// Center).
//
// Docs (verificadas el 2026-12-18):
// https://learn.microsoft.com/windows/uwp/monetize/manage-app-submissions

/// Un paquete del envío.
class MicrosoftPackage {
  const MicrosoftPackage({
    required this.fileName,
    this.fileStatus,
    this.version,
    this.architecture,
  });
  final String fileName;
  final String? fileStatus;
  final String? version;
  final String? architecture;

  factory MicrosoftPackage.fromJson(Map<String, dynamic> j) => MicrosoftPackage(
        fileName: '${j['fileName'] ?? ''}',
        fileStatus: j['fileStatus'] as String?,
        version: j['version'] as String?,
        architecture: j['architecture'] as String?,
      );
}

/// Un envío de Microsoft Store, lo que se enseña de él.
class MicrosoftSubmission {
  const MicrosoftSubmission({
    required this.id,
    required this.status,
    this.targetPublishMode,
    this.packages = const [],
    this.errors = const [],
    this.warnings = const [],
  });
  final String id;
  final String status;
  final String? targetPublishMode;
  final List<MicrosoftPackage> packages;

  /// `statusDetails.errors` y `.warnings`: «código: detalle».
  final List<String> errors;
  final List<String> warnings;

  bool get editable => status == kMicrosoftPendingCommit;

  factory MicrosoftSubmission.fromJson(Map<String, dynamic> j) {
    final details = (j['statusDetails'] as Map?) ?? const {};
    List<String> lines(Object? v) => [
          for (final e in (v as List?) ?? const [])
            if (e is Map) '${e['code'] ?? ''}: ${e['details'] ?? ''}'.trim()
        ];
    return MicrosoftSubmission(
      id: '${j['id'] ?? ''}',
      status: '${j['status'] ?? ''}',
      targetPublishMode: j['targetPublishMode'] as String?,
      packages: [
        for (final p in (j['applicationPackages'] as List?) ?? const [])
          if (p is Map) MicrosoftPackage.fromJson(p.cast<String, dynamic>())
      ],
      errors: lines(details['errors']),
      warnings: lines(details['warnings']),
    );
  }
}

/// El envío en curso y el último publicado de una app.
class MicrosoftSubmissionPair {
  const MicrosoftSubmissionPair({this.pending, this.published});
  final MicrosoftSubmission? pending;
  final MicrosoftSubmission? published;
}

String? _idOf(Object? ref) => ref is Map ? ref['id']?.toString() : null;

/// Lee el envío en curso (si lo hay) y el último publicado.
Future<MicrosoftSubmissionPair> readMicrosoftSubmissions(
    MicrosoftSubmissions ms, String storeId) async {
  final app = await ms.readApp(storeId);
  final pendingId = _idOf(app['pendingApplicationSubmission']);
  final publishedId = _idOf(app['lastPublishedApplicationSubmission']);
  final (pending, published) = await (
    pendingId == null
        ? Future<Map<String, dynamic>?>.value(null)
        : ms.readSubmission(storeId, pendingId),
    publishedId == null
        ? Future<Map<String, dynamic>?>.value(null)
        : ms.readSubmission(storeId, publishedId),
  ).wait;
  return MicrosoftSubmissionPair(
    pending: pending == null ? null : MicrosoftSubmission.fromJson(pending),
    published:
        published == null ? null : MicrosoftSubmission.fromJson(published),
  );
}

/// El envío en curso, si aún se puede cambiar, o uno nuevo. Con un envío ya
/// confirmado (en certificación, publicándose…) lanza [ApiException].
Future<Map<String, dynamic>> editableMicrosoftSubmission(
    MicrosoftSubmissions ms, String storeId) async {
  final app = await ms.readApp(storeId);
  final pendingId = _idOf(app['pendingApplicationSubmission']);
  if (pendingId == null) return ms.createSubmission(storeId);
  final sub = await ms.readSubmission(storeId, pendingId);
  if (sub['status'] != kMicrosoftPendingCommit) {
    throw ApiException(409,
        'Hay un envío de Microsoft Store en curso (${sub['status']}): no se puede cambiar hasta que acabe.');
  }
  return sub;
}

/// Pasos de una subida, para la barra de progreso.
enum MicrosoftUploadStep { submission, upload, update }

/// Añade [fileName] al envío editable (lo crea si hace falta), sube el ZIP
/// con el paquete y guarda el envío con publicación manual. No lo confirma.
/// Si el envío ya tenía un paquete con ese nombre, se sustituye.
Future<MicrosoftSubmission> uploadMicrosoftPackage(
  MicrosoftSubmissions ms, {
  required String storeId,
  required String fileName,
  required List<int> bytes,
  void Function(MicrosoftUploadStep step, double fraction)? onProgress,
}) async {
  if (!RegExp(r'\.(msix|msixbundle|appx|appxbundle|msixupload|appxupload)$',
          caseSensitive: false)
      .hasMatch(fileName)) {
    throw ArgumentError.value(fileName, 'fileName', 'no es un paquete MSIX');
  }
  onProgress?.call(MicrosoftUploadStep.submission, 0);
  final sub = await editableMicrosoftSubmission(ms, storeId);
  final id = '${sub['id'] ?? ''}';
  final url = sub['fileUploadUrl'];
  if (id.isEmpty || url is! String || url.isEmpty) {
    throw ApiException(0, 'Microsoft no devolvió el envío o su URL de subida.');
  }
  final packages = [
    for (final p in (sub['applicationPackages'] as List?) ?? const [])
      if (p is Map && p['fileName'] != fileName) p.cast<String, dynamic>()
  ];
  packages.add({
    'fileName': fileName,
    'fileStatus': 'PendingUpload',
    'minimumDirectXVersion': 'None',
    'minimumSystemRam': 'None',
  });
  onProgress?.call(MicrosoftUploadStep.upload, 0);
  await ms.uploadZip(url, storedZip({fileName: bytes}),
      onProgress: (sent, total) => onProgress?.call(
          MicrosoftUploadStep.upload, total == 0 ? 1 : sent / total));
  onProgress?.call(MicrosoftUploadStep.update, 0);
  final saved = await ms.updateSubmission(storeId, id, {
    ...sub,
    'applicationPackages': packages,
    'targetPublishMode': kMicrosoftManualPublish,
  });
  return MicrosoftSubmission.fromJson(saved.isEmpty ? sub : saved);
}

/// Manda a certificación el envío en curso, con publicación manual. Solo
/// vale un envío que aún no está confirmado.
Future<MicrosoftSubmission> commitMicrosoftSubmission(
    MicrosoftSubmissions ms, String storeId) async {
  final app = await ms.readApp(storeId);
  final pendingId = _idOf(app['pendingApplicationSubmission']);
  if (pendingId == null) {
    throw ApiException(
        404, 'No hay ningún envío de Microsoft Store pendiente de enviar.');
  }
  var sub = await ms.readSubmission(storeId, pendingId);
  if (sub['status'] != kMicrosoftPendingCommit) {
    throw ApiException(409,
        'El envío de Microsoft Store ya está en curso (${sub['status']}).');
  }
  if (sub['targetPublishMode'] != kMicrosoftManualPublish) {
    final saved = await ms.updateSubmission(storeId, pendingId,
        {...sub, 'targetPublishMode': kMicrosoftManualPublish});
    if (saved.isNotEmpty) sub = saved;
  }
  final r = await ms.commitSubmission(storeId, pendingId);
  return MicrosoftSubmission.fromJson({
    ...sub,
    if (r['status'] != null) 'status': r['status'],
  });
}
