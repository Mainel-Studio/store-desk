import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:store_desk_core/store_desk_core.dart';

export 'package:store_desk_core/store_desk_core.dart'
    show AppLanguage, Appearance, LocalData, LocalLoadIssue, LocalLoadProblem;

/// Los datos locales en `~/Library/Application Support/<app>/store_desk.json`.
/// Leer y guardar sin perder datos es cosa de [LocalDataFile].
class LocalStore {
  LocalDataFile? _store;

  Future<LocalDataFile> _file() async {
    if (_store != null) return _store!;
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    final f = File('${dir.path}/store_desk.json');
    return _store = LocalDataFile(
      f,
      legacyFile: Platform.isMacOS
          ? File(
              '${f.parent.parent.path}/com.example.storeDesk/store_desk.json')
          : null,
    );
  }

  /// Aviso de la última carga (archivo dañado o entradas saltadas).
  LocalLoadIssue? get loadIssue => _store?.issue;

  /// Lanza si el archivo existe pero no se puede leer ni copiar; en ese
  /// caso [save] tampoco escribe.
  Future<LocalData> load() async => (await _file()).load();

  Future<void> save(LocalData data) async => (await _file()).save(data);

  Future<String> exportJson(LocalData data) async =>
      const JsonEncoder.withIndent(' ').convert(data.toJson());
}
