import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

DraftKey ak(ListingField f, {String locale = 'en-US'}) =>
    DraftKey(store: Store.apple, platform: 'IOS', locale: locale, field: f);
DraftKey gk(ListingField f, {String locale = 'en-US'}) =>
    DraftKey(store: Store.google, locale: locale, field: f);

ListingDraft mixedDraft() => ListingDraft(
      edits: {
        ak(ListingField.appleName): const DraftValue(base: 'A', value: 'AA'),
        gk(ListingField.googleTitle): const DraftValue(base: 'G', value: 'GG'),
      },
      newLocales: {
        (Store.apple, 'fr-FR'): 'en-US',
        (Store.google, 'de-DE'): null,
      },
      pendingVersion:
          const PendingVersion(platform: 'IOS', versionString: '2.0'),
    );

CachedGoogleListing cache() => CachedGoogleListing(
      snapshot: GoogleListingSnapshot(defaultLanguage: 'en-US', locales: {
        'en-US': {ListingField.googleTitle: 'G'},
      }),
      readAt: DateTime.utc(2026, 12, 1, 10, 30),
    );

LocalData roundTrip(LocalData d) => LocalData.fromJson(
    jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);

void main() {
  test('prependHistory conserva las 500 entradas más recientes', () {
    HistoryEntry entry(int id) => HistoryEntry(
          date: DateTime.utc(2026, 12, 1),
          appId: '$id',
          productKey: 'texts',
          productName: 'Textos',
          store: Store.apple,
          changed: 1,
          failed: 0,
          details: const [],
        );
    final previous = List.generate(500, entry);
    final data =
        LocalData(history: previous, listingDrafts: {'a1': mixedDraft()});
    final updated = data.prependHistory(entry(500));

    expect(updated.history.map((e) => e.appId),
        ['500', ...previous.take(499).map((e) => e.appId)]);
    expect(data.history, previous);
    expect(updated.listingDrafts, same(data.listingDrafts));
  });

  test('ida y vuelta JSON con borradores, caché e historial con kind', () {
    final d = LocalData(
      apps: const [LinkedApp(id: 'a1', name: 'A')],
      listingDrafts: {'a1': mixedDraft()},
      googleListingCache: {'a1': cache()},
      history: [
        HistoryEntry(
          date: DateTime.utc(2026, 12, 1),
          appId: 'a1',
          productKey: '',
          productName: 'Textos',
          store: Store.apple,
          changed: 1,
          failed: 0,
          details: const [],
          kind: 'texts',
        ),
      ],
    );
    final back = roundTrip(d);
    expect(back.listingDrafts['a1']!.toJson(), mixedDraft().toJson());
    expect(back.listingDrafts['a1']!.edits, mixedDraft().edits);
    final c = back.googleListingCache['a1']!;
    expect(c.readAt, DateTime.utc(2026, 12, 1, 10, 30));
    expect(c.readAt.isUtc, isTrue);
    expect(c.snapshot.toJson(), cache().snapshot.toJson());
    expect(back.history.single.kind, 'texts');
    expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
  });

  test('CA-13: JSON antiguo sin las claves nuevas carga y conserva lo suyo',
      () {
    final old = {
      'version': 1,
      'apps': [
        {'id': 'a1', 'name': 'Vieja'}
      ],
      'googleRegionsVersion': '2022/02',
      'preserveCurrentSubscribers': false,
      'history': [
        {
          'date': '2026-11-01T00:00:00.000Z',
          'appId': 'a1',
          'productKey': 'k',
          'productName': 'P',
          'store': 'google',
          'changed': 3,
          'failed': 1,
          'details': [],
        }
      ],
      'lastAppId': 'a1',
    };
    final d = LocalData.fromJson(old);
    expect(d.listingDrafts, isEmpty);
    expect(d.googleListingCache, isEmpty);
    expect(d.apps.single.name, 'Vieja');
    expect(d.preserveCurrentSubscribers, isFalse);
    expect(d.lastAppId, 'a1');
    expect(d.history.single.kind, isNull);
    expect(d.history.single.changed, 3);
    expect(d.history.single.toJson().containsKey('kind'), isFalse);
  });

  test('claves nulas cargan como vacías', () {
    final d =
        LocalData.fromJson({'listingDrafts': null, 'googleListingCache': null});
    expect(d.listingDrafts, isEmpty);
    expect(d.googleListingCache, isEmpty);
  });

  test('quitar una app borra su borrador y su caché, no los de otras', () {
    final d = LocalData(
      apps: const [
        LinkedApp(id: 'a1', name: 'A'),
        LinkedApp(id: 'a2', name: 'B'),
      ],
      listingDrafts: {'a1': mixedDraft(), 'a2': mixedDraft()},
      googleListingCache: {'a1': cache(), 'a2': cache()},
    );
    final r = d.deleteApp('a1');
    expect(r.apps.map((a) => a.id), ['a2']);
    expect(r.listingDrafts.keys, ['a2']);
    expect(r.googleListingCache.keys, ['a2']);
  });

  test('splitListingDraft reparte Apple a un lado y Google al otro', () {
    final (apple, google) = splitListingDraft(mixedDraft());
    expect(apple.edits.keys, [ak(ListingField.appleName)]);
    expect(apple.newLocales.keys, [(Store.apple, 'fr-FR')]);
    expect(apple.pendingVersion,
        const PendingVersion(platform: 'IOS', versionString: '2.0'));
    expect(google.edits.keys, [gk(ListingField.googleTitle)]);
    expect(google.newLocales.keys, [(Store.google, 'de-DE')]);
    expect(google.pendingVersion, isNull);
  });

  test('separar una app mueve lo de Google a la nueva y deja Apple', () {
    final d = LocalData(
      listingDrafts: {'a1': mixedDraft()},
      googleListingCache: {'a1': cache()},
    );
    final r = d.splitListingData('a1', 'n1');
    expect(r.listingDrafts['a1']!.edits.keys, [ak(ListingField.appleName)]);
    expect(r.listingDrafts['a1']!.pendingVersion, isNotNull);
    expect(r.listingDrafts['n1']!.edits.keys, [gk(ListingField.googleTitle)]);
    expect(r.googleListingCache.containsKey('a1'), isFalse);
    expect(r.googleListingCache['n1']!.readAt, cache().readAt);
  });

  test('separar sin borrador de una parte no deja borradores vacíos', () {
    final onlyApple = ListingDraft(edits: {
      ak(ListingField.appleName): const DraftValue(base: 'A', value: 'AA'),
    });
    final r = LocalData(listingDrafts: {'a1': onlyApple})
        .splitListingData('a1', 'n1');
    expect(r.listingDrafts.keys, ['a1']);
    expect(r.listingDrafts.values.every((x) => !x.isEmpty), isTrue);
  });

  test('unir dos apps junta sus borradores y la caché en la que queda', () {
    final (apple, google) = splitListingDraft(mixedDraft());
    final r = LocalData(
      apps: const [
        LinkedApp(id: 'a1', name: 'A'),
        LinkedApp(id: 'g1', name: 'G')
      ],
      listingDrafts: {'a1': apple, 'g1': google},
      googleListingCache: {'g1': cache()},
    ).mergeListingData('a1', 'g1');
    expect(r.listingDrafts.keys, ['a1']);
    expect(r.listingDrafts['a1']!.edits.keys.toSet(),
        mixedDraft().edits.keys.toSet());
    expect(r.listingDrafts['a1']!.newLocales.keys.toSet(),
        mixedDraft().newLocales.keys.toSet());
    expect(r.listingDrafts['a1']!.pendingVersion?.versionString, '2.0');
    expect(r.googleListingCache.keys, ['a1']);
    expect(r.googleListingCache['a1']!.readAt, cache().readAt);
  });

  test('unir sin nada de la app que desaparece no cambia nada', () {
    final d = LocalData(listingDrafts: {'a1': mixedDraft()});
    expect(identical(d.mergeListingData('a1', 'g1'), d), isTrue);
  });

  test('al unir, la app que queda gana en el mismo campo y en la caché', () {
    final k = gk(ListingField.googleTitle);
    final older = CachedGoogleListing(
        snapshot: cache().snapshot, readAt: DateTime.utc(2026, 1, 1));
    final r = LocalData(
      listingDrafts: {
        'a1': ListingDraft(
            edits: {k: const DraftValue(base: 'G', value: 'queda')}),
        'g1': ListingDraft(
            edits: {k: const DraftValue(base: 'G', value: 'se va')},
            pendingVersion:
                const PendingVersion(platform: 'IOS', versionString: '9')),
      },
      googleListingCache: {'a1': cache(), 'g1': older},
    ).mergeListingData('a1', 'g1');
    expect(r.listingDrafts['a1']!.edits[k]!.value, 'queda');
    expect(r.listingDrafts['a1']!.pendingVersion?.versionString, '9');
    expect(r.googleListingCache['a1']!.readAt, cache().readAt);
    expect(r.googleListingCache.containsKey('g1'), isFalse);
  });
}
