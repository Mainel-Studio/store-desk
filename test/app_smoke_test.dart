import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/providers.dart';

/// Registro local en memoria: sin disco y sin path_provider.
class _MemoryStore extends LocalStore {
  LocalData data = const LocalData();
  int saves = 0;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async {
    data = d;
    saves++;
  }
}

/// Sin claves: no toca el llavero.
class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

const _emptyApps = 'Sin apps todavía. Conecta App Store Connect o Google '
    'Play en «Cuentas» y recupera tus apps.';

void main() {
  testWidgets('arranca sin claves, navega las cuatro pantallas y crea una app',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        credentialsProvider.overrideWith(_NoCredentials.new),
      ],
      child: const StoreDeskApp(),
    ));
    await tester.pumpAndSettle();

    // Sin claves, el icono de Cuentas lleva el aviso.
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);

    // Cada pestaña muestra su pantalla; las demás quedan fuera de escena
    // (IndexedStack), así que el finder por defecto no las ve.
    const screens = {
      'Cuentas': 'App Store Connect',
      'Historial': 'Historial de cambios',
      'Ajustes': 'Usar los tipos de cambio de cada tienda',
      'Apps': _emptyApps,
    };
    expect(find.text(_emptyApps), findsOneWidget);
    for (final MapEntry(key: label, value: marker) in screens.entries) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'pantalla $label');
      expect(find.text(marker), findsOneWidget, reason: 'pantalla $label');
      for (final other in screens.values.where((m) => m != marker)) {
        expect(find.text(other), findsNothing,
            reason: '$other no debería verse en $label');
      }
    }

    await tester.tap(find.byTooltip('Nueva app'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva app'), findsWidgets);
    await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'), 'Juego de prueba');
    await tester.enterText(find.widgetWithText(TextField, 'Package de Android'),
        'com.ejemplo.juego');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(store.saves, greaterThan(0));
    expect(store.data.apps, hasLength(1));
    expect(store.data.apps.single.name, 'Juego de prueba');
    expect(store.data.apps.single.googlePackage, 'com.ejemplo.juego');
  });
}
