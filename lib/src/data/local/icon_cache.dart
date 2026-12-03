import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Copia local de los iconos de las tiendas, para verlos sin red.
/// Un fallo al leer o escribir se trata como "no hay copia": el icono es
/// decorativo y nunca debe romper una pantalla.
class IconCache {
  Future<File> _file(String appId, Store store) async {
    final base = await getApplicationSupportDirectory();
    final safeId = appId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File('${base.path}/icons/$safeId-${store.name}.img');
  }

  Future<Uint8List?> read(String appId, Store store) async {
    try {
      final f = await _file(appId, store);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String appId, Store store, Uint8List bytes) async {
    try {
      final f = await _file(appId, store);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  Future<void> clear(String appId) async {
    for (final store in Store.values) {
      try {
        final f = await _file(appId, store);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }
}

/// Descarga la imagen de un icono. Sin credenciales: las URL que dan las
/// tiendas son públicas y ningún token debe salir hacia esos servidores.
class IconDownloader {
  IconDownloader({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;
  static const maxBytes = 5 * 1024 * 1024;

  Future<Uint8List?> call(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    final r = await _http.get(uri);
    final type = r.headers['content-type'] ?? '';
    if (r.statusCode != 200 ||
        !type.startsWith('image/') ||
        r.bodyBytes.isEmpty ||
        r.bodyBytes.length > maxBytes) {
      return null;
    }
    return r.bodyBytes;
  }

  void close() => _http.close();
}
