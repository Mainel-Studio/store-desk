import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:store_desk_core/store_desk_core.dart';

export 'package:store_desk_core/store_desk_core.dart'
    show AppLanguage, Appearance, LocalData;

class LocalStore {
  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/store_desk.json');
  }

  Future<LocalData> load() async {
    try {
      final f = await _file();
      return await CatalogReader(
        f,
        legacyFile: Platform.isMacOS
            ? File(
                '${f.parent.parent.path}/com.example.storeDesk/store_desk.json')
            : null,
      ).read();
    } catch (_) {
      return const LocalData();
    }
  }

  Future<void> save(LocalData data) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
        const JsonEncoder.withIndent(' ').convert(data.toJson()));
    await tmp.rename(f.path);
  }

  Future<String> exportJson(LocalData data) async =>
      const JsonEncoder.withIndent(' ').convert(data.toJson());
}
