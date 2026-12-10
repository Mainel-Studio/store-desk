import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Si macOS no deja a la CLI o al MCP leer los datos de la app (FTD
// admob-historico-cli), el error lo dice y explica qué hacer; no se disfraza
// de «catálogo dañado» ni de «AdMob sin enlazar».

const _denied = FileSystemException('Cannot open file', '/x/store_desk.json',
    OSError('Operation not permitted', 1));

const _local = LocalData(apps: [LinkedApp(id: 'L1', name: 'Uno')]);

void main() {
  test('catálogo sin permiso: mac_app_data_denied con la ayuda', () async {
    final q = DeskQueries(
        () async => throw _denied, (_) => throw UnimplementedError());
    final r = await q.listApps();
    expect(r.status, 'error');
    expect(r.issues.single.code, 'mac_app_data_denied');
    expect(r.issues.single.message, contains('Privacidad y seguridad'));
  });

  test('histórico de AdMob sin permiso: no dice «sin enlazar»', () async {
    final q = DeskQueries(() async => _local, (_) => throw UnimplementedError(),
        readAds: () async => throw _denied);
    final r = await q.adRevenue(
        from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 2));
    expect(r.issues.single.code, 'mac_app_data_denied');
  });

  test('otro fallo de lectura sigue siendo «catálogo ilegible»', () async {
    final q = DeskQueries(
        () async => throw const FileSystemException(
            'x', '/x', OSError('No such file', 2)),
        (_) => throw UnimplementedError());
    expect((await q.listApps()).issues.single.code, 'catalog_unreadable');
  });
}
