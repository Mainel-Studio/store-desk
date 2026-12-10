import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Registro local en memoria: sin disco y sin path_provider.
class _MemoryStore extends LocalStore {
  _MemoryStore([this.data = const LocalData()]);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

/// Sin claves: no toca el llavero.
class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

Map<String, dynamic> _arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _placeholders(String message) => {
      for (final m in RegExp(r'\{([A-Za-z_]\w*)[},]').allMatches(message))
        m.group(1)!
    };

void main() {
  test('language decodes legacy settings and survives unrelated updates', () {
    expect(LocalData.fromJson({}).language, AppLanguage.system);
    expect(LocalData.fromJson({'language': 'fr'}).language, AppLanguage.system);
    for (final language in AppLanguage.values) {
      final changed = LocalData(language: language)
          .withSelection('app', 'product')
          .copyWith(useStoreFx: false);
      final restored = LocalData.fromJson(changed.toJson());
      expect(restored.language, language);
      expect(restored.lastAppId, 'app');
    }
  });

  test('English and Spanish have the same keys and placeholders', () {
    final es = _arb('es');
    final en = _arb('en');
    final keys = {
      for (final k in es.keys)
        if (!k.startsWith('@')) k
    };
    expect({
      for (final k in en.keys)
        if (!k.startsWith('@')) k
    }, keys);
    for (final key in keys) {
      final esText = es[key] as String;
      final enText = en[key] as String;
      expect(enText.trim(), isNotEmpty, reason: key);
      // Plural and select branches may use different words, so only the
      // declared placeholders must match.
      final declared =
          ((es['@$key'] as Map?)?['placeholders'] as Map?)?.keys.toSet() ??
              <String>{};
      expect(_placeholders(enText).intersection(declared), declared,
          reason: '$key: English drops a placeholder');
      expect(_placeholders(esText).intersection(declared), declared,
          reason: '$key: Spanish drops a placeholder');
    }
  });

  testWidgets('every country has an English name', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Localizations(
      locale: const Locale('en'),
      delegates: deskLocalizationsDelegates,
      child: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    ));
    for (final c in kCountries) {
      final name = countryName(context, c.iso2);
      expect(name, isNot(c.iso2), reason: c.iso2);
    }
    expect(countryName(context, 'ES'), 'Spain');
    expect(regionName(context, 'Europa'), 'Europe');
  });

  test('money follows the UI language', () {
    final es = lookupAppLocalizations(const Locale('es'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(money(es, 1234.5, 'EUR'), '1.234,50 EUR');
    expect(money(en, 1234.5, 'EUR'), '1,234.50 EUR');
    expect(money(en, 1500, 'ARS'), '1,500 ARS');
    expect(money(en, 0.99, 'USD'), '0.99 USD');
  });

  test('pricing pending summary agrees in number', () {
    final es = lookupAppLocalizations(const Locale('es'));
    expect(es.pricingPendingSummary(1, 'Pro', 'App Store'),
        '1 territorio de Pro en App Store');
    expect(es.pricingPendingSummary(3, 'Pro', 'App Store'),
        '3 territorios de Pro en App Store');
    expect(
        lookupAppLocalizations(const Locale('en'))
            .pricingPendingSummary(3, 'Pro', 'Google Play'),
        '3 regions of Pro on Google Play');
  });

  group('app language', () {
    Future<_MemoryStore> start(WidgetTester tester,
        {LocalData data = const LocalData()}) async {
      tester.view.physicalSize = const Size(1024, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = _MemoryStore(data);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          credentialsProvider.overrideWith(_NoCredentials.new),
        ],
        child: const StoreDeskApp(),
      ));
      await tester.pumpAndSettle();
      return store;
    }

    for (final (system, expected) in [
      (const Locale('es', 'ES'), 'Ajustes'),
      (const Locale('en', 'GB'), 'Settings'),
      // A language the app does not ship falls back to English.
      (const Locale('fr', 'FR'), 'Settings'),
    ]) {
      testWidgets('System follows macOS in $system', (tester) async {
        tester.platformDispatcher.localesTestValue = [system];
        addTearDown(() =>
            tester.platformDispatcher.localesTestValue = const [Locale('es')]);
        await start(tester);
        expect(find.text(expected), findsOneWidget);
      });
    }

    testWidgets('an explicit choice wins over macOS', (tester) async {
      await start(tester, data: const LocalData(language: AppLanguage.en));
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('All apps'), findsOneWidget);
    });

    testWidgets('choosing English in Settings applies at once and persists',
        (tester) async {
      final store = await start(tester);
      await tester.tap(find.text('Ajustes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-section-general')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<AppLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();

      expect(store.data.language, AppLanguage.en);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text("Use each store's exchange rates"), findsOneWidget);
      expect(find.text('Ajustes'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await start(tester, data: store.data);
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('a message on screen follows a language change',
        (tester) async {
      final store = await start(tester);
      tester.view.physicalSize = const Size(1024, 1400);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-section-general')));
      await tester.pumpAndSettle();
      // Portapapeles simulado: el test no toca el del sistema.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.ensureVisible(find.text('Copiar copia de seguridad'));
      await tester.tap(find.text('Copiar copia de seguridad'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Copia de seguridad copiada'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButton<AppLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<AppLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(store.data.language, AppLanguage.en);
      await tester.ensureVisible(find.text('Copy backup'));
      expect(find.textContaining('Copia de seguridad copiada'), findsNothing);
      expect(find.textContaining('Backup copied'), findsOneWidget);
    });
  });
}
