import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Si macOS no deja a la CLI o al MCP leer los datos de la app (FTD
// admob-historico-cli), el error lo dice y explica qué hacer; no se disfraza
// de «catálogo dañado», de «AdMob sin enlazar» ni de un «ok» que no guardó.

const _denied = FileSystemException('Cannot open file', '/x/store_desk.json',
    OSError('Operation not permitted', 1));

const _local = LocalData(apps: [LinkedApp(id: 'L1', name: 'Uno')]);

/// Un fichero que macOS no deja tocar (como el contenedor de otra app).
class _DeniedFile extends Fake implements File {
  _DeniedFile(this.path);
  @override
  final String path;
  @override
  Directory get parent => Directory(path).parent;
  @override
  Future<String> readAsString({encoding = utf8}) async => throw _denied;
  @override
  Future<File> writeAsString(String contents,
          {FileMode mode = FileMode.write,
          encoding = utf8,
          bool flush = false}) async =>
      throw _denied;
}

/// El histórico de AdMob de verdad (fichero), con macOS negando el acceso.
LocalAdHistory _deniedHistory(Directory root) =>
    LocalAdHistory(FileReportCacheStore(root), () async => 'pub-1');

Future<T> _denying<T>(Future<T> Function() body) => IOOverrides.runZoned(body,
    createFile: (p) => _DeniedFile(p), createDirectory: (p) => _OkDir(p));

class _OkDir extends Fake implements Directory {
  _OkDir(this.path);
  @override
  final String path;
  @override
  Directory get parent => _OkDir(path.substring(0, path.lastIndexOf('/')));
  @override
  Future<Directory> create({bool recursive = false}) async => this;
}

class _NoNetwork extends Fake implements AdRevenueSource {}

void main() {
  test('catálogo sin permiso: mac_app_data_denied con la ayuda', () async {
    final q = DeskQueries(
        planners: kPricePlanners,
        listing: kListingRequests,
        () async => throw _denied,
        (_) => throw UnimplementedError());
    final r = await q.listApps();
    expect(r.status, 'error');
    expect(r.issues.single.code, 'mac_app_data_denied');
    expect(r.issues.single.message, contains('Acceso total al disco'));
  });

  test('otro fallo de lectura sigue siendo «catálogo ilegible»', () async {
    final q = DeskQueries(
        planners: kPricePlanners,
        listing: kListingRequests,
        () async =>
            throw const FileSystemException('x', '/x', OSError('No such', 2)),
        (_) => throw UnimplementedError());
    expect((await q.listApps()).issues.single.code, 'catalog_unreadable');
  });

  group('con el histórico de AdMob en fichero', () {
    DeskQueries queries() {
      final h = _deniedHistory(Directory('/denied'));
      return DeskQueries(
          planners: kPricePlanners,
          listing: kListingRequests,
          () async => _local,
          (_) => throw UnimplementedError(),
          readAds: h.read,
          writeAds: h.write,
          openAds: () async => (_NoNetwork() as AdRevenueSource, 'pub-1'));
    }

    test('ads sync sin permiso: error antes de llamar a AdMob', () async {
      final r = await _denying(() => queries().adSync());
      expect(r.issues.single.code, 'mac_app_data_denied');
    });

    test('ads revenue sin permiso: no dice «sin enlazar»', () async {
      final r = await _denying(() => queries().adRevenue(
          from: DateTime.utc(2026, 12, 1), through: DateTime.utc(2026, 12, 2)));
      expect(r.issues.single.code, 'mac_app_data_denied');
    });

    test('ads link sin permiso: error, no un «ok» que no guardó', () async {
      final r = await _denying(() => queries().linkAd('ad-1', 'L1'));
      expect(r.status, 'error');
      expect(r.issues.single.code, 'mac_app_data_denied');
    });

    test('la copia de informes: sin permiso lanza; sin fichero, null',
        () async {
      final store = FileReportCacheStore(Directory('/denied'));
      await _denying(() async {
        await expectLater(
            store.read('s', 'k'), throwsA(isA<FileSystemException>()));
        await expectLater(
            store.write('s', 'k', 'v'), throwsA(isA<FileSystemException>()));
      });
      final dir = await Directory.systemTemp.createTemp('cache');
      addTearDown(() => dir.delete(recursive: true));
      expect(await FileReportCacheStore(dir).read('s', 'k'), isNull);
    });
  });
}
