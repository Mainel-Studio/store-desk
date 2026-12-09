// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'package:store_desk_core/store_desk_core.dart';
import 'package:store_desk_tools/src/cli.dart';
import 'package:test/test.dart';

// CLI de anuncios (spec ingresos-admob, CA8): mismos importes que la consulta.

DateTime _d(int m, int d) => DateTime.utc(2026, m, d);

void main() {
  AdHistory? stored;
  final queries = DeskQueries(
    () async => const LocalData(apps: [
      LinkedApp(id: 'L1', name: 'Uno', googlePackage: 'com.a'),
    ]),
    (_) => throw UnimplementedError(),
    readAds: () async => stored,
    writeAds: (h) async => stored = h,
  );

  setUp(() => stored = AdHistory(
        publisherId: 'p',
        syncedAt: _d(12, 9),
        apps: {
          'and': AdApp(
              name: 'A',
              platform: AdPlatform.android,
              storeId: 'com.a',
              earnings: MetricSeries(spans: [
                Span(_d(12, 1), _d(12, 1), {'EUR': 1.5}),
                Span(_d(12, 2), _d(12, 2), {'EUR': 0.25}),
              ])),
          'loose': const AdApp(name: 'Suelta'),
        },
      ));

  Future<(int, String)> run(List<String> args) async {
    final out = StringBuffer();
    final code =
        await runCli(args, queries, output: out, errors: StringBuffer());
    return (code, out.toString());
  }

  test('ads revenue --json', () async {
    final (code, out) = await run([
      'ads',
      'revenue',
      '--from',
      '2026-12-01',
      '--to',
      '2026-12-02',
      '--json'
    ]);
    expect(code, 0);
    final data = (jsonDecode(out) as Map)['data'] as Map;
    expect((data['apps'] as List).single['amounts'], {'EUR': 1.75});
  });

  test('ads revenue con fecha inválida: código 2', () async {
    final (code, _) =
        await run(['ads', 'revenue', '--from', 'ayer', '--to', '2026-12-02']);
    expect(code, 2);
  });

  test('ads link asocia a mano', () async {
    final (code, _) =
        await run(['ads', 'link', '--ad-app', 'loose', '--app', 'L1']);
    expect(code, 0);
    expect(stored!.links, {'loose': 'L1'});
  });
}
