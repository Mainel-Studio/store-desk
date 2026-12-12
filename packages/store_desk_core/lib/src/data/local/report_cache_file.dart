import 'dart:io';

import '../../domain/report_library.dart';
import 'mac_paths.dart';

/// One JSON file per report under `root/<space>/`. Writes go to a temporary
/// file and are renamed into place; an unreadable file counts as absent.
class FileReportCacheStore implements ReportCacheStore {
  FileReportCacheStore(this.root);
  final Directory root;

  File _file(String space, String key) =>
      File('${root.path}/${_safe(space)}/${_safe(key)}.json');

  static String _safe(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');

  @override
  Future<String?> read(String space, String key) async {
    try {
      return await _file(space, key).readAsString();
    } on PathNotFoundException {
      return null;
    } catch (e) {
      // Sin permiso de macOS no es «no hay copia»: la CLI y el MCP lo dicen
      // (FTD admob-historico-cli). Cualquier otro fallo cuenta como ausente.
      if (isMacAppDataDenied(e)) rethrow;
      return null;
    }
  }

  @override
  Future<void> write(String space, String key, String value) async {
    try {
      final f = _file(space, key);
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(value, flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      if (isMacAppDataDenied(e)) rethrow;
      // A copy that cannot be written is only a missed saving.
    }
  }

  @override
  Future<void> clear(String space) async {
    try {
      final dir = Directory('${root.path}/${_safe(space)}');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}
