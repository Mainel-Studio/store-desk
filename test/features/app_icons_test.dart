import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/apple/asc_client.dart';
import 'package:store_desk/src/data/google/play_client.dart';
import 'package:store_desk/src/data/local/icon_cache.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/domain/app_catalog.dart';
import 'package:store_desk/src/domain/models.dart';
import 'package:store_desk/src/features/apps/app_icon.dart';
import 'package:store_desk/src/providers.dart';

/// PNG de un solo color.
Future<Uint8List> _png(Color color, int size) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint()..color = color);
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

class _MemoryCache extends IconCache {
  final files = <String, Uint8List>{};
  @override
  Future<Uint8List?> read(String appId, Store store) async =>
      files['$appId-${store.name}'];
  @override
  Future<void> write(String appId, Store store, Uint8List bytes) async =>
      files['$appId-${store.name}'] = bytes;
  @override
  Future<void> clear(String appId) async =>
      files.removeWhere((k, _) => k.startsWith('$appId-'));
}

class _Asc extends AscClient {
  _Asc() : super(const AppleCredentials('i', 'k', 'pem'));
  int calls = 0;
  @override
  Future<String?> appIconUrl(String appId, {int size = 512}) async {
    calls++;
    return 'https://apple.test/$appId.png';
  }
}

class _Play extends PlayClient {
  _Play() : super(const GoogleCredentials('s', 'pem', 'https://o.test'));
  int calls = 0;
  @override
  Future<String?> appIconUrl(String pkg) async {
    calls++;
    return 'https://google.test/$pkg.png';
  }
}

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

const _both = LinkedApp(
    id: 'a',
    name: 'Demo App',
    appleAppId: '111',
    bundleId: 'com.example.demo',
    googlePackage: 'com.example.demo');

void main() {
  testWidgets('el mismo icono recomprimido se parece; otro color no',
      (tester) async {
    await tester.runAsync(() async {
      final red64 = await _png(const Color(0xffff3b30), 64);
      final red128 = await _png(const Color(0xffff3b30), 128);
      final blue = await _png(const Color(0xff0a84ff), 64);
      expect(await iconsLookAlike(red64, red128), isTrue);
      expect(await iconsLookAlike(red64, blue), isFalse);
      expect(
          await iconsLookAlike(red64, Uint8List.fromList([1, 2, 3])), isFalse);
    });
  });

  testWidgets(
      'los iconos se piden a cada tienda, se guardan y luego salen de la copia',
      (tester) async {
    await tester.runAsync(() async {
      final red = await _png(const Color(0xffff3b30), 64);
      final blue = await _png(const Color(0xff0a84ff), 64);
      final downloads = <Uri>[];
      final downloader = IconDownloader(httpClient: MockClient((r) async {
        downloads.add(r.url);
        expect(r.headers.containsKey('Authorization'), isFalse);
        return http.Response.bytes(r.url.host == 'apple.test' ? red : blue, 200,
            headers: {'content-type': 'image/png'});
      }));
      final cache = _MemoryCache();
      final asc = _Asc();
      final play = _Play();
      ProviderContainer container() => ProviderContainer(overrides: [
            localStoreProvider.overrideWithValue(
                _MemoryStore(const LocalData(apps: [_both]))),
            iconCacheProvider.overrideWithValue(cache),
            iconDownloaderProvider.overrideWithValue(downloader),
            ascClientProvider.overrideWithValue(asc),
            playClientProvider.overrideWithValue(play),
          ]);

      final first = container();
      await first.read(localDataProvider.future);
      final icons = await first.read(appIconsProvider('a').future);
      expect(icons.apple, red);
      expect(icons.google, blue);
      expect(icons.differ, isTrue);
      expect(icons.pick(null), red);
      expect(icons.pick(Store.google), blue);
      expect(downloads, hasLength(2));
      expect(cache.files.keys, containsAll(['a-apple', 'a-google']));
      first.dispose();

      // Otra sesión: sale de la copia local, sin red.
      final second = container();
      await second.read(localDataProvider.future);
      final again = await second.read(appIconsProvider('a').future);
      expect(again.apple, red);
      expect(asc.calls, 1);
      expect(play.calls, 1);
      expect(downloads, hasLength(2));
      second.dispose();
    });
  });

  testWidgets('una descarga que no es imagen deja el icono vacío',
      (tester) async {
    await tester.runAsync(() async {
      final downloader = IconDownloader(
          httpClient: MockClient((r) async => http.Response('<html>', 200,
              headers: {'content-type': 'text/html'})));
      expect(await downloader('https://apple.test/x.png'), isNull);
      expect(await downloader('http://apple.test/x.png'), isNull);
    });
  });

  test('la elección de icono se guarda y sobrevive a separar la app', () {
    final chosen = _both.copyWith(iconStore: Store.google);
    expect(LinkedApp.fromJson(chosen.toJson()).iconStore, Store.google);
    expect(LinkedApp.fromJson(_both.toJson()).iconStore, isNull);
    expect(_both.toJson().containsKey('iconStore'), isFalse);

    final (apple, google) = splitApp(chosen, 'b');
    expect(apple.iconStore, isNull);
    expect(google.iconStore, Store.google);
    final (apple2, google2) =
        splitApp(_both.copyWith(iconStore: Store.apple), 'b');
    expect(apple2.iconStore, Store.apple);
    expect(google2.iconStore, isNull);
  });

  testWidgets('con iconos distintos ofrece elegir y guarda la elección',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final red =
        (await tester.runAsync(() => _png(const Color(0xffff3b30), 64)))!;
    final blue =
        (await tester.runAsync(() => _png(const Color(0xff0a84ff), 64)))!;
    final store = _MemoryStore(const LocalData(apps: [_both], lastAppId: 'a'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
        productsProvider.overrideWith((ref) async => const ProductsResult([])),
        appIconsProvider.overrideWith((ref, id) async =>
            AppIcons(apple: red, google: blue, differ: true)),
      ],
      child: const StoreDeskApp(),
    ));
    await tester.pumpAndSettle();

    final hint = find.text('Cada tienda tiene un icono distinto · Elegir');
    expect(hint, findsOneWidget);
    expect(find.byType(AppIconView), findsWidgets);

    await tester.tap(hint);
    await tester.pumpAndSettle();
    expect(find.text('Icono de «Demo App»'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Google Play').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar este icono'));
    await tester.pumpAndSettle();

    expect(store.data.apps.single.iconStore, Store.google);
    expect(hint, findsNothing);

    // Sigue pudiendo cambiarse desde el menú de la app.
    await tester.tap(find.byTooltip('Acciones de la app'));
    await tester.pumpAndSettle();
    expect(find.text('Elegir icono…'), findsOneWidget);
    expect(find.text('Actualizar icono'), findsOneWidget);
  });
}
