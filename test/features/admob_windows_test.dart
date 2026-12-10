import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk_core/store_desk_core.dart';

// AdMob en Windows (FTD admob-windows): enlaza como el Mac, abre el
// navegador del sistema y guarda el histórico en la carpeta de la app.

void main() {
  final url = Uri.parse('https://accounts.google.com/o/oauth2/v2/auth?a=1&b=2');

  test('macOS abre el navegador con open', () {
    final (exe, args) = browserCommand(url, windows: false);
    expect(exe, '/usr/bin/open');
    expect(args, [url.toString()]);
  });

  test('Windows abre el navegador con rundll32, sin shell, con la URL entera',
      () {
    final (exe, args) = browserCommand(url, windows: true);
    expect(exe, 'rundll32');
    expect(args, ['url.dll,FileProtocolHandler', url.toString()]);
  });

  test('pueden enlazar macOS y Windows; iOS no', () {
    expect(admobCanLink(macOS: true, windows: false), isTrue);
    expect(admobCanLink(macOS: false, windows: true), isTrue);
    expect(admobCanLink(macOS: false, windows: false), isFalse);
  });

  test('iOS no enlaza, pero sí trae el histórico con la credencial importada',
      () {
    expect(admobCanSync(linkable: false, ios: true), isTrue);
    expect(admobCanSync(linkable: true, ios: false), isTrue);
    expect(admobCanSync(linkable: false, ios: false), isFalse);
  });

  test('en iOS el histórico va a la carpeta de la app, no al llavero del Mac',
      () async {
    final store = MemoryReportCacheStore();
    final local = admobLocalHistoryFor(
        windows: false,
        ios: true,
        appStore: () => store,
        publisher: () async => 'pub-1');
    expect(identical(local.store, store), isTrue);
    await local.write(AdHistory(
        publisherId: 'pub-1',
        apps: const {},
        syncedAt: DateTime.utc(2026, 12, 1)));
    expect((await local.read())?.publisherId, 'pub-1');
  });

  test('en Windows el histórico va a la carpeta de la app', () async {
    final store = MemoryReportCacheStore();
    final local = admobLocalHistoryFor(
        windows: true, appStore: () => store, publisher: () async => 'pub-1');
    final h = AdHistory(
        publisherId: 'pub-1',
        apps: const {},
        syncedAt: DateTime.utc(2026, 12, 1));
    await local.write(h);
    expect((await local.read())?.publisherId, 'pub-1');
    expect(identical(local.store, store), isTrue);
  });
}
