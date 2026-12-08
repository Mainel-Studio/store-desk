import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// The local copy of store reports in `Application Support/report_cache`,
/// one folder per account. On iOS the folder is kept out of the iCloud
/// backup: it can be downloaded again. Any failure counts as "no copy".
class AppReportCacheStore implements ReportCacheStore {
  AppReportCacheStore({
    @visibleForTesting Future<Directory> Function()? base,
    @visibleForTesting bool? excludeFromBackup,
  })  : _base = base ?? getApplicationSupportDirectory,
        _exclude = excludeFromBackup ?? Platform.isIOS;

  /// Native side: `exclude` marks a folder as not backed up (iOS only).
  static const backupChannel = MethodChannel('store_desk/backup');

  final Future<Directory> Function() _base;
  final bool _exclude;
  Future<FileReportCacheStore>? _files;

  Future<FileReportCacheStore> _store() => _files ??= () async {
        final dir = Directory('${(await _base()).path}/report_cache');
        await dir.create(recursive: true);
        if (_exclude) {
          try {
            await backupChannel
                .invokeMethod<void>('exclude', {'path': dir.path});
          } catch (_) {
            // Not fatal: the copy still works, it may just be backed up.
          }
        }
        return FileReportCacheStore(dir);
      }();

  @override
  Future<String?> read(String space, String key) async {
    try {
      return await (await _store()).read(space, key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String space, String key, String value) async {
    try {
      await (await _store()).write(space, key, value);
    } catch (_) {}
  }

  @override
  Future<void> clear(String space) async {
    try {
      await (await _store()).clear(space);
    } catch (_) {}
  }
}
