import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Histórico de ingresos por anuncios (spec ingresos-admob): guardar,
// combinar refrescos y marcar días estimados. Lógica pura, sin red.

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

Span<Map<String, double>> _day(int m, int d, double v) =>
    Span(_d(m, d), _d(m, d), {'EUR': v});

AdApp _app(List<Span<Map<String, double>>> spans,
        {String? storeId = 'com.x',
        AdPlatform platform = AdPlatform.android}) =>
    AdApp(
        name: 'X',
        platform: platform,
        storeId: storeId,
        earnings: MetricSeries(spans: spans));

void main() {
  test('JSON ida y vuelta conserva apps, enlaces y fecha', () {
    final h = AdHistory(
      publisherId: 'pub-1',
      apps: {
        'ca-app-pub-1~1': _app([_day(12, 1, 1.5), _day(12, 2, 0.25)]),
        'ca-app-pub-1~2': _app([], storeId: null, platform: AdPlatform.ios),
      },
      links: {'ca-app-pub-1~2': 'app-9'},
      syncedAt: DateTime.utc(2026, 12, 9, 10),
    );
    final back = AdHistory.fromJson(h.toJson());
    expect(back.publisherId, 'pub-1');
    expect(back.syncedAt, DateTime.utc(2026, 12, 9, 10));
    expect(back.links, {'ca-app-pub-1~2': 'app-9'});
    final a = back.apps['ca-app-pub-1~1']!;
    expect(a.storeId, 'com.x');
    expect(a.platform, AdPlatform.android);
    expect(a.earnings.spans.map((s) => s.value['EUR']), [1.5, 0.25]);
    expect(back.apps['ca-app-pub-1~2']!.storeId, isNull);
    expect(back.apps['ca-app-pub-1~2']!.platform, AdPlatform.ios);
  });

  test('otra versión se rechaza', () {
    expect(() => AdHistory.fromJson({'v': 999}), throwsFormatException);
  });

  test('merge: lo nuevo sustituye los días que cubre y conserva enlaces', () {
    final saved = AdHistory(
      publisherId: 'p',
      apps: {
        'a': _app([_day(12, 1, 1), _day(12, 2, 2)])
      },
      links: {'a': 'app-1'},
    );
    final fresh = AdHistory(
      publisherId: 'p',
      apps: {
        'a': _app([_day(12, 2, 5), _day(12, 3, 3)]),
        'b': _app([_day(12, 3, 1)]),
      },
      syncedAt: _d(12, 9),
    );
    final m = saved.merge(fresh);
    expect(m.apps['a']!.earnings.spans.map((s) => s.value['EUR']), [1, 5, 3]);
    expect(m.apps.keys, containsAll(['a', 'b']));
    expect(m.links, {'a': 'app-1'});
    expect(m.syncedAt, _d(12, 9));
  });

  test('días estimados: los últimos kAdMobEstimatedDays respecto al refresco',
      () {
    final h =
        AdHistory(publisherId: 'p', syncedAt: DateTime.utc(2026, 12, 9, 15));
    expect(h.estimatedFrom, _d(12, 6));
    expect(h.isEstimated((from: _d(12, 1), through: _d(12, 5))), isFalse);
    expect(h.isEstimated((from: _d(12, 1), through: _d(12, 6))), isTrue);
    expect(const AdHistory(publisherId: 'p').estimatedFrom, isNull);
  });

  test('ignorar: se recuerda en JSON, sobrevive al refresco y se deshace', () {
    final h = AdHistory(publisherId: 'p', apps: {
      'a': const AdApp(name: 'A'),
    }).withLink('a', 'L1').withIgnored('a', true);
    expect(h.ignored, {'a'});
    expect(h.links, isEmpty, reason: 'ignorar quita la asociación a mano');
    final back = AdHistory.fromJson(h.toJson());
    expect(back.ignored, {'a'});
    expect(back.merge(AdHistory(publisherId: 'p')).ignored, {'a'});
    expect(back.withLink('a', 'L2').ignored, isEmpty,
        reason: 'asociar deja de ignorar');
    expect(back.withIgnored('a', false).ignored, isEmpty);
  });

  test('un histórico sin «ignored» se lee igual', () {
    final json = AdHistory(publisherId: 'p').toJson();
    expect(json.containsKey('ignored'), isFalse);
    expect(AdHistory.fromJson(json).ignored, isEmpty);
  });

  test('withLink asocia y desasocia a mano', () {
    const h = AdHistory(publisherId: 'p');
    final linked = h.withLink('a', 'app-1');
    expect(linked.links, {'a': 'app-1'});
    expect(linked.withLink('a', null).links, isEmpty);
  });
}
