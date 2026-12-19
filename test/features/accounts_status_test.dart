import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/desk_review_pieces.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/accounts_page.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/features/accounts/mcp_server.dart'
    show mcpSupportedProvider;
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/fake_store.dart';

// Ajustes › Cuentas (rediseño de pantallas, fase 8): la cabecera de cada
// cuenta lleva una píldora con su estado, sacado de lo que la app ya sabe.
// Ninguna comprobación nueva contra las tiendas.

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _Creds extends CredentialsNotifier {
  _Creds(this.value);
  final Credentials value;
  @override
  Future<Credentials> build() async => value;
}

class _Vault implements AdMobVault {
  @override
  Future<void> save(AdMobCredentials c) async {}
  @override
  Future<void> remove() async {}
}

const _admob = AdMobCredentials(
    clientId: 'cid',
    clientSecret: 'sec',
    refreshToken: 'rt',
    publisherId: 'pub-42');

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late TestKeys keys;
  setUpAll(() async => keys = await TestKeys.generate());

  Future<void> open(
    WidgetTester tester, {
    bool apple = true,
    bool google = true,
    bool admob = false,
    bool admobFailed = false,
    Map<Store, Object> syncErrors = const {},
    Size size = const Size(1280, 1400),
    bool mobile = false,
  }) async {
    if (mobile) {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
    }
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final googleCreds = GoogleCredentials(
        'svc@example.invalid', keys.rsaPem, 'https://oauth2.test/token');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(_MemoryStore(const LocalData())),
        credentialsProvider.overrideWith(() => _Creds(Credentials(
              apple: apple ? AppleCredentials('issuer', 'KEY', 'pem') : null,
              google: google ? googleCreds : null,
              admob: admob ? _admob : null,
            ))),
        ascClientProvider.overrideWithValue(null),
        playClientProvider.overrideWithValue(
            PlayClient(googleCreds, httpClient: MockClient((r) async {
          if (r.url.host == 'oauth2.test') {
            return _json({'access_token': 'tok', 'expires_in': 3600});
          }
          return _json({
            'error': {'code': 403, 'message': 'denied'}
          }, 403);
        }))),
        admobVaultProvider.overrideWithValue(_Vault()),
        admobOnMacProvider.overrideWithValue(true),
        admobLastSyncProvider.overrideWith((ref) async => null),
        admobSyncFailedProvider.overrideWith(() => ValueState(admobFailed)),
        metricsSyncErrorProvider.overrideWith(() => ValueState(syncErrors)),
        mcpSupportedProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        theme: storeTheme(Brightness.light),
        locale: const Locale('es'),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AccountsPage()),
      ),
    ));
    await tester.pumpAndSettle();
  }

  DeskStatusPill header(WidgetTester tester, String title) {
    final row = find.ancestor(
        of: find.text(title), matching: find.byType(AccountHeaderRow));
    return tester.widget<DeskStatusPill>(
        find.descendant(of: row, matching: find.byType(DeskStatusPill)));
  }

  testWidgets('conectada, sin conectar y AdMob', (tester) async {
    await open(tester, google: false, admob: true);
    expect(header(tester, 'App Store Connect').label, 'Conectada');
    expect(header(tester, 'App Store Connect').state, DeskCellState.same);
    expect(header(tester, 'Google Play Console').label, 'Sin conectar');
    expect(header(tester, 'Google Play Console').state, DeskCellState.absent);
    expect(header(tester, 'AdMob').label, 'Conectada');
  });

  testWidgets('AdMob cuya última lectura falló: con error', (tester) async {
    await open(tester, admob: true, admobFailed: true);
    expect(header(tester, 'AdMob').label, 'Con error');
    expect(header(tester, 'AdMob').state, DeskCellState.problem);
  });

  testWidgets('los informes que no se pudieron descargar avisan',
      (tester) async {
    await open(tester, syncErrors: {Store.apple: Exception('401')});
    expect(
        header(tester, 'App Store Connect').label, 'Conectada, con un aviso');
    expect(header(tester, 'App Store Connect').state, DeskCellState.missing);
    expect(header(tester, 'Google Play Console').label, 'Conectada');
  });

  testWidgets('el acceso a informes sin permiso avisa en la cabecera',
      (tester) async {
    await open(tester);
    expect(header(tester, 'Google Play Console').label, 'Conectada');
    await tester.enterText(
        find.byKey(const ValueKey('reports-bucket')), 'pubsite_prod_rev_42');
    await tester.tap(find.descendant(
        of: find.ancestor(
            of: find.byKey(const ValueKey('reports-bucket')),
            matching: find.byType(Wrap)),
        matching: find.byType(OutlinedButton)));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.textContaining('no tiene permiso para leer informes'),
        findsOneWidget);
    expect(
        header(tester, 'Google Play Console').label, 'Conectada, con un aviso');
    expect(header(tester, 'App Store Connect').label, 'Conectada');
  });

  testWidgets('a 390 px en iPhone sin desbordes', (tester) async {
    await open(tester, admob: true, size: const Size(390, 1400), mobile: true);
    expect(header(tester, 'App Store Connect').label, 'Conectada');
    expect(tester.takeException(), isNull);
  });
}
