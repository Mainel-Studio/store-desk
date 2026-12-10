import 'dart:convert';
import 'dart:io';

import '../../core/local_data.dart';
import 'mac_paths.dart';

class CatalogReader {
  final File file;
  final File? legacyFile;

  CatalogReader(this.file, {this.legacyFile});

  factory CatalogReader.macOS() {
    final home = Platform.environment['HOME'];
    if (!Platform.isMacOS || home == null || !home.startsWith('/')) {
      throw StateError('No se pudo localizar el catálogo de macOS.');
    }
    return CatalogReader(
      File('${storeDeskSupportDir(home)}/store_desk.json'),
      legacyFile: File(
          '$home/Library/Application Support/com.example.storeDesk/store_desk.json'),
    );
  }

  Future<LocalData> read() async {
    for (final candidate in [file, if (legacyFile != null) legacyFile!]) {
      final String source;
      try {
        source = await candidate.readAsString();
      } on PathNotFoundException {
        continue;
      }
      return parse(source);
    }
    return const LocalData();
  }

  /// Lee el texto de un catálogo. Lanza [FormatException] si no es JSON o no
  /// tiene la forma de un catálogo; una entrada suelta dañada se salta y se
  /// avisa por [onSkip] (ver [LocalData.fromJson]).
  static LocalData parse(String source, {void Function(String where)? onSkip}) {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic> ||
        json['apps'] is! List ||
        (json.containsKey('version') && json['version'] != 1)) {
      throw const FormatException('Formato de catálogo no reconocido.');
    }
    return LocalData.fromJson(json, onSkip: onSkip);
  }
}
