import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/accounts/admob_card.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Tarjeta de AdMob en Ajustes → Cuentas (spec admob-ciclo2, CA9, CA11, CA6,
// CA13). Todo sustituido: sin llavero, sin navegador y sin red.

const _creds = AdMobCredentials(
    clientId: 'cid',
    clientSecret: 'sec',
    refreshToken: 'rt-secret',
    publisherId: 'pub-42');

class _FakeVault implements AdMobVault {
  _FakeVault([this.stored]);

  AdMobCredentials? stored;

  @override
  Future<void> save(AdMobCredentials c) async => stored = c;

  @override
  Future<void> remove() async => stored = null;
}

/// Las credenciales de la app, con la de AdMob del vaso de prueba.
class _VaultCredentials extends CredentialsNotifier {
  _VaultCredentials(this.vault);

  final _FakeVault vault;

  @override
  Future<Credentials> build() async => Credentials(admob: vault.stored);
}

Future<void> _pump(
  WidgetTester tester, {
  required _FakeVault vault,
  Future<AdMobCredentials> Function()? link,
  Future<Object?> Function(AdMobCredentials)? sync,
}) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      credentialsProvider.overrideWith(() => _VaultCredentials(vault)),
      admobOnMacProvider.overrideWithValue(true),
      admobVaultProvider.overrideWithValue(vault),
      admobLastSyncProvider.overrideWith((ref) async => null),
      admobLinkProvider.overrideWithValue(link ?? () async => _creds),
      admobSyncProvider.overrideWithValue(sync ?? (c) async => null),
    ],
    child: MaterialApp(
      theme: storeTheme(Brightness.light),
      locale: const Locale('es'),
      localizationsDelegates: deskLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: AdMobCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'sin cuenta enlazada, «Enlazar AdMob» guarda la credencial y '
      'muestra el id de editor, sin mostrar el token', (tester) async {
    final vault = _FakeVault();
    await _pump(tester, vault: vault);
    expect(find.text('Enlazar AdMob'), findsOneWidget);

    await tester.tap(find.text('Enlazar AdMob'));
    await tester.pumpAndSettle();

    expect(vault.stored?.refreshToken, 'rt-secret');
    expect(find.textContaining('pub-42'), findsOneWidget);
    expect(find.textContaining('rt-secret'), findsNothing);
    expect(find.text('Desenlazar'), findsOneWidget);
  });

  testWidgets(
      'desenlazar pide confirmación y, si se confirma, borra la '
      'credencial; cancelar no cambia nada', (tester) async {
    final vault = _FakeVault(_creds);
    await _pump(tester, vault: vault);

    await tester.tap(find.text('Desenlazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(vault.stored, isNotNull);

    await tester.tap(find.text('Desenlazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Desenlazar'));
    await tester.pumpAndSettle();
    expect(vault.stored, isNull);
    expect(find.text('Enlazar AdMob'), findsOneWidget);
  });

  testWidgets(
      'con la credencial revocada, «Actualizar» muestra «Vuelve a '
      'enlazar AdMob» y la cuenta sigue enlazada', (tester) async {
    final vault = _FakeVault(_creds);
    await _pump(tester,
        vault: vault,
        sync: (c) async =>
            ApiException.coded(400, const CoreText(CoreCode.adMobRelink)));

    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Vuelve a enlazar AdMob'), findsOneWidget);
    expect(vault.stored, isNotNull);
  });
}
