import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/widget_bridge.dart';
import 'package:store_desk_core/store_desk_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final snapshot = WidgetSnapshot(
    generatedAt: DateTime.utc(2026, 12, 8),
    spans: [
      WidgetSpan(
          from: DateTime.utc(2026, 12, 7),
          through: DateTime.utc(2026, 12, 7),
          downloads: 3,
          revenue: 1.234),
    ],
  );

  tearDown(
      () => messenger.setMockMethodCallHandler(WidgetBridge.channel, null));

  test('envía el resumen en JSON al lado nativo', () async {
    MethodCall? sent;
    messenger.setMockMethodCallHandler(WidgetBridge.channel, (call) async {
      sent = call;
      return null;
    });
    await WidgetBridge.save(snapshot);
    expect(sent?.method, 'save');
    final json = jsonDecode((sent!.arguments as Map)['json'] as String);
    expect(json['v'], kWidgetSnapshotVersion);
    expect(json['spans'], [
      {
        'from': '2026-12-07',
        'through': '2026-12-07',
        'downloads': 3,
        'revenue': 1.23
      }
    ]);
  });

  test('un fallo nativo no llega al usuario', () async {
    messenger.setMockMethodCallHandler(WidgetBridge.channel,
        (call) async => throw PlatformException(code: 'no_group'));
    await WidgetBridge.save(snapshot);
  });

  test('con la app abierta, pide un refresco cada 3 horas', () {
    fakeAsync((async) {
      final fake = _CountingHistory();
      final container = ProviderContainer(
          overrides: [metricsHistoryProvider.overrideWith(() => fake)]);
      container.read(metricsAutoRefreshProvider);
      async.elapse(const Duration(hours: 2, minutes: 59));
      expect(fake.syncs, 0);
      async.elapse(const Duration(minutes: 1));
      expect(fake.syncs, 1);
      async.elapse(const Duration(hours: 6));
      expect(fake.syncs, 3);
      container.dispose();
      async.elapse(const Duration(hours: 6));
      expect(fake.syncs, 3);
    });
  });
}

class _CountingHistory extends MetricsHistoryNotifier {
  var syncs = 0;

  @override
  Future<MetricsHistories> build() async => const MetricsHistories();

  @override
  Future<void> sync({bool force = false}) async => syncs++;
}
