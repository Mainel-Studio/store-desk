import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

StoreOverview store(Store s, {Metric<int> downloads = const Value(10)}) =>
    StoreOverview(
      store: s,
      linked: true,
      published: const Value(true),
      downloads: downloads,
      revenue: const Value(Revenue(usd: 12.5, unconverted: {})),
      rating: const Value(Rating(average: 4.5, count: 20)),
      dataUntil: d(2026, 12, 1),
    );

AppOverview overview(String id) => AppOverview(
      appId: id,
      apple: store(Store.apple, downloads: const Value(7)),
      google: store(Store.google, downloads: const Value(9)),
      refreshedAt: DateTime.utc(2026, 12, 3, 9, 15),
    );

ListingDraft draft() => ListingDraft(edits: {
      DraftKey(
              store: Store.apple,
              platform: 'IOS',
              locale: 'en-US',
              field: ListingField.appleName):
          const DraftValue(base: 'A', value: 'AA'),
      DraftKey(
              store: Store.google,
              locale: 'en-US',
              field: ListingField.googleTitle):
          const DraftValue(base: 'G', value: 'GG'),
    });

CachedGoogleListing cache() => CachedGoogleListing(
      snapshot: GoogleListingSnapshot(defaultLanguage: 'en-US', locales: {
        'en-US': {ListingField.googleTitle: 'G'},
      }),
      readAt: DateTime.utc(2026, 12, 1, 10, 30),
    );

LocalData roundTrip(LocalData d, {void Function(String)? onSkip}) =>
    LocalData.fromJson(
        jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>,
        onSkip: onSkip);

void main() {
  test('ida y vuelta JSON de overviews, vendedor y bucket', () {
    final data = LocalData(
      apps: const [LinkedApp(id: 'a1', name: 'A')],
      overviews: {'a1': overview('a1')},
      appleVendorNumber: '85012345',
      googleReportsBucket: 'pubsite_prod_rev_0123',
    );
    final back = roundTrip(data);
    expect(back.appleVendorNumber, '85012345');
    expect(back.googleReportsBucket, 'pubsite_prod_rev_0123');
    expect(back.overviews.keys, ['a1']);
    expect(back.overviews['a1']!.toJson(), overview('a1').toJson());
  });

  test('sin campos nuevos: vacíos y null, y no se escriben', () {
    const data = LocalData();
    final json = data.toJson();
    expect(json.containsKey('overviews'), isFalse);
    expect(json.containsKey('appleVendorNumber'), isFalse);
    expect(json.containsKey('googleReportsBucket'), isFalse);
    final back = roundTrip(data);
    expect(back.overviews, isEmpty);
    expect(back.appleVendorNumber, isNull);
    expect(back.googleReportsBucket, isNull);
  });

  test('una foto dañada se salta y avisa; las demás se leen', () {
    final json = LocalData(apps: const [
      LinkedApp(id: 'a1', name: 'A'),
      LinkedApp(id: 'a2', name: 'B'),
    ], overviews: {
      'a1': overview('a1')
    }).toJson();
    final raw = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    (raw['overviews'] as Map)['a2'] = {'appId': 'a2', 'refreshedAt': 'nope'};
    final skipped = <String>[];
    final back = LocalData.fromJson(raw, onSkip: skipped.add);
    expect(back.overviews.keys, ['a1']);
    expect(skipped, ['overviews.a2']);
  });

  test('una foto guardada bajo otro id se salta', () {
    final raw = jsonDecode(jsonEncode(LocalData(apps: const [
      LinkedApp(id: 'a1', name: 'A'),
      LinkedApp(id: 'a9', name: 'B'),
    ], overviews: {
      'a1': overview('a1')
    }).toJson())) as Map<String, dynamic>;
    (raw['overviews'] as Map)['a9'] = (raw['overviews'] as Map)['a1'];
    final skipped = <String>[];
    final back = LocalData.fromJson(raw, onSkip: skipped.add);
    expect(back.overviews.keys, ['a1']);
    expect(skipped, ['overviews.a9']);
  });

  // Cierre F3: una foto de una app que ya no está no se carga.
  test('una foto sin su app se descarta al cargar', () {
    final data = LocalData(
      apps: const [LinkedApp(id: 'a1', name: 'A')],
      overviews: {'a1': overview('a1'), 'gone': overview('gone')},
    );
    final skipped = <String>[];
    expect(roundTrip(data, onSkip: skipped.add).overviews.keys, ['a1']);
    expect(skipped, isEmpty);
  });

  test('vendedor o bucket con tipo inesperado vuelven a null y avisan', () {
    final skipped = <String>[];
    final back = LocalData.fromJson(
        {'appleVendorNumber': 85, 'googleReportsBucket': true},
        onSkip: skipped.add);
    expect(back.appleVendorNumber, isNull);
    expect(back.googleReportsBucket, isNull);
    expect(skipped, containsAll(['appleVendorNumber', 'googleReportsBucket']));
  });

  test('copyWith y withSelection conservan los campos nuevos', () {
    final data = LocalData(
      overviews: {'a1': overview('a1')},
      appleVendorNumber: 'v',
      googleReportsBucket: 'pubsite_prod_rev_1',
    );
    for (final c in [data.copyWith(), data.withSelection('a1', null)]) {
      expect(c.overviews.keys, ['a1']);
      expect(c.appleVendorNumber, 'v');
      expect(c.googleReportsBucket, 'pubsite_prod_rev_1');
    }
    final o = data.copyWith(overviews: {});
    expect(o.overviews, isEmpty);
  });

  test('withReportAccess fija y borra vendedor y bucket', () {
    final data = const LocalData()
        .withReportAccess(appleVendorNumber: 'v', googleReportsBucket: 'b');
    expect(data.appleVendorNumber, 'v');
    expect(data.googleReportsBucket, 'b');
    final cleared = data.withReportAccess();
    expect(cleared.appleVendorNumber, isNull);
    expect(cleared.googleReportsBucket, isNull);
  });

  test('deleteApp borra su foto y deja la de otras apps', () {
    final data = LocalData(
      apps: const [
        LinkedApp(id: 'a1', name: 'A'),
        LinkedApp(id: 'a2', name: 'B')
      ],
      overviews: {'a1': overview('a1'), 'a2': overview('a2')},
    );
    expect(data.deleteApp('a1').overviews.keys, ['a2']);
  });

  test('mergeListingData: la foto de la que queda se conserva, la otra se va',
      () {
    final data =
        LocalData(overviews: {'a1': overview('a1'), 'a2': overview('a2')});
    final merged = data.mergeListingData('a1', 'a2');
    expect(merged.overviews.keys, ['a1']);
    expect(merged.overviews['a1']!.toJson(), overview('a1').toJson());
  });

  test('mergeListingData sin foto en la que queda no hereda la otra', () {
    final data = LocalData(overviews: {'a2': overview('a2')});
    expect(data.mergeListingData('a1', 'a2').overviews, isEmpty);
  });

  test('splitListingData reparte la foto por tienda', () {
    final data = LocalData(overviews: {'a1': overview('a1')});
    final split = data.splitListingData('a1', 'n1');
    final orig = split.overviews['a1']!;
    final fresh = split.overviews['n1']!;
    expect(orig.appId, 'a1');
    expect((orig.apple.downloads as Value<int>).value, 7);
    expect(orig.google.linked, isFalse);
    expect(
        orig.google.downloads,
        isA<Unavailable<int>>()
            .having((u) => u.reason, 'r', UnavailableReason.notLinked));
    expect(fresh.appId, 'n1');
    expect((fresh.google.downloads as Value<int>).value, 9);
    expect(fresh.apple.linked, isFalse);
    expect(fresh.apple.revenue, isA<Unavailable<Revenue>>());
    expect(fresh.refreshedAt, orig.refreshedAt);
  });

  test('splitListingData de Apple: Google se queda y la caché no se mueve', () {
    final data = LocalData(
        overviews: {'a1': overview('a1')}, googleListingCache: {'a1': cache()});
    final split = data.splitListingData('a1', 'n1', store: Store.apple);
    expect(split.overviews['a1']!.apple.linked, isFalse);
    expect((split.overviews['a1']!.google.downloads as Value<int>).value, 9);
    expect((split.overviews['n1']!.apple.downloads as Value<int>).value, 7);
    expect(split.overviews['n1']!.google.linked, isFalse);
    expect(split.googleListingCache.keys, ['a1']);
  });

  test('mergeListingData con borrador en la que se va: la foto también se va',
      () {
    final data = LocalData(
      overviews: {'a1': overview('a1'), 'a2': overview('a2')},
      listingDrafts: {'a2': draft()},
      googleListingCache: {'a2': cache()},
    );
    final merged = data.mergeListingData('a1', 'a2');
    expect(merged.overviews.keys, ['a1']);
    expect(merged.listingDrafts.keys, ['a1']);
    expect(merged.googleListingCache.keys, ['a1']);
  });

  test('splitListingData reparte foto, borrador y caché a la vez', () {
    final data = LocalData(
      overviews: {'a1': overview('a1')},
      listingDrafts: {'a1': draft()},
      googleListingCache: {'a1': cache()},
    );
    final split = data.splitListingData('a1', 'n1');
    expect(split.overviews.keys, unorderedEquals(['a1', 'n1']));
    expect(split.overviews['n1']!.apple.linked, isFalse);
    expect(split.listingDrafts.keys, unorderedEquals(['a1', 'n1']));
    expect(split.googleListingCache.keys, ['n1']);
  });
}
