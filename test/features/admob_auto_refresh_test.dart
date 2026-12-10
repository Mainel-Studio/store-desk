import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// AdMob se actualiza solo, como las tiendas (FTD admob-ignorar-apps): al
// abrir la app si lo guardado tiene más de una hora, y cada
// kMetricsAutoRefresh mientras sigue abierta.

const _creds = AdMobCredentials(
    clientId: 'c', clientSecret: 's', refreshToken: 'r', publisherId: 'pub-1');
final _now = DateTime.utc(2026, 12, 10, 12);

class _Linked extends CredentialsNotifier {
  _Linked(this.admob);
  final AdMobCredentials? admob;
  @override
  Future<Credentials> build() async => Credentials(admob: admob);
}

Future<(ProviderContainer, List<AdMobCredentials>)> _start(
    {AdMobCredentials? admob = _creds,
    AdHistory? saved,
    Object? error,
    bool onMac = true,
    bool? canSync}) async {
  final store = MemoryReportCacheStore();
  final local = LocalAdHistory(store, () async => 'pub-1');
  if (saved != null) await local.write(saved);
  final calls = <AdMobCredentials>[];
  final c = ProviderContainer(overrides: [
    credentialsProvider.overrideWith(() => _Linked(admob)),
    admobOnMacProvider.overrideWithValue(onMac),
    admobCanSyncProvider.overrideWithValue(canSync ?? onMac),
    admobLocalHistoryProvider.overrideWithValue(local),
    overviewClockProvider.overrideWithValue(() => _now),
    admobSyncProvider.overrideWithValue((cr) async {
      calls.add(cr);
      return error;
    }),
  ]);
  addTearDown(c.dispose);
  c.listen(admobAutoRefreshProvider, (_, __) {});
  await c.read(credentialsProvider.future);
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return (c, calls);
}

void main() {
  test('sin AdMob conectada no pide nada', () async {
    final (_, calls) = await _start(admob: null);
    expect(calls, isEmpty);
  });

  test('en iOS, con la credencial importada, se actualiza al abrir', () async {
    final (_, calls) = await _start(onMac: false, canSync: true);
    expect(calls, [_creds]);
  });

  test('en iOS sin credencial importada no pide nada', () async {
    final (_, calls) = await _start(admob: null, onMac: false, canSync: true);
    expect(calls, isEmpty);
  });

  test('sin histórico guardado, se actualiza al abrir', () async {
    final (_, calls) = await _start();
    expect(calls, [_creds]);
  });

  test('con lo guardado de hace más de una hora, se actualiza', () async {
    final (_, calls) = await _start(
        saved: AdHistory(
            publisherId: 'pub-1',
            syncedAt: _now.subtract(const Duration(hours: 2))));
    expect(calls, hasLength(1));
  });

  test('con lo guardado hace poco, no se pide nada', () async {
    final (_, calls) = await _start(
        saved: AdHistory(
            publisherId: 'pub-1',
            syncedAt: _now.subtract(const Duration(minutes: 10))));
    expect(calls, isEmpty);
  });

  test('un fallo deja AdMob en rojo en la barra lateral', () async {
    final (c, _) = await _start(error: Exception('red'));
    expect(c.read(admobSyncFailedProvider), isTrue);
  });

  test('en iOS no se pide nada: el histórico se trae desde el Mac', () async {
    final (_, calls) = await _start(onMac: false);
    expect(calls, isEmpty);
  });

  test('una actualización a mano mientras va la automática no pide dos veces',
      () async {
    var calls = 0;
    final done = Completer<Object?>();
    final c = ProviderContainer(overrides: [
      admobSyncProvider.overrideWithValue((cr) {
        calls++;
        return done.future;
      }),
    ]);
    addTearDown(c.dispose);
    final once = c.read(admobSyncOnceProvider);

    final a = once(_creds);
    final b = once(_creds);
    expect(calls, 1);
    done.complete(null);
    expect(await a, isNull);
    expect(await b, isNull);

    // Terminada la primera, la siguiente vuelve a pedir.
    await once(_creds);
    expect(calls, 2);
  });

  test('con otra cuenta no se aprovecha la petición en marcha: espera y pide',
      () async {
    final seen = <String>[];
    final first = Completer<Object?>();
    final c = ProviderContainer(overrides: [
      admobSyncProvider.overrideWithValue((cr) {
        seen.add(cr.publisherId);
        return seen.length == 1 ? first.future : Future.value(null);
      }),
    ]);
    addTearDown(c.dispose);
    final once = c.read(admobSyncOnceProvider);
    const other = AdMobCredentials(
        clientId: 'c',
        clientSecret: 's',
        refreshToken: 'r2',
        publisherId: 'pub-2');

    final a = once(_creds);
    final b = once(other);
    expect(seen, ['pub-1']);
    first.complete(null);
    await a;
    await b;
    expect(seen, ['pub-1', 'pub-2']);
  });
}
