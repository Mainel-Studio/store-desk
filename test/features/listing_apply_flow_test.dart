import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/history/history_page.dart';
import 'package:store_desk/src/features/listing/listing_flow.dart';
import 'package:store_desk/src/features/listing/listing_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// T012: añadir idioma, preparar versión, Simular, Aplicar, conflictos y
// resultado. Sin red: las lecturas y los envíos son falsos.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  bool failing = false;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    if (failing) throw FileSystemException('disco lleno');
    data = d;
  }
}

class _Connected extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials(
      apple: AppleCredentials('i', 'k', 'pem'),
      google: GoogleCredentials('svc@x', 'pem', 'https://oauth2.test/token'));
}

const _app = LinkedApp(
    id: 'a1',
    name: 'Orbit Notes',
    appleAppId: '111',
    bundleId: 'com.example.orbit',
    googlePackage: 'com.example.orbit');

const _desc = 'Descripción vigente';

AppleListingSnapshot _apple({
  bool infoEditable = true,
  bool versionEditable = true,
  String desc = _desc,
  String name = 'Orbit',
  String live = '1.4.2',
  String? newVersionId,
  Map<String, AppleLocaleTexts>? locales,
}) {
  AppleInfoRef info(String id, String s) => AppleInfoRef(id: id, state: s);
  AppleVersionRef ver(String id, String v, String s) =>
      AppleVersionRef(id: id, platform: 'IOS', versionString: v, state: s);
  final editableId = newVersionId ?? 'v1';
  return AppleListingSnapshot(
    editableInfo: infoEditable ? info('i1', 'PREPARE_FOR_SUBMISSION') : null,
    liveInfo: info('i0', 'READY_FOR_SALE'),
    editableVersion: versionEditable
        ? ver(editableId, '1.4.3', 'PREPARE_FOR_SUBMISSION')
        : null,
    liveVersion: ver('v0', live, 'READY_FOR_SALE'),
    platforms: const ['IOS'],
    platform: 'IOS',
    locales: locales ??
        {
          'es-ES': AppleLocaleTexts(
            infoLocId: 'il-es',
            versionLocId: newVersionId != null ? 'vl-new-es' : 'vl-es',
            values: {
              ListingField.appleName: name,
              ListingField.appleSubtitle: 'Notas',
              ListingField.appleDescription: desc,
              ListingField.appleKeywords: 'notas,diario',
              ListingField.applePromotionalText: 'Promo vigente',
              ListingField.appleWhatsNew: 'Novedades vigentes',
              ListingField.applePrivacyPolicyUrl:
                  'https://orbit.app/privacidad',
              ListingField.appleSupportUrl: 'https://orbit.app/soporte',
            },
          ),
          'en-US': AppleLocaleTexts(
            infoLocId: 'il-en',
            versionLocId: 'vl-en',
            values: {
              ListingField.appleName: 'Orbit EN',
              ListingField.appleDescription: 'Live description',
            },
          ),
        },
  );
}

GoogleListingSnapshot _google({String title = 'Orbit Google'}) =>
    GoogleListingSnapshot(
      defaultLanguage: 'es-ES',
      locales: {
        'es-ES': {
          ListingField.googleTitle: title,
          ListingField.googleShortDescription: 'Corta',
          ListingField.googleFullDescription: 'Completa',
        },
      },
    );

ListingSnapshots _snaps(AppleListingSnapshot a, [GoogleListingSnapshot? g]) =>
    ListingSnapshots(
        apple: a,
        google: g ?? _google(),
        googleReadAt: DateTime.utc(2026, 12, 3));

class _Harness {
  _Harness(this.store);
  final _MemoryStore store;
  final keys = <ListingKey>[];
  int googleReads = 0;
  final sent = <WriteRequest>[];

  /// Lo que devuelve cada lectura (se ve después de lo enviado hasta ahora).
  late ListingSnapshots Function(_Harness) read = (_) => _snaps(_apple());

  /// Respuesta de cada envío; lanza para simular un fallo de la tienda.
  Future<Map<String, dynamic>> Function(WriteRequest) respond = (w) async {
    if (w.method == 'POST' && w.url.endsWith('/v1/appStoreVersions')) {
      return {
        'data': {'id': 'v2'}
      };
    }
    if (w.method == 'POST' && w.url.endsWith('/edits')) return {'id': 'e1'};
    return {};
  };

  bool sentCreateVersion() => sent
      .any((w) => w.method == 'POST' && w.url.endsWith('/v1/appStoreVersions'));
  List<String> get sentLines => [for (final w in sent) '${w.method} ${w.url}'];
}

Widget _scope(_Harness h, Widget child) => ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(h.store),
        credentialsProvider.overrideWith(_Connected.new),
        appleListingProvider.overrideWith((ref, key) async {
          h.keys.add(key);
          return h.read(h);
        }),
        googleListingProvider.overrideWith((ref, appId) async {
          h.googleReads++;
          return h.read(h);
        }),
        listingSendersProvider.overrideWithValue((
          apple: (w) async {
            h.sent.add(w);
            return h.respond(w);
          },
          google: (w) async {
            h.sent.add(w);
            return h.respond(w);
          },
          microsoft: (w) async {
            h.sent.add(w);
            return h.respond(w);
          },
        )),
      ],
      child: child,
    );

Future<_Harness> _open(WidgetTester tester,
    {LocalData? data,
    _Harness? harness,
    Locale locale = const Locale('es')}) async {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h =
      harness ?? _Harness(_MemoryStore(data ?? const LocalData(apps: [_app])));
  await tester.pumpWidget(_scope(
      h,
      MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: const Scaffold(body: ListingPage(app: _app)),
      )));
  await tester.pumpAndSettle();
  return h;
}

Finder _cell(Store s, String locale, ListingField f) =>
    find.byKey(ValueKey('cell-${s.name}-$locale-${f.name}'));
Finder _input(Store s, String locale, ListingField f) =>
    find.descendant(of: _cell(s, locale, f), matching: find.byType(TextField));

/// Elige la tienda en el menú y abre esos idiomas (los cerrados).
Future<void> _reveal(WidgetTester tester, Store s, List<String> locales) async {
  await tester.tap(find.byKey(ValueKey('listing-store-${s.name}')));
  await tester.pumpAndSettle();
  for (final loc in locales) {
    final open = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('cell-${s.name}-$loc-'));
    if (open.evaluate().isNotEmpty) continue;
    final header = find.byKey(ValueKey('locale-header-${s.name}-$loc'));
    await tester.ensureVisible(header);
    await tester.tap(header);
    await tester.pumpAndSettle();
  }
}

DraftKey _key(String locale, ListingField f, {String platform = 'IOS'}) =>
    DraftKey(store: Store.apple, platform: platform, locale: locale, field: f);
DraftKey _gkey(String locale, ListingField f) =>
    DraftKey(store: Store.google, platform: null, locale: locale, field: f);

LocalData _withDraft(ListingDraft d, {List<HistoryEntry> history = const []}) =>
    LocalData(apps: const [_app], listingDrafts: {'a1': d}, history: history);

final _simulate = find.byKey(const ValueKey('listing-simulate'));
final _apply = find.byKey(const ValueKey('listing-apply'));
final _planDialog = find.byKey(const ValueKey('listing-plan-dialog'));
final _confirmDialog = find.byKey(const ValueKey('listing-confirm-dialog'));
final _resultDialog = find.byKey(const ValueKey('listing-result-dialog'));

Finder _in(Finder dialog, String text) =>
    find.descendant(of: dialog, matching: find.textContaining(text));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Confirma el diálogo de Aplicar.
Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.descendant(
      of: _confirmDialog,
      matching: find.widgetWithText(FilledButton, 'Aplicar')));
  await tester.pumpAndSettle();
}

ListingDraft _descDraft([String value = 'Nueva descripción']) => ListingDraft()
    .withEdit(_key('es-ES', ListingField.appleDescription), _desc, value);

void main() {
  group('Simular', () {
    testWidgets('edita, simula y ve el cambio; no se envía nada',
        (tester) async {
      final h = await _open(tester);
      await _reveal(tester, Store.apple, ['es-ES']);
      await tester.enterText(
          _input(Store.apple, 'es-ES', ListingField.appleDescription),
          'Nueva descripción');
      await tester.pumpAndSettle();
      final applesBefore = h.keys.length;
      final googleBefore = h.googleReads;

      await _tap(tester, _simulate);

      expect(_planDialog, findsOneWidget);
      expect(
          _in(_planDialog, 'es-ES · Descripción: $_desc → Nueva descripción'),
          findsOneWidget);
      expect(h.sent, isEmpty);
      // Relectura fresca de las dos tiendas.
      expect(h.keys.length, applesBefore + 1);
      expect(h.googleReads, googleBefore + 1);
    });

    testWidgets('sin borrador, Simular y Aplicar están desactivados y lo dicen',
        (tester) async {
      await _open(tester);
      expect(tester.widget<ButtonStyleButton>(_simulate).onPressed, isNull);
      expect(tester.widget<ButtonStyleButton>(_apply).onPressed, isNull);
      expect(find.textContaining('Sin cambios'), findsOneWidget);
    });

    testWidgets('los marcadores se ven tal cual en Simular', (tester) async {
      final draft = _descDraft().withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (_) => _snaps(_apple(versionEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'Crear versión 1.4.3'), findsOneWidget);
      expect(_in(_planDialog, '{versión nueva'), findsWidgets);
      expect(h.sent, isEmpty);
    });

    testWidgets('lo omitido sale con su motivo traducido', (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'x' * 31);
      final h = _Harness(_MemoryStore(_withDraft(draft)));
      await _open(tester, harness: h);

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'es-ES · Nombre'), findsWidgets);
      expect(_in(_planDialog, 'Supera el límite (31/30)'), findsWidgets);
      expect(_in(_planDialog, 'overLimit'), findsNothing);
      expect(h.sent, isEmpty);
    });

    testWidgets(
        'CA-8: un idioma nuevo al que le falta un obligatorio no se da de alta y dice qué falta',
        (tester) async {
      final h = await _open(tester);
      await _reveal(tester, Store.google, []);
      await _tap(tester, find.byKey(const ValueKey('add-locale-google')));
      await _tap(tester, find.byKey(const ValueKey('add-locale-pick')));
      await _tap(tester, find.text('fr-FR').last);
      await _tap(tester, find.byKey(const ValueKey('add-locale-confirm')));
      await tester.enterText(
          _input(Store.google, 'fr-FR', ListingField.googleTitle), 'Orbit FR');
      await tester.pumpAndSettle();

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'fr-FR · Descripción corta'), findsWidgets);
      expect(_in(_planDialog, 'Falta un campo obligatorio'), findsWidgets);
      expect(_in(_planDialog, 'fr-FR · Título'), findsWidgets);
      expect(h.sent, isEmpty);
    });

    testWidgets(
        'conflicto: la consola cambió el campo; se ve base, tienda y mío',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(_descDraft('Mía'))))
        ..read = (_) => _snaps(_apple(desc: 'Cambiado en consola'));
      await _open(tester, harness: h);

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'Conflictos'), findsOneWidget);
      expect(_in(_planDialog, 'es-ES · Descripción'), findsWidgets);
      expect(_in(_planDialog, 'Base: $_desc'), findsOneWidget);
      expect(_in(_planDialog, 'Tienda ahora: Cambiado en consola'),
          findsOneWidget);
      expect(_in(_planDialog, 'Mío: Mía'), findsOneWidget);
      expect(h.sent, isEmpty);
    });

    testWidgets(
        'T011-e: un valor que ya coincide con la tienda sale del borrador, no es cambio ni conflicto',
        (tester) async {
      final draft = ListingDraft().withEdit(
          _key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (_) => _snaps(_apple(name: 'Orbit Pro'));
      await _open(tester, harness: h);

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'Conflictos'), findsNothing);
      expect(_in(_planDialog, 'es-ES · Nombre'), findsNothing);
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });
  });

  group('Aplicar', () {
    ListingDraft twoStores() => _descDraft().copyWith(edits: {
          ..._descDraft().edits,
          _gkey('es-ES', ListingField.googleTitle):
              const DraftValue(base: 'Orbit Google', value: 'Orbit G2'),
        });

    testWidgets('la confirmación nombra app, tiendas, idiomas, campos y avisos',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(twoStores())));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsOneWidget);
      for (final t in [
        'Orbit Notes',
        'App Store',
        'Google Play',
        'es-ES',
        'Descripción',
        'Título',
        // Aviso de Google: no cancela revisión y abre una edición.
        'ERROR_IF_IN_REVIEW',
        'edición',
      ]) {
        expect(_in(_confirmDialog, t), findsWidgets, reason: t);
      }
      // Las líneas y avisos propios de la confirmación, con su texto entero
      // (el mismo texto suelto también sale en la lista de cambios).
      final l = lookupAppLocalizations(const Locale('es'));
      for (final t in [
        'Tiendas: App Store, Google Play',
        'Idiomas: es-ES',
        'Campos: Descripción, Título',
        l.listingConfirmGoogleWarning,
        l.listingConfirmNote,
      ]) {
        expect(find.descendant(of: _confirmDialog, matching: find.text(t)),
            findsOneWidget,
            reason: t);
      }
      await tester.tap(
          find.descendant(of: _confirmDialog, matching: find.text('Cancelar')));
      await tester.pumpAndSettle();
      expect(h.sent, isEmpty);
      expect(h.store.data.listingDrafts['a1'], isNotNull);
    });

    testWidgets('sin cambios de Google la confirmación no lleva su aviso',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(_descDraft())));
      await _open(tester, harness: h);
      await _tap(tester, _apply);
      final l = lookupAppLocalizations(const Locale('es'));
      expect(
          find.descendant(
              of: _confirmDialog,
              matching: find.text(l.listingConfirmGoogleWarning)),
          findsNothing);
      expect(
          find.descendant(
              of: _confirmDialog, matching: find.text('Tiendas: App Store')),
          findsOneWidget);
    });

    testWidgets(
        'CA-5: lo enviado es exactamente el plan; relee otra vez al confirmar',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(twoStores())));
      await _open(tester, harness: h);
      final applesBefore = h.keys.length;
      final googleBefore = h.googleReads;

      await _tap(tester, _apply);
      expect(h.keys.length, applesBefore + 1);
      expect(h.googleReads, googleBefore + 1);
      await _confirm(tester);

      // Nueva relectura tras confirmar.
      expect(h.keys.length, applesBefore + 2);
      expect(h.googleReads, googleBefore + 2);

      final plan = planListingChanges(
          requests: kListingRequests,
          _app,
          apple: _apple(),
          google: _google(),
          draft: twoStores());
      final apple = plan.steps.where((s) => s.store == Store.apple);
      expect([for (final w in h.sent.take(apple.length)) w.toText()],
          [for (final s in apple) s.request.toText()]);
      expect(h.sentLines.skip(apple.length).toList(), [
        'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits',
        'PATCH https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1/listings/es-ES',
        'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1:validate',
        'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.example.orbit/edits/e1:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
      ]);
      expect(_resultDialog, findsOneWidget);
      expect(_in(_resultDialog, 'App Store · es-ES · Descripción: Aplicado'),
          findsOneWidget);
      expect(_in(_resultDialog, 'Google Play · es-ES · Título: Aplicado'),
          findsOneWidget);
      // Lo aplicado deja el borrador.
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });

    testWidgets(
        'CA-9: un conflicto que ya está al abrir la confirmación no deja aplicar',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(_descDraft('Mía'))))
        ..read = (_) => _snaps(_apple(desc: 'Cambiado en consola'));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsNothing);
      expect(_in(_planDialog, 'Nada que aplicar'), findsOneWidget);
      expect(_in(_planDialog, 'Tienda ahora: Cambiado en consola'),
          findsOneWidget);
      expect(h.sent, isEmpty);
    });

    testWidgets(
        'CA-9: un conflicto nuevo tras confirmar no se envía y se muestra',
        (tester) async {
      late _Harness h;
      h = _Harness(_MemoryStore(_withDraft(_descDraft('Mía'))))
        // Lecturas: abrir (1), antes de confirmar (2), tras confirmar (3).
        ..read = (hh) => _snaps(
            _apple(desc: hh.keys.length >= 3 ? 'Cambiado en consola' : _desc));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsOneWidget);
      await _confirm(tester);

      expect(h.sent, isEmpty);
      expect(_resultDialog, findsOneWidget);
      expect(_in(_resultDialog, 'Tienda ahora: Cambiado en consola'),
          findsOneWidget);
      expect(_in(_resultDialog, 'Base: $_desc'), findsOneWidget);
      expect(_in(_resultDialog, 'Mío: Mía'), findsOneWidget);
      // Sigue como borrador.
      expect(h.store.data.listingDrafts['a1']!.edits, isNotEmpty);
    });

    testWidgets('CA-5: lo que no estaba en la lista confirmada no se envía',
        (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
          .withEdit(
              _key('es-ES', ListingField.appleDescription), _desc, 'Nueva');
      // Lecturas: abrir (1), antes de confirmar (2), tras confirmar (3). El
      // nombre choca en la 2 (no entra en la lista) y deja de chocar en la 3.
      final h = _Harness(_MemoryStore(_withDraft(draft)));
      h.read =
          (hh) => _snaps(_apple(name: hh.keys.length == 2 ? 'Otro' : 'Orbit'));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsOneWidget);
      await _confirm(tester);

      expect(h.sent, isEmpty);
      expect(find.textContaining('cambió otra vez'), findsOneWidget);
      expect(h.store.data.listingDrafts['a1']!.edits.length, 2);
    });

    testWidgets(
        'CA-10: App Store rechaza un cambio y acepta otro; resultado por cambio e historial',
        (tester) async {
      final draft = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
          .withEdit(
              _key('es-ES', ListingField.appleDescription), _desc, 'Nueva');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..respond = (w) async {
          if (w.url.contains('appStoreVersionLocalizations')) {
            throw ApiException(409, 'Apple says no');
          }
          return {};
        };
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      expect(_in(_resultDialog, 'App Store · es-ES · Nombre: Aplicado'),
          findsOneWidget);
      expect(
          _in(_resultDialog,
              'App Store · es-ES · Descripción: Fallo: (409) Apple says no'),
          findsOneWidget);
      // Solo el fallido sigue como borrador.
      expect(h.store.data.listingDrafts['a1']!.edits.keys,
          [_key('es-ES', ListingField.appleDescription)]);
      // Historial `texts`: aplicado y fallido, con antes y después.
      final e = h.store.data.history.single;
      expect(e.kind, 'texts');
      expect(e.store, Store.apple);
      expect((e.changed, e.failed), (1, 1));
      expect(
          e.details,
          containsAll([
            {
              'store': 'apple',
              'locale': 'es-ES',
              'field': 'appleName',
              'before': 'Orbit',
              'after': 'Orbit Pro',
              'ok': true,
              'message': '',
            },
            {
              'store': 'apple',
              'locale': 'es-ES',
              'field': 'appleDescription',
              'before': _desc,
              'after': 'Nueva',
              'ok': false,
              'message': '(409) Apple says no',
            },
          ]));
    });

    testWidgets(
        'CA-11/CA-17: Google rechaza el conjunto: mensaje tal cual, edición borrada, todo sigue como borrador',
        (tester) async {
      final draft = ListingDraft().withEdit(
          _gkey('es-ES', ListingField.googleTitle), 'Orbit Google', 'Orbit G2');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..respond = (w) async {
          if (w.url.contains(':commit')) {
            throw ApiException(400, 'CHANGES_ALREADY_IN_REVIEW: en revisión');
          }
          if (w.url.endsWith('/edits')) return {'id': 'e1'};
          return {};
        };
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      expect(
          _in(_resultDialog, '(400) CHANGES_ALREADY_IN_REVIEW'), findsWidgets);
      expect(h.sent.last.method, 'DELETE');
      expect(h.store.data.listingDrafts['a1']!.edits, isNotEmpty);
      final e = h.store.data.history.single;
      expect(e.kind, 'texts');
      expect(e.store, Store.google);
      expect((e.changed, e.failed), (0, 1));
      expect(e.details.single['ok'], false);
      expect(
          e.details.single['message'], contains('CHANGES_ALREADY_IN_REVIEW'));
    });

    testWidgets(
        'commit de Google con resultado desconocido: no se borra y se avisa',
        (tester) async {
      final draft = ListingDraft().withEdit(
          _gkey('es-ES', ListingField.googleTitle), 'Orbit Google', 'Orbit G2');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..respond = (w) async {
          if (w.url.contains(':commit')) {
            throw ApiException(503, 'Service Unavailable');
          }
          if (w.url.endsWith('/edits')) return {'id': 'e1'};
          return {};
        };
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      expect(_in(_resultDialog, 'no se sabe si'), findsOneWidget);
      expect(h.sent.any((w) => w.method == 'DELETE'), isFalse);
      expect(h.store.data.listingDrafts['a1']!.edits, isNotEmpty);
      // En el historial no es un error: resultado desconocido.
      final e = h.store.data.history.single;
      expect(e.store, Store.google);
      expect((e.changed, e.failed), (0, 0));
      expect(e.details.single['ok'], isNull);
      expect(e.details.single['outcome'], 'unknown');
    });

    testWidgets(
        'si la relectura de App Store falla tras crear la versión se dice con el mensaje',
        (tester) async {
      final draft = _descDraft().withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      late _Harness h;
      h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (hh) => hh.sentCreateVersion()
            ? ListingSnapshots(
                appleError: ApiException(500, 'boom reread'),
                google: _google(),
                googleReadAt: DateTime.utc(2026))
            : _snaps(_apple(versionEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      expect(_in(_resultDialog, 'boom reread'), findsWidgets);
      expect(_in(_resultDialog, 'releer'), findsWidgets);
    });

    testWidgets(
        'si no se puede guardar el historial se avisa y se ve el resultado',
        (tester) async {
      final h = _Harness(_MemoryStore(_withDraft(_descDraft())));
      await _open(tester, harness: h);
      await _tap(tester, _apply);
      h.store.failing = true;
      await _confirm(tester);

      expect(_resultDialog, findsOneWidget);
      expect(_in(_resultDialog, 'App Store · es-ES · Descripción: Aplicado'),
          findsOneWidget);
      expect(_in(_resultDialog, 'No se pudo guardar el historial'),
          findsOneWidget);
    });

    testWidgets(
        'si solo queda crear la versión, la confirmación lo avisa (cola #10)',
        (tester) async {
      // Todo texto de App Store choca con la consola: solo queda la versión.
      final draft = _descDraft('Mía').withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (_) =>
            _snaps(_apple(versionEditable: false, desc: 'Cambiado en consola'));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsOneWidget);
      expect(_in(_confirmDialog, 'Solo se creará la versión'), findsOneWidget);
      expect(_in(_confirmDialog, 'Conflictos'), findsOneWidget);
    });

    testWidgets(
        'T012-07: con versión pendiente y sin textos de App Store no se avisa de «solo la versión»',
        (tester) async {
      final draft = ListingDraft().withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (_) => _snaps(_apple(versionEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_confirmDialog, findsOneWidget);
      expect(_in(_confirmDialog, 'Se crea la versión 1.4.3'), findsWidgets);
      expect(_in(_confirmDialog, 'Solo se creará la versión'), findsNothing);
    });

    testWidgets(
        'T012-07: con textos de Google editados y sin textos de App Store tampoco',
        (tester) async {
      final draft = ListingDraft()
          .withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '1.4.3'))
          .withEdit(_gkey('es-ES', ListingField.googleTitle), 'Orbit Google',
              'Orbit G2');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (_) => _snaps(_apple(versionEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      expect(_in(_confirmDialog, 'Solo se creará la versión'), findsNothing);
    });

    testWidgets('el resultado de un paso omitido lleva su motivo traducido',
        (tester) async {
      // Un idioma nuevo de App Store sin info editable ni versión pendiente.
      final draft = ListingDraft()
          .withNewLocale(Store.apple, 'fr-FR', null)
          .withEdit(_key('fr-FR', ListingField.appleName), '', 'Orbit FR')
          .withEdit(_key('fr-FR', ListingField.appleDescription), '', 'Desc');
      final h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read =
            (_) => _snaps(_apple(infoEditable: false, versionEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _simulate);
      expect(_in(_planDialog, 'newLocaleNoTarget'), findsNothing);
      expect(_in(_planDialog, 'fr-FR · Nombre'), findsWidgets);
    });
  });

  group('Resultado de Aplicar', () {
    testWidgets('un paso omitido se ve en el resultado con su motivo traducido',
        (tester) async {
      final draft = _descDraft().withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      final h = _Harness(_MemoryStore(_withDraft(draft)));
      h.read = (_) => _snaps(_apple(versionEditable: false));
      h.respond = (w) async {
        if (w.url.endsWith('/v1/appStoreVersions')) {
          throw ApiException(409, 'version exists');
        }
        return {};
      };
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      final l = lookupAppLocalizations(const Locale('es'));
      expect(_resultDialog, findsOneWidget);
      expect(
          _in(_resultDialog,
              'App Store · es-ES · Descripción: ${l.listingStatusSkipped(listingReasonText(l, 'createVersionFailed'))}'),
          findsOneWidget);
      expect(_in(_resultDialog, 'createVersionFailed'), findsNothing);
      expect(_in(_resultDialog, 'version exists'), findsWidgets);
    });

    testWidgets('un paso con dos cambios los muestra los dos en el resultado',
        (tester) async {
      final draft = _descDraft().withEdit(
          _key('es-ES', ListingField.appleWhatsNew),
          'Novedades vigentes',
          'Otras novedades');
      final h = _Harness(_MemoryStore(_withDraft(draft)));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      await _confirm(tester);

      // Una sola petición lleva los dos campos.
      expect(h.sent.where((w) => w.method == 'PATCH'), hasLength(1));
      expect(_in(_resultDialog, 'App Store · es-ES · Descripción: Aplicado'),
          findsOneWidget);
      expect(_in(_resultDialog, 'App Store · es-ES · Novedades: Aplicado'),
          findsOneWidget);
    });
  });

  group('Preparar versión', () {
    final prepare = find.byKey(const ValueKey('prepare-version'));
    final versionField = find.byKey(const ValueKey('prepare-version-field'));
    final versionOk = find.byKey(const ValueKey('prepare-version-confirm'));

    _Harness noVersion() =>
        _Harness(_MemoryStore(const LocalData(apps: [_app])))
          ..read = (_) =>
              _snaps(_apple(versionEditable: false, infoEditable: false));

    testWidgets('propone el publicado +1 en el último componente y se guarda',
        (tester) async {
      final h = noVersion();
      await _open(tester, harness: h);
      await _tap(tester, prepare);

      expect(tester.widget<TextField>(versionField).controller!.text, '1.4.3');
      await _tap(tester, versionOk);
      expect(h.store.data.listingDrafts['a1']!.pendingVersion,
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      expect(h.sent, isEmpty);
    });

    testWidgets(
        'la versión se puede cambiar; la cabecera refleja la pendiente y desbloquea campos',
        (tester) async {
      final h = noVersion();
      await _open(tester, harness: h);
      await _reveal(tester, Store.apple, ['es-ES']);
      expect(_input(Store.apple, 'es-ES', ListingField.appleDescription),
          findsNothing);

      await _tap(tester, prepare);
      await tester.enterText(versionField, '1.5.0');
      await tester.pumpAndSettle();
      await _tap(tester, versionOk);

      expect(h.store.data.listingDrafts['a1']!.pendingVersion!.versionString,
          '1.5.0');
      expect(find.textContaining('Versión 1.5.0 '), findsOneWidget);
      expect(find.textContaining('se creará al aplicar'), findsOneWidget);
      expect(_input(Store.apple, 'es-ES', ListingField.appleDescription),
          findsOneWidget);
      expect(
          _input(Store.apple, 'es-ES', ListingField.appleName), findsOneWidget);
      // Ya hay una pendiente: no se ofrece otra.
      expect(prepare, findsNothing);
    });

    testWidgets('con una versión editable no se ofrece', (tester) async {
      await _open(tester);
      expect(prepare, findsNothing);
    });

    testWidgets('cancelar no guarda nada', (tester) async {
      final h = noVersion();
      await _open(tester, harness: h);
      await _tap(tester, prepare);
      await _tap(tester, find.text('Cancelar'));
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });

    testWidgets('un número vacío no se acepta', (tester) async {
      final h = noVersion();
      await _open(tester, harness: h);
      await _tap(tester, prepare);
      await tester.enterText(versionField, '  ');
      await tester.pumpAndSettle();
      expect(tester.widget<ButtonStyleButton>(versionOk).onPressed, isNull);
    });

    testWidgets(
        'CA-7/CA-15: la confirmación pone la versión antes que la descripción y la versión nueva recibe el borrador',
        (tester) async {
      final draft = _descDraft().withPendingVersion(
          const PendingVersion(platform: 'IOS', versionString: '1.4.3'));
      late _Harness h;
      h = _Harness(_MemoryStore(_withDraft(draft)))
        ..read = (hh) => _snaps(hh.sentCreateVersion()
            ? _apple(
                versionEditable: true,
                infoEditable: false,
                newVersionId: 'v2',
                desc: _desc)
            : _apple(versionEditable: false, infoEditable: false));
      await _open(tester, harness: h);

      await _tap(tester, _apply);
      final create = find.descendant(
          of: _confirmDialog,
          matching: find.textContaining('Crear versión 1.4.3'));
      final change = find.descendant(
          of: _confirmDialog,
          matching: find.textContaining('es-ES · Descripción: $_desc'));
      expect(create, findsWidgets);
      expect(change, findsOneWidget);
      expect(tester.getTopLeft(create.first).dy,
          lessThan(tester.getTopLeft(change).dy));
      expect(_in(_confirmDialog, 'versión 1.4.3'), findsWidgets);

      await _confirm(tester);
      expect(h.sentLines, [
        'POST https://api.appstoreconnect.apple.com/v1/appStoreVersions',
        'PATCH https://api.appstoreconnect.apple.com/v1/appStoreVersionLocalizations/vl-new-es',
      ]);
      expect(h.sent.last.body['data']['attributes'],
          {'description': 'Nueva descripción'});
      expect(_in(_resultDialog, 'App Store · Versión 1.4.3: Aplicado'),
          findsOneWidget);
      // Creada y aplicada: el borrador queda vacío.
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });
  });

  group('Añadir idioma', () {
    Future<void> add(WidgetTester tester, Store s, String locale,
        {String? copyFrom}) async {
      await _reveal(tester, s, []);
      await _tap(tester, find.byKey(ValueKey('add-locale-${s.name}')));
      await _tap(tester, find.byKey(const ValueKey('add-locale-pick')));
      await _tap(tester, find.text(locale).last);
      if (copyFrom != null) {
        await _tap(tester, find.byKey(const ValueKey('add-locale-copy')));
        await _tap(tester, find.text(copyFrom).last);
      }
      await _tap(tester, find.byKey(const ValueKey('add-locale-confirm')));
    }

    testWidgets('vacío: aparece la fila marcada como alta y editable',
        (tester) async {
      final h = await _open(tester);
      await add(tester, Store.apple, 'fr-FR');
      expect(h.store.data.listingDrafts['a1']!.newLocales,
          {(Store.apple, 'fr-FR'): null});
      expect(find.byKey(const ValueKey('locale-apple-fr-FR')), findsOneWidget);
      expect(find.text('Idioma nuevo'), findsOneWidget);
      expect(
          _input(Store.apple, 'fr-FR', ListingField.appleName), findsOneWidget);
    });

    testWidgets('no ofrece un idioma que la ficha ya tiene', (tester) async {
      await _open(tester);
      await _tap(tester, find.byKey(const ValueKey('add-locale-apple')));
      await _tap(tester, find.byKey(const ValueKey('add-locale-pick')));
      // es-ES y en-US ya están en la ficha: solo en el desplegable cerrado.
      expect(find.text('es-ES').hitTestable(), findsNothing);
      expect(find.text('fr-FR').hitTestable(), findsWidgets);
    });

    testWidgets(
        'App Store: copiar de otro idioma escribe los valores como ediciones',
        (tester) async {
      final h = await _open(tester);
      await add(tester, Store.apple, 'fr-FR', copyFrom: 'es-ES');

      final d = h.store.data.listingDrafts['a1']!;
      expect(d.newLocales, {(Store.apple, 'fr-FR'): 'es-ES'});
      expect(d.edits[_key('fr-FR', ListingField.appleName)],
          const DraftValue(base: '', value: 'Orbit'));
      expect(d.edits[_key('fr-FR', ListingField.appleDescription)],
          const DraftValue(base: '', value: _desc));
      // Lo copiado se ve y se puede editar.
      expect(
          tester
              .widget<TextField>(
                  _input(Store.apple, 'fr-FR', ListingField.appleDescription))
              .controller!
              .text,
          _desc);
    });

    testWidgets(
        'CA-16: aplicar un idioma nuevo de App Store lo da de alta en la info y en la versión',
        (tester) async {
      final h = await _open(tester);
      await add(tester, Store.apple, 'fr-FR', copyFrom: 'es-ES');

      await _tap(tester, _apply);
      expect(_in(_confirmDialog, 'idioma fr-FR'), findsWidgets);
      await _confirm(tester);

      expect(h.sentLines, [
        'POST https://api.appstoreconnect.apple.com/v1/appInfoLocalizations',
        'POST https://api.appstoreconnect.apple.com/v1/appStoreVersionLocalizations',
      ]);
      expect(h.sent[0].body['data']['relationships']['appInfo']['data']['id'],
          'i1');
      expect(
          h.sent[1].body['data']['relationships']['appStoreVersion']['data']
              ['id'],
          'v1');
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });

    testWidgets('URL: un idioma nuevo sin URL avisa y se copian de otro idioma',
        (tester) async {
      final h = await _open(tester);
      // en-US no tiene URL: el idioma nuevo copiado de él tampoco.
      await add(tester, Store.apple, 'fr-FR', copyFrom: 'en-US');
      expect(find.textContaining('App Store la pide al enviar a revisión'),
          findsWidgets);

      await _tap(tester, find.byKey(const ValueKey('copy-urls')));
      expect(find.text('https://orbit.app/privacidad', findRichText: true),
          findsNothing);
      await _tap(tester, find.byKey(const ValueKey('copy-urls-confirm')));

      final d = h.store.data.listingDrafts['a1']!;
      DraftKey k(String loc, ListingField f) =>
          DraftKey(store: Store.apple, platform: 'IOS', locale: loc, field: f);
      for (final loc in ['fr-FR', 'en-US']) {
        expect(d.edits[k(loc, ListingField.applePrivacyPolicyUrl)]?.value,
            'https://orbit.app/privacidad');
        expect(d.edits[k(loc, ListingField.appleSupportUrl)]?.value,
            'https://orbit.app/soporte');
      }
      expect(d.edits.keys.where((x) => x.locale == 'es-ES'), isEmpty,
          reason: 'el idioma de origen no cambia');

      await _tap(tester, _apply);
      expect(_in(_confirmDialog, 'sin URL de privacidad'), findsNothing);
      await _confirm(tester);
      final create = h.sent.firstWhere((w) =>
          w.url.endsWith('/appInfoLocalizations') &&
          w.body['data']['attributes']['locale'] == 'fr-FR');
      expect(create.body['data']['attributes']['privacyPolicyUrl'],
          'https://orbit.app/privacidad');
      final createV = h.sent.firstWhere((w) =>
          w.url.endsWith('/appStoreVersionLocalizations') &&
          w.body['data']['attributes']['locale'] == 'fr-FR');
      expect(createV.body['data']['attributes']['supportUrl'],
          'https://orbit.app/soporte');
    });

    testWidgets('URL: aplicar un idioma nuevo sin URL lo avisa al confirmar',
        (tester) async {
      await _open(tester);
      await add(tester, Store.apple, 'fr-FR', copyFrom: 'en-US');
      await _tap(tester, _apply);
      expect(
          _in(_confirmDialog,
              'Idiomas nuevos de App Store sin URL de privacidad o de soporte: fr-FR'),
          findsOneWidget);
    });

    testWidgets(
        'Google: el idioma nuevo se aplica con PUT dentro de la edición',
        (tester) async {
      final h = await _open(tester);
      await add(tester, Store.google, 'fr-FR');
      for (final (f, v) in [
        (ListingField.googleTitle, 'Orbit FR'),
        (ListingField.googleShortDescription, 'Courte'),
        (ListingField.googleFullDescription, 'Complète'),
      ]) {
        await tester.enterText(_input(Store.google, 'fr-FR', f), v);
        await tester.pumpAndSettle();
      }
      await _tap(tester, _apply);
      await _confirm(tester);
      expect(h.sent.map((w) => w.method).toList(),
          ['POST', 'PUT', 'POST', 'POST']);
      expect(h.sent[1].url, endsWith('/listings/fr-FR'));
      expect(h.store.data.listingDrafts.containsKey('a1'), isFalse);
    });
  });

  group('Cabecera (T011-f)', () {
    testWidgets('«Editable» sigue a la versión, no a la información de la app',
        (tester) async {
      final infoOnly = _Harness(_MemoryStore(const LocalData(apps: [_app])))
        ..read = (_) => _snaps(_apple(versionEditable: false));
      await _open(tester, harness: infoOnly);
      final header = find.textContaining('Versión 1.4.2 ·');
      expect(header, findsOneWidget);
      expect(tester.widget<Text>(header).data, contains('Solo lectura'));
      expect(tester.widget<Text>(header).data, isNot(contains('Editable')));
    });

    testWidgets('con versión editable y sin info editable pone Editable',
        (tester) async {
      final versionOnly = _Harness(_MemoryStore(const LocalData(apps: [_app])))
        ..read = (_) => _snaps(_apple(infoEditable: false));
      await _open(tester, harness: versionOnly);
      final header = find.textContaining('Versión 1.4.3 ·');
      expect(tester.widget<Text>(header).data, contains('Editable'));
    });
  });

  group('Historial de textos', () {
    testWidgets('una entrada `texts` se ve con idioma, campo, antes y después',
        (tester) async {
      final entry = HistoryEntry(
        date: DateTime(2026, 12, 3, 10),
        appId: 'a1',
        productKey: 'texts',
        productName: 'Orbit Notes · Textos',
        store: Store.apple,
        changed: 1,
        failed: 1,
        kind: 'texts',
        details: const [
          {
            'store': 'apple',
            'locale': 'es-ES',
            'field': 'appleName',
            'before': 'Orbit',
            'after': 'Orbit Pro',
            'ok': true,
            'message': '',
          },
          {
            'store': 'apple',
            'locale': 'es-ES',
            'field': 'appleDescription',
            'before': 'a',
            'after': 'b',
            'ok': false,
            'message': '(409) Apple says no',
          },
        ],
      );
      final h =
          _Harness(_MemoryStore(_withDraft(ListingDraft(), history: [entry])));
      tester.view.physicalSize = const Size(1400, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_scope(
          h,
          MaterialApp(
            theme: storeTheme(Brightness.light),
            localizationsDelegates: deskLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('es'),
            home: const Scaffold(body: HistoryPage()),
          )));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Orbit Notes · Textos'));
      await tester.pumpAndSettle();
      expect(find.text('es-ES · Nombre'), findsOneWidget);
      expect(find.text('Orbit → Orbit Pro'), findsOneWidget);
      expect(find.text('(409) Apple says no'), findsOneWidget);
    });
  });

  group('Historial: resultado desconocido', () {
    for (final (code, text) in [
      ('es', 'Resultado desconocido'),
      ('en', 'Unknown outcome'),
    ]) {
      testWidgets('T012-08: un cambio con `outcome: unknown` se ve así ($code)',
          (tester) async {
        final entry = HistoryEntry(
          date: DateTime(2026, 12, 3, 10),
          appId: 'a1',
          productKey: 'texts',
          productName: 'Orbit Notes · Textos',
          store: Store.google,
          changed: 0,
          failed: 0,
          kind: 'texts',
          details: const [
            {
              'store': 'google',
              'locale': 'es-ES',
              'field': 'googleTitle',
              'before': 'Orbit Google',
              'after': 'Orbit G2',
              'ok': null,
              'outcome': 'unknown',
              'message': '',
            },
            {
              'store': 'google',
              'locale': 'es-ES',
              'field': 'googleShortDescription',
              'before': 'Corta',
              'after': 'Otra',
              'ok': false,
              'message': 'rechazado',
            },
          ],
        );
        final h = _Harness(
            _MemoryStore(_withDraft(ListingDraft(), history: [entry])));
        tester.view.physicalSize = const Size(1400, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_scope(
            h,
            MaterialApp(
              theme: storeTheme(Brightness.light),
              localizationsDelegates: deskLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: Locale(code),
              home: const Scaffold(body: HistoryPage()),
            )));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Orbit Notes · Textos'));
        await tester.pumpAndSettle();
        // Solo el desconocido lo dice; el fallido sigue siendo un error.
        expect(find.text(text), findsOneWidget);
        final unknownTile =
            find.ancestor(of: find.text(text), matching: find.byType(ListTile));
        expect(
            find.descendant(
                of: unknownTile, matching: find.byIcon(Icons.error)),
            findsNothing);
        expect(
            find.descendant(
                of: unknownTile, matching: find.byIcon(Icons.help_outline)),
            findsOneWidget);
        final failedTile = find.ancestor(
            of: find.text('rechazado'), matching: find.byType(ListTile));
        expect(
            find.descendant(of: failedTile, matching: find.byIcon(Icons.error)),
            findsOneWidget);
      });
    }
  });

  group('Historial: resumen con resultado desconocido', () {
    for (final (code, text) in [
      ('es', 'resultado desconocido'),
      ('en', 'unknown outcome'),
    ]) {
      testWidgets('T012-R2-02: el resumen cerrado lo dice ($code)',
          (tester) async {
        HistoryEntry entry(String name, List<Map<String, dynamic>> details) =>
            HistoryEntry(
              date: DateTime(2026, 12, 3, 10),
              appId: 'a1',
              productKey: 'texts',
              productName: name,
              store: Store.google,
              changed: 0,
              failed: 0,
              kind: 'texts',
              details: details,
            );
        Map<String, dynamic> d(Map<String, dynamic> extra) => {
              'store': 'google',
              'locale': 'es-ES',
              'field': 'googleTitle',
              'before': 'a',
              'after': 'b',
              ...extra,
            };
        final h = _Harness(_MemoryStore(_withDraft(ListingDraft(), history: [
          entry('Con duda', [
            d({'ok': true}),
            d({'ok': null, 'outcome': 'unknown'}),
          ]),
          entry('Sin duda', [
            d({'ok': true}),
            d({'ok': false, 'message': 'rechazado'}),
          ]),
        ])));
        tester.view.physicalSize = const Size(1400, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_scope(
            h,
            MaterialApp(
              theme: storeTheme(Brightness.light),
              localizationsDelegates: deskLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: Locale(code),
              home: const Scaffold(body: HistoryPage()),
            )));
        await tester.pumpAndSettle();
        // Sin expandir nada: solo el resumen de la entrada con duda lo dice.
        final withDoubt = find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').endsWith(' · $text'));
        expect(withDoubt, findsOneWidget);
        expect(
            find.descendant(
                of: find.ancestor(
                    of: find.text('Con duda'),
                    matching: find.byType(ExpansionTile)),
                matching: withDoubt),
            findsOneWidget);
        expect(
            find.byWidgetPredicate(
                (w) => w is Text && (w.data ?? '').contains(text)),
            findsOneWidget);
      });
    }
  });

  group('puros', () {
    test('nextVersionString sube el último componente', () {
      expect(nextVersionString('1.4.2'), '1.4.3');
      expect(nextVersionString('1.9'), '1.10');
      expect(nextVersionString('2'), '3');
      expect(nextVersionString('1.0.9'), '1.0.10');
      // Sin número al final no se inventa nada.
      expect(nextVersionString('1.0-beta'), '');
      expect(nextVersionString(''), '');
    });

    test(
        'pruneUnchanged quita lo que ya iguala a la tienda y conserva el resto',
        () {
      final apple = _apple(name: 'Orbit Pro');
      final google = _google();
      final d = ListingDraft()
          .withEdit(_key('es-ES', ListingField.appleName), 'Orbit', 'Orbit Pro')
          .withEdit(_key('es-ES', ListingField.appleSubtitle), 'Notas', 'Otro')
          // Otra plataforma: no se compara con esta lectura.
          .withEdit(_key('es-ES', ListingField.appleName, platform: 'MAC_OS'),
              'Orbit', 'Orbit Pro')
          // Idioma nuevo: no existe en la tienda.
          .withNewLocale(Store.apple, 'fr-FR', null)
          .withEdit(_key('fr-FR', ListingField.appleName), '', 'Orbit FR')
          .withEdit(
              _gkey('es-ES', ListingField.googleTitle), 'x', 'Orbit Google')
          .withEdit(_gkey('es-ES', ListingField.googleShortDescription),
              'Corta', 'Otra');
      final out = pruneUnchanged(d, apple: apple, google: google);
      expect(out.edits.keys.toSet(), {
        _key('es-ES', ListingField.appleSubtitle),
        _key('es-ES', ListingField.appleName, platform: 'MAC_OS'),
        _key('fr-FR', ListingField.appleName),
        _gkey('es-ES', ListingField.googleShortDescription),
      });
      expect(out.newLocales, d.newLocales);
    });

    test('pruneUnchanged sin lectura de una tienda no toca sus ediciones', () {
      final d = ListingDraft().withEdit(
          _gkey('es-ES', ListingField.googleTitle), 'x', 'Orbit Google');
      expect(pruneUnchanged(d, apple: _apple()).edits, d.edits);
    });

    group('planCovers', () {
      final k = _key('fr-FR', ListingField.appleDescription);
      final kName = _key('es-ES', ListingField.appleName);
      ListingStep createLoc(String versionId, {Map<String, String>? attrs}) =>
          ListingStep(
              store: Store.apple,
              kind: ListingStepKind.createVersionLoc,
              request: AscClient.createVersionLocRequest(
                  versionId, 'fr-FR', attrs ?? {'description': 'Bonjour'}),
              changes: [ListingChange(key: k, after: 'Bonjour')]);
      ListingStep patch(String id, Map<String, String> attrs,
              List<ListingChange> changes) =>
          ListingStep(
              store: Store.apple,
              kind: ListingStepKind.patchVersionLoc,
              request: AscClient.patchVersionLocRequest(id, attrs),
              changes: changes);
      ListingChange chg(DraftKey key, String after) =>
          ListingChange(key: key, before: 'x', after: after);
      final desc = _key('es-ES', ListingField.appleDescription);

      test('el mismo plan se cubre', () {
        final p = ListingPlan(steps: [createLoc('V1')]);
        expect(planCovers(p, ListingPlan(steps: [createLoc('V1')])), isTrue);
      });

      test('T012-01: mismos cambios pero otra versión de destino no se cubre',
          () {
        final confirmed = ListingPlan(steps: [createLoc('V1')]);
        final next = ListingPlan(steps: [createLoc('V2')]);
        expect(
            confirmed.steps.single.request.url, next.steps.single.request.url);
        expect(planCovers(confirmed, next), isFalse);
      });

      test('T012-01: otro valor de un atributo con el mismo cambio no se cubre',
          () {
        final confirmed = ListingPlan(steps: [createLoc('V1')]);
        final next = ListingPlan(steps: [
          createLoc('V1', attrs: {'description': 'Otro texto'})
        ]);
        expect(planCovers(confirmed, next), isFalse);
      });

      test('T012-01: un atributo que no estaba en lo confirmado no se cubre',
          () {
        final confirmed = ListingPlan(steps: [createLoc('V1')]);
        final next = ListingPlan(steps: [
          createLoc('V1', attrs: {'description': 'Bonjour', 'keywords': 'a'})
        ]);
        expect(planCovers(confirmed, next), isFalse);
      });

      test('un plan menor (menos campos en un paso) sí se cubre', () {
        final confirmed = ListingPlan(steps: [
          patch('L1', {
            'description': 'D',
            'whatsNew': 'N'
          }, [
            chg(desc, 'D'),
            chg(_key('es-ES', ListingField.appleWhatsNew), 'N')
          ])
        ]);
        final next = ListingPlan(steps: [
          patch('L1', {'description': 'D'}, [chg(desc, 'D')])
        ]);
        expect(planCovers(confirmed, next), isTrue);
      });

      test('un plan menor (menos pasos) sí se cubre; uno vacío también', () {
        final a = patch('L1', {'description': 'D'}, [chg(desc, 'D')]);
        final b = ListingStep(
            store: Store.apple,
            kind: ListingStepKind.patchInfoLoc,
            request: AscClient.patchInfoLocRequest('I1', {'name': 'N'}),
            changes: [chg(kName, 'N')]);
        final confirmed = ListingPlan(steps: [a, b]);
        expect(planCovers(confirmed, ListingPlan(steps: [b])), isTrue);
        expect(planCovers(confirmed, ListingPlan(steps: const [])), isTrue);
      });

      test('otra URL no se cubre aunque los cambios coincidan', () {
        final confirmed = ListingPlan(steps: [
          patch('L1', {'description': 'D'}, [chg(desc, 'D')])
        ]);
        final next = ListingPlan(steps: [
          patch('L2', {'description': 'D'}, [chg(desc, 'D')])
        ]);
        expect(planCovers(confirmed, next), isFalse);
      });

      test('otra URL con el mismo cuerpo (Google, otra edición) no se cubre',
          () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        ListingStep g(String edit) => ListingStep(
            store: Store.google,
            kind: ListingStepKind.patchListing,
            request: PlayClient.patchListingRequest(
                'com.example.orbit', edit, 'es-ES', {'title': 'T'}),
            changes: [ListingChange(key: gk, before: 'x', after: 'T')]);
        expect(
            planCovers(
                ListingPlan(steps: [g('e1')]), ListingPlan(steps: [g('e1')])),
            isTrue);
        expect(
            planCovers(
                ListingPlan(steps: [g('e1')]), ListingPlan(steps: [g('e2')])),
            isFalse);
      });

      test('un cambio que no estaba en el paso confirmado no se cubre', () {
        final confirmed = ListingPlan(steps: [
          patch('L1', {'description': 'D'}, [chg(desc, 'D')])
        ]);
        final next = ListingPlan(steps: [
          patch('L1', {'description': 'D2'}, [chg(desc, 'D2')])
        ]);
        expect(planCovers(confirmed, next), isFalse);
      });

      test('T012-R2-01a: Google, mismos cambios y otro valor en el cuerpo', () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        ListingStep g(String title) => ListingStep(
            store: Store.google,
            kind: ListingStepKind.patchListing,
            request: PlayClient.patchListingRequest(
                'com.example.orbit', 'e1', 'es-ES', {'title': title}),
            changes: [ListingChange(key: gk, before: 'x', after: 'T')]);
        expect(
            planCovers(
                ListingPlan(steps: [g('T')]), ListingPlan(steps: [g('T')])),
            isTrue);
        expect(
            planCovers(
                ListingPlan(steps: [g('T')]), ListingPlan(steps: [g('Otro')])),
            isFalse);
      });

      test('T012-R2-01b: Google, un campo de más en el cuerpo', () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        final gs = _gkey('es-ES', ListingField.googleShortDescription);
        final chgs = [
          ListingChange(key: gk, before: 'x', after: 'T'),
          ListingChange(key: gs, before: 'x', after: 'S'),
        ];
        ListingStep g(Map<String, String> attrs) => ListingStep(
            store: Store.google,
            kind: ListingStepKind.patchListing,
            request: PlayClient.patchListingRequest(
                'com.example.orbit', 'e1', 'es-ES', attrs),
            changes: chgs);
        // Mismos cambios (ya con los dos): solo el cuerpo trae algo nuevo.
        expect(
            planCovers(
                ListingPlan(steps: [
                  g({'title': 'T'})
                ]),
                ListingPlan(steps: [
                  g({'title': 'T', 'shortDescription': 'S'})
                ])),
            isFalse);
        expect(
            planCovers(
                ListingPlan(steps: [
                  g({'title': 'T', 'shortDescription': 'S'})
                ]),
                ListingPlan(steps: [
                  g({'title': 'T'})
                ])),
            isTrue);
      });

      test('T012-R2-01c: un cambio de más con un cuerpo que sí se cubre', () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        ListingStep g(String before) => ListingStep(
            store: Store.google,
            kind: ListingStepKind.patchListing,
            request: PlayClient.patchListingRequest(
                'com.example.orbit', 'e1', 'es-ES', {'title': 'T'}),
            changes: [ListingChange(key: gk, before: before, after: 'T')]);
        // Cuerpo idéntico; solo el «antes» del cambio difiere.
        expect(
            planCovers(
                ListingPlan(steps: [g('x')]), ListingPlan(steps: [g('x')])),
            isTrue);
        expect(
            planCovers(
                ListingPlan(steps: [g('x')]), ListingPlan(steps: [g('y')])),
            isFalse);
      });

      test('T012-R2-01d: crear versión con otro versionString', () {
        ListingStep v(String version) => ListingStep(
            store: Store.apple,
            kind: ListingStepKind.createVersion,
            request: AscClient.createVersionRequest('111', 'IOS', version));
        expect(
            planCovers(ListingPlan(steps: [v('1.4.3')]),
                ListingPlan(steps: [v('1.4.3')])),
            isTrue);
        expect(
            planCovers(ListingPlan(steps: [v('1.4.3')]),
                ListingPlan(steps: [v('1.4.4')])),
            isFalse);
      });

      test('un paso nuevo no se cubre', () {
        final a = patch('L1', {'description': 'D'}, [chg(desc, 'D')]);
        final b = patch('L2', {'whatsNew': 'N'},
            [chg(_key('es-ES', ListingField.appleWhatsNew), 'N')]);
        expect(planCovers(ListingPlan(steps: [a]), ListingPlan(steps: [a, b])),
            isFalse);
      });
    });

    test('lista de idiomas de Google (verificada 2026-12-03)', () {
      for (final c in ['sq', 'es-419', 'ms-MY', 'fa-AE', 'fa-AF', 'fa-IR']) {
        expect(kGoogleListingLocales, contains(c), reason: c);
      }
      expect(kGoogleListingLocales, isNot(contains('zu')));
      expect(kGoogleListingLocales, contains('iw-IL'));
      expect(
          kGoogleListingLocales.toSet().length, kGoogleListingLocales.length);
    });

    group('textsHistory', () {
      final l = lookupAppLocalizations(const Locale('es'));
      ListingStep step(
              Store store, ListingStepKind kind, String url, DraftKey k) =>
          ListingStep(
              store: store,
              kind: kind,
              request: WriteRequest('PATCH', url, const {}),
              changes: [ListingChange(key: k, before: 'a', after: 'b')]);
      final kInfo = _key('de-DE', ListingField.appleName);
      final kVer = _key('en-US', ListingField.appleDescription);

      test(
          'T012-02: un paso omitido de App Store lleva su motivo, no el error de otro',
          () {
        final r = ListingApplyResult(perStep: [
          ListingStepResult(
              step:
                  step(Store.apple, ListingStepKind.patchInfoLoc, 'u1', kInfo),
              outcome: ListingStepOutcome.skipped,
              reason: 'noEditableInfo'),
          ListingStepResult(
              step: step(
                  Store.apple, ListingStepKind.patchVersionLoc, 'u2', kVer),
              outcome: ListingStepOutcome.failed,
              error: ApiException(409, 'description invalid')),
        ]);
        final d = textsHistory(l, _app, r, DateTime(2026)).single.details;
        expect(d.firstWhere((x) => x['locale'] == 'de-DE')['message'],
            listingReasonText(l, 'noEditableInfo'));
        expect(d.firstWhere((x) => x['locale'] == 'en-US')['message'],
            '(409) description invalid');
      });

      test('en Google un fallo descarta toda la edición: mismo mensaje', () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        final gs = _gkey('es-ES', ListingField.googleShortDescription);
        final r = ListingApplyResult(perStep: [
          ListingStepResult(
              step: step(Store.google, ListingStepKind.patchListing, 'g1', gk),
              outcome: ListingStepOutcome.skipped,
              reason: 'editDiscarded'),
          ListingStepResult(
              step: step(Store.google, ListingStepKind.commit, 'g2', gs),
              outcome: ListingStepOutcome.failed,
              error: ApiException(400, 'CHANGES_ALREADY_IN_REVIEW')),
        ]);
        final d = textsHistory(l, _app, r, DateTime(2026)).single.details;
        expect(d.map((x) => x['message']),
            everyElement(contains('CHANGES_ALREADY_IN_REVIEW')));
      });

      test('los conflictos no se guardan en el historial', () {
        final r = ListingApplyResult(perStep: [
          ListingStepResult(
              step: step(
                  Store.apple, ListingStepKind.patchVersionLoc, 'u2', kVer),
              outcome: ListingStepOutcome.conflict),
        ]);
        expect(textsHistory(l, _app, r, DateTime(2026)), isEmpty);
        final mixed = ListingApplyResult(perStep: [
          ListingStepResult(
              step: step(
                  Store.apple, ListingStepKind.patchVersionLoc, 'u2', kVer),
              outcome: ListingStepOutcome.conflict),
          ListingStepResult(
              step:
                  step(Store.apple, ListingStepKind.patchInfoLoc, 'u1', kInfo),
              outcome: ListingStepOutcome.ok),
        ]);
        final d = textsHistory(l, _app, mixed, DateTime(2026)).single.details;
        expect(d.map((x) => x['locale']), ['de-DE']);
      });

      test('T012-08: commit de Google con resultado desconocido se marca así',
          () {
        final gk = _gkey('es-ES', ListingField.googleTitle);
        final gs = _gkey('es-ES', ListingField.googleShortDescription);
        // Como los deja applyListingChanges: lo previo se marca omitido con el
        // mismo motivo y el commit (sin cambios) falla.
        final r = ListingApplyResult(perStep: [
          ListingStepResult(
              step: step(Store.google, ListingStepKind.patchListing, 'g1', gk),
              outcome: ListingStepOutcome.skipped,
              reason: 'commitOutcomeUnknown'),
          ListingStepResult(
              step: step(Store.google, ListingStepKind.patchListing, 'g3', gs),
              outcome: ListingStepOutcome.skipped,
              reason: 'commitOutcomeUnknown'),
          ListingStepResult(
              step: ListingStep(
                  store: Store.google,
                  kind: ListingStepKind.commit,
                  request: const WriteRequest('POST', 'g2', {})),
              outcome: ListingStepOutcome.failed,
              reason: 'commitOutcomeUnknown',
              error: ApiException(503, 'Service Unavailable')),
        ]);
        final e = textsHistory(l, _app, r, DateTime(2026)).single;
        for (final d in e.details) {
          expect(d['ok'], isNull);
          expect(d['outcome'], 'unknown');
        }
        expect(e.details, hasLength(2));
        // Ni aplicado ni fallido: no se sabe.
        expect((e.changed, e.failed), (0, 0));
      });
    });

    const tokens = [
      'noAppleApp',
      'noAppleReading',
      'noGoogleApp',
      'noGoogleReading',
      'unknownLocale',
      'noLocalizationId',
      'platformMismatch: IOS',
      'locked: version',
      'locked: appInfo',
      'newLocaleIncomplete: appleName, appleDescription',
      'newLocaleNoTarget',
      'overLimit: 31/30',
      'missingRequired: googleTitle',
      'unresolvedPlaceholder',
      'createVersionFailed',
      'rereadFailed: boom',
      'noEditableInfo',
      'targetChanged',
      'storeChanged',
      'localeInfoNotCreated',
      'googleEditFailed',
      'editDiscarded',
      'commitOutcomeUnknown',
    ];
    for (final code in ['es', 'en']) {
      test('todos los motivos de omisión se traducen ($code)', () {
        final l = lookupAppLocalizations(Locale(code));
        for (final t in tokens) {
          final text = listingReasonText(l, t);
          final name = t.split(':').first;
          expect(text, isNot(contains(name)), reason: t);
          expect(text.trim(), isNotEmpty, reason: t);
        }
        // El mensaje de la tienda en un motivo se conserva tal cual.
        expect(listingReasonText(l, 'rereadFailed: boom'), contains('boom'));
        // Un motivo desconocido no se traga.
        expect(listingReasonText(l, 'algoNuevo'), 'algoNuevo');
      });
    }
  });
}
