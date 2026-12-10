import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// La imagen no es PNG ni JPEG (o está dañada).
class NotAnImage implements Exception {
  const NotAnImage(this.fileName);
  final String fileName;
  @override
  String toString() => 'NotAnImage($fileName)';
}

/// Copia propia de las imágenes de capturas (gestion-de-versiones, fase 5).
/// Cada imagen se guarda una vez por app, con su sha256 como nombre: el
/// archivo original puede moverse o borrarse sin que el borrador se rompa.
class ShotLibrary {
  ShotLibrary({Future<Directory> Function()? baseDir})
      : _baseDir = baseDir ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDir;

  static String _safe(String appId) =>
      appId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  Future<File> file(String appId, LibraryImage img) async {
    final base = await _baseDir();
    return File('${base.path}/library/${_safe(appId)}/${img.id}.'
        '${img.extension}');
  }

  /// Describe [bytes] como imagen de la biblioteca. Lanza [NotAnImage] si
  /// no es PNG ni JPEG.
  static LibraryImage describe(String fileName, Uint8List bytes, DateTime now) {
    final h = readImageHeader(bytes);
    if (h == null) throw NotAnImage(fileName);
    return LibraryImage(
      id: sha256.convert(bytes).toString(),
      fileName: fileName,
      format: h.format,
      width: h.width,
      height: h.height,
      fileSize: bytes.length,
      hasAlpha: h.hasAlpha,
      addedAt: now,
    );
  }

  /// Comprueba que [bytes] es PNG o JPEG y lo copia a la biblioteca.
  Future<LibraryImage> add(
      String appId, String fileName, Uint8List bytes, DateTime now) async {
    final img = describe(fileName, bytes, now);
    final f = await file(appId, img);
    if (!await f.exists()) {
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
    }
    return img;
  }

  /// Los bytes de una imagen. Lanza si falta o no coincide su sha256.
  Future<Uint8List> bytes(String appId, LibraryImage img) async {
    final b = await (await file(appId, img)).readAsBytes();
    if (sha256.convert(b).toString() != img.id) {
      throw StateError('La copia de ${img.fileName} ha cambiado.');
    }
    return b;
  }

  /// Borra la copia; un fallo no importa (se queda un archivo suelto).
  Future<void> remove(String appId, LibraryImage img) async {
    try {
      final f = await file(appId, img);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
