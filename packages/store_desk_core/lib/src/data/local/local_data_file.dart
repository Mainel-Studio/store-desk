import 'dart:convert';
import 'dart:io';

import '../../core/local_data.dart';
import 'catalog_reader.dart';

/// Qué pasó al leer el archivo de datos locales.
enum LocalLoadProblem {
  /// El archivo entero no se pudo leer: se empieza vacío.
  unreadable,

  /// Algunas entradas no se pudieron leer y se saltaron.
  skippedEntries,
}

/// Aviso de una lectura con problemas. El archivo tal como estaba queda en
/// [backupPath] antes de cualquier guardado.
class LocalLoadIssue {
  final LocalLoadProblem problem;
  final String backupPath;

  /// Ubicación de cada entrada saltada (p. ej. `listingDrafts.a2`).
  final List<String> skipped;

  /// Motivo cuando el archivo entero no se pudo leer.
  final String? detail;

  const LocalLoadIssue({
    required this.problem,
    required this.backupPath,
    this.skipped = const [],
    this.detail,
  });
}

/// El archivo de datos locales (`store_desk.json`): leerlo y guardarlo sin
/// perder lo que había.
///
/// Regla: un archivo dañado nunca se sustituye en silencio. Si no se puede
/// leer entero o se salta alguna entrada, antes de devolver los datos se
/// guarda una copia `store_desk.json.bak-<fecha>` junto a él y queda un
/// [issue] para mostrarlo. Si ni siquiera se puede leer o copiar, [load]
/// lanza y [save] se niega a escribir.
class LocalDataFile {
  final File file;
  final File? legacyFile;
  final DateTime Function() _now;

  LocalDataFile(this.file, {this.legacyFile, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  /// Aviso de la última lectura, o null si fue limpia.
  LocalLoadIssue? issue;

  bool _canSave = false;

  Future<LocalData> load() async {
    _canSave = false;
    issue = null;
    for (final candidate in [file, if (legacyFile != null) legacyFile!]) {
      final String source;
      try {
        source = await candidate.readAsString();
      } on PathNotFoundException {
        continue;
      }
      final skipped = <String>[];
      LocalData data;
      try {
        data = CatalogReader.parse(source, onSkip: skipped.add);
      } catch (e) {
        final backup = await _backup(candidate);
        issue = LocalLoadIssue(
          problem: LocalLoadProblem.unreadable,
          backupPath: backup.path,
          detail: e is FormatException ? e.message : '$e',
        );
        _canSave = true;
        return const LocalData();
      }
      if (skipped.isNotEmpty) {
        final backup = await _backup(candidate);
        issue = LocalLoadIssue(
          problem: LocalLoadProblem.skippedEntries,
          backupPath: backup.path,
          skipped: List.unmodifiable(skipped),
        );
      }
      _canSave = true;
      return data;
    }
    _canSave = true;
    return const LocalData();
  }

  Future<void> save(LocalData data) async {
    if (!_canSave) {
      throw StateError('No se guarda: los datos locales no se cargaron bien '
          'y el archivo podría perderse.');
    }
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
        const JsonEncoder.withIndent(' ').convert(data.toJson()));
    await tmp.rename(file.path);
  }

  /// Copia [source] junto a sí misma con la fecha en el nombre. Nunca pisa
  /// una copia anterior.
  Future<File> _backup(File source) async {
    final stamp = _now()
        .toIso8601String()
        .split('.')
        .first
        .replaceAll(':', '')
        .replaceAll('-', '');
    var target = File('${source.path}.bak-$stamp');
    for (var n = 2; await target.exists(); n++) {
      target = File('${source.path}.bak-$stamp-$n');
    }
    return source.copy(target.path);
  }
}
