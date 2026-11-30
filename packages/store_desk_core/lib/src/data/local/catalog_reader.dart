import 'dart:convert';
import 'dart:io';

import '../../core/local_data.dart';

class CatalogReader {
  final File file;
  final File? legacyFile;

  CatalogReader(this.file, {this.legacyFile});

  factory CatalogReader.macOS() {
    final home = Platform.environment['HOME'];
    if (!Platform.isMacOS || home == null || !home.startsWith('/')) {
      throw StateError('No se pudo localizar el catálogo de macOS.');
    }
    final support = '$home/Library/Application Support';
    return CatalogReader(
      File('$support/com.mainelstudio.store-desk/store_desk.json'),
      legacyFile: File('$support/com.example.storeDesk/store_desk.json'),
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
      final json = jsonDecode(source);
      if (json is! Map<String, dynamic> ||
          json['apps'] is! List ||
          (json.containsKey('version') && json['version'] != 1)) {
        throw const FormatException('Formato de catálogo no reconocido.');
      }
      return LocalData.fromJson(json);
    }
    return const LocalData();
  }
}
