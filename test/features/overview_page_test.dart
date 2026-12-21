import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/app.dart';
import 'package:store_desk/src/data/local/local_store.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/features/overview/overview_page.dart';
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk/src/features/overview/overview_provider.dart';
import 'package:store_desk/src/providers.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Página Resumen: primera y por defecto, estados de cada tarjeta, actualizar
// a mano y acceso a Cuentas (CA-1, CA-2, CA-4..CA-7, CA-10, CA-13).

class _MemoryStore extends LocalStore {
  _MemoryStore(this.data);
  LocalData data;
  @override
  Future<LocalData> load() async => data;
  @override
  Future<void> save(LocalData d) async => data = d;
}

class _NoCredentials extends CredentialsNotifier {
  @override
  Future<Credentials> build() async => const Credentials();
}

final _now = DateTime(2026, 12, 3, 10, 30);
var _clock = _now;

const _app = LinkedApp(
    id: 'a', name: 'Orbit', appleAppId: '1', googlePackage: 'com.orbit');

StoreOverview _store(
  Store s, {
  bool linked = true,
  Metric<bool> published = const Value(true),
  Metric<int> downloads = const Value(1234),
  Metric<Revenue> revenue = const Value(Revenue(usd: 456.78, unconverted: {})),
  Metric<Rating> rating = const Value(Rating(average: 4.6, count: 321)),
  DateTime? dataUntil,
}) =>
    StoreOverview(
      store: s,
      linked: linked,
      published: published,
      downloads: downloads,
      revenue: revenue,
      rating: rating,
      dataUntil: dataUntil ?? DateTime.utc(2026, 12, 1),
    );

AppOverview _shot({StoreOverview? apple, StoreOverview? google}) => AppOverview(
      appId: 'a',
      apple: apple ?? _store(Store.apple),
      google: google ?? _store(Store.google),
      refreshedAt: _now.subtract(const Duration(minutes: 5)),
    );

/// Refresco que espera a que la prueba lo complete.
class _Refresher {
  int calls = 0;
  Completer<AppOverview>? pending;
  Future<AppOverview> call({
    required LinkedApp app,
    required LocalData data,
    required AscClient? asc,
    required PlayClient? play,
    required DateTime now,
    AppOverview? previous,
  }) {
    calls++;
    return (pending = Completer<AppOverview>()).future;
  }
}

late _Refresher _refresher;

Future<void> _open(WidgetTester tester, LocalData data,
    {Size size = const Size(1280, 860)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _refresher = _Refresher();
  _clock = _now;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(_MemoryStore(data)),
      credentialsProvider.overrideWith(_NoCredentials.new),
      overviewRefresherProvider.overrideWithValue(_refresher.call),
      overviewClockProvider.overrideWithValue(() => _clock),
      productsProvider.overrideWith((ref) async => const ProductsResult([])),
    ],
    child: const StoreDeskApp(),
  ));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

LocalData _data(AppOverview? shot) => LocalData(
      apps: const [_app],
      lastAppId: 'a',
      overviews: {if (shot != null) 'a': shot},
    );

/// Pulsa Tab hasta que el foco cae en el botón con [label]; luego Enter.
Future<void> _tabTo(WidgetTester tester, String label) async {
  for (var i = 0; i < 60; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ctx = FocusManager.instance.primaryFocus?.context;
    ButtonStyleButton? button;
    ctx?.visitAncestorElements((e) {
      if (e.widget is ButtonStyleButton) {
        button = e.widget as ButtonStyleButton;
        return false;
      }
      return true;
    });
    if (button != null &&
        find
            .descendant(of: find.byWidget(button!), matching: find.text(label))
            .evaluate()
            .isNotEmpty) {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      return;
    }
  }
  fail('El foco nunca llegó a «$label»');
}

void main() {
  testWidgets('CA-1: Resumen es la primera entrada y la que se abre',
      (tester) async {
    await _open(tester, _data(_shot()));
    final nav = tester.widget<SideNav>(find.byType(SideNav));
    expect(nav.items.map((i) => i.label).take(3),
        ['Resumen', 'Precios', 'Textos']);
    expect(nav.selectedIndex, 0);
    expect(find.text('Descargas (30 días)'), findsNWidgets(2));
  });

  testWidgets('CA-2: la foto se ve sin red, con fecha de datos y hora',
      (tester) async {
    await _open(tester, _data(_shot()));
    // La foto es de hace 5 minutos: no se pide nada.
    expect(_refresher.calls, 0);
    expect(find.text('1.234'), findsNWidgets(2));
    expect(find.text('456,78 USD'), findsNWidgets(2));
    // La media va escrita junto a las estrellas, con su número de
    // valoraciones.
    expect(find.text('4,6'), findsNWidgets(2));
    expect(find.text('321 valoraciones'), findsNWidgets(2));
    expect(find.text('Datos hasta el 1 dic'), findsNWidgets(2));
    expect(find.textContaining('Actualizado: 3 dic'), findsOneWidget);
    expect(find.text('Publicada'), findsNWidgets(2));
  });

  // Cierre F-G12: una foto leída del disco llega en UTC; la hora se ve en
  // la hora local (10:25 en la zona de la prueba, no 09:25 UTC en Madrid).
  testWidgets('CA-2: la hora de la foto se ve en hora local', (tester) async {
    if (DateTime(2026, 12, 3).timeZoneOffset == Duration.zero) {
      markTestSkipped('necesita una zona horaria distinta de UTC');
      return;
    }
    final local = _now.subtract(const Duration(minutes: 5));
    final s = _shot();
    await _open(
        tester,
        _data(AppOverview(
            appId: s.appId,
            apple: s.apple,
            google: s.google,
            refreshedAt: local.toUtc())));
    expect(find.text('Actualizado: 3 dic 10:25'), findsOneWidget);
  });

  testWidgets('sin foto: estado de carga hasta la primera respuesta',
      (tester) async {
    await _open(tester, _data(null));
    expect(find.text('Cargando el resumen…'), findsOneWidget);
    expect(_refresher.calls, 1);
    _refresher.pending!.complete(_shot());
    await tester.pump();
    await tester.pump();
    expect(find.text('Cargando el resumen…'), findsNothing);
    expect(find.text('1.234'), findsNWidgets(2));
  });

  testWidgets(
      'CA-4 y CA-5: una tienda no enlazada no tiene tarjeta; no publicada '
      'en gris', (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: const StoreOverview.notLinked(Store.apple),
          google: _store(Store.google,
              published: const Value(false),
              downloads: const Unavailable(UnavailableReason.notPublished),
              revenue: const Unavailable(UnavailableReason.notPublished),
              rating: const Unavailable(UnavailableReason.notPublished)),
        )));
    expect(find.text('No enlazada'), findsNothing);
    expect(
        find.descendant(
            of: find.byType(OverviewCards), matching: find.byIcon(Icons.apple)),
        findsNothing);
    expect(find.byIcon(Icons.shop), findsOneWidget);
    expect(find.text('No publicada'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));
  });

  testWidgets(
      'CA-6 y CA-7: falta un acceso: motivo y enlace a Cuentas con el '
      'teclado', (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              downloads: const Unavailable(UnavailableReason.missingVendor),
              revenue: const Unavailable(UnavailableReason.missingVendor)),
          google: _store(Store.google,
              downloads: const Unavailable(UnavailableReason.noPermission),
              revenue: const Unavailable(UnavailableReason.noPermission),
              rating: const Unavailable(UnavailableReason.noPermission)),
        )));
    expect(find.text('Falta el número de vendedor'), findsNWidgets(2));
    expect(find.text('Sin permiso para los informes'), findsNWidgets(3));
    // La puntuación de Apple y el estado se ven normal.
    expect(find.text('4,6'), findsOneWidget);
    expect(find.text('321 valoraciones'), findsOneWidget);
    expect(find.text('Publicada'), findsNWidgets(2));
    expect(find.text('Ajustes › Cuentas'), findsNWidgets(5));

    await _tabTo(tester, 'Ajustes › Cuentas');
    await tester.pumpAndSettle();
    expect(find.text('App Store Connect'), findsOneWidget);
  });

  testWidgets('CA-10: error de la tienda con el valor anterior marcado',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
          google: _store(Store.google,
              downloads: const Failed(
                  status: 500, message: 'Play: Backend error', stale: 77)),
        )));
    // La cifra antigua lleva su etiqueta «antiguo» al lado.
    expect(find.text('77'), findsOneWidget);
    expect(find.text('antiguo'), findsOneWidget);
    expect(find.text('Play: Backend error'), findsOneWidget);
    expect(find.text('1.234'), findsOneWidget);
  });

  testWidgets('sin valoraciones y moneda sin convertir', (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              rating: const Unavailable(UnavailableReason.noRatings),
              revenue:
                  const Value(Revenue(usd: 10, unconverted: {'XTS': 100}))),
        )));
    expect(find.text('Sin valoraciones'), findsOneWidget);
    expect(find.text('Sin convertir, falta el tipo de cambio: 100,00 XTS'),
        findsOneWidget);
  });

  testWidgets('CA-13: actualizar con el teclado muestra el progreso',
      (tester) async {
    await _open(tester, _data(_shot()));
    expect(_refresher.calls, 0);
    await _tabTo(tester, 'Actualizar');
    expect(_refresher.calls, 1);
    await tester.pump();
    expect(find.text('Actualizando…'), findsOneWidget);
    _refresher.pending!
        .complete(_shot(apple: _store(Store.apple, downloads: const Value(9))));
    await tester.pump();
    await tester.pump();
    expect(find.text('Actualizando…'), findsNothing);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('si el refresco falla, se dice y la foto sigue', (tester) async {
    await _open(tester, _data(_shot()));
    await tester.tap(find.text('Actualizar'));
    await tester.pump();
    _refresher.pending!.completeError(StateError('llavero'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No se pudo actualizar'), findsOneWidget);
    expect(find.text('1.234'), findsNWidgets(2));
  });

  testWidgets('puntuación: singular y sin número de valoraciones',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              rating: const Value(Rating(average: 5, count: 1))),
          google:
              _store(Store.google, rating: const Value(Rating(average: 3.8))),
        )));
    expect(find.text('1 valoración'), findsOneWidget);
    expect(find.text('5,0'), findsOneWidget);
    // Google sin número: solo la media, sin texto de valoraciones.
    expect(find.text('3,8'), findsOneWidget);
    expect(find.textContaining('valoraciones'), findsNothing);
  });

  testWidgets('lado a lado, separador, puntuación y fecha a la misma altura',
      (tester) async {
    // App Store con un aviso bajo los ingresos; Google con un error bajo la
    // puntuación: cada franja mide distinto en cada tarjeta.
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              revenue: const Value(Revenue(usd: 1, unconverted: {'XTS': 9}))),
          google: _store(Store.google,
              rating: const Failed(
                  status: 503,
                  message: 'Play: Backend error',
                  stale: Rating(average: 4.2))),
        )));
    for (final text in ['Puntuación', 'Datos hasta el 1 dic']) {
      final both = find.text(text);
      expect(both, findsNWidgets(2), reason: text);
      expect(tester.getTopLeft(both.at(0)).dy, tester.getTopLeft(both.at(1)).dy,
          reason: text);
    }
    final rules = find.descendant(
        of: find.byType(OverviewCards),
        matching: find.byWidgetPredicate((w) => w is Divider));
    expect(rules, findsNWidgets(2));
    expect(
        tester.getTopLeft(rules.at(0)).dy, tester.getTopLeft(rules.at(1)).dy);
  });

  testWidgets('lado a lado, se lee una tarjeta entera y luego la otra',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _data(_shot()));
    final order = <String>[];
    void walk(SemanticsNode n) {
      final kids =
          n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder);
      if (n.label.isNotEmpty) order.add(n.label);
      kids.forEach(walk);
    }

    walk(tester
        .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    int card(String store) {
      final i = order.indexWhere((o) => o.startsWith('$store\nPublicada'));
      expect(i, isNonNegative, reason: store);
      return i;
    }

    final apple = card('App Store'), google = card('Google Play');
    expect(apple, lessThan(google));
    // Entre la cabecera de App Store y la de Google: su puntuación y su
    // fecha. Después de Google: las de Google.
    expect(order.sublist(apple, google),
        containsAll([startsWith('Puntuación'), 'Datos hasta el 1 dic']));
    expect(order.sublist(google),
        containsAll([startsWith('Puntuación'), 'Datos hasta el 1 dic']));
    semantics.dispose();
  });

  testWidgets('ninguna tienda enlazada: un aviso en lugar de tarjetas',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
            apple: const StoreOverview.notLinked(Store.apple),
            google: const StoreOverview.notLinked(Store.google))));
    expect(find.byKey(const ValueKey('overview-no-store')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(OverviewCards), matching: find.byIcon(Icons.apple)),
        findsNothing);
    expect(
        find.descendant(
            of: find.byType(OverviewCards), matching: find.byIcon(Icons.shop)),
        findsNothing);
  });

  testWidgets('sin cuenta conectada: el motivo y el enlace a Cuentas',
      (tester) async {
    await _open(tester,
        _data(_shot(google: const StoreOverview.noAccount(Store.google))));
    expect(find.byIcon(Icons.shop), findsOneWidget);
    expect(find.text('Falta conectar la cuenta de esta tienda'), findsWidgets);
    expect(find.text('Ajustes › Cuentas'), findsWidgets);
  });

  testWidgets('sin cifras: el guion se lee', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(
        tester,
        _data(_shot(
            google: _store(Store.google,
                downloads: const Unavailable(UnavailableReason.notPublished),
                revenue: const Unavailable(UnavailableReason.notPublished),
                rating: const Unavailable(UnavailableReason.notPublished)))));
    final dashes = tester.widgetList<Text>(find.text('—')).toList();
    expect(dashes, hasLength(3));
    expect(dashes.map((t) => t.semanticsLabel), everyElement('No disponible'));
    // Y el lector de pantalla lo recibe dentro de la tarjeta.
    expect(
        find.bySemanticsLabel(
            RegExp('Descargas \\(30 días\\)\\nNo disponible')),
        findsWidgets);
    semantics.dispose();
  });

  testWidgets(
      'con periodo, una app sin publicar sin cifras lleva guion; '
      'una publicada, 0', (tester) async {
    const zero = PortfolioMetrics(
        downloads: 0, revenue: Revenue(usd: 0, unconverted: {}));
    await tester.pumpWidget(ProviderScope(
      overrides: [credentialsProvider.overrideWith(_NoCredentials.new)],
      child: MaterialApp(
        locale: const Locale('es'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: deskLocalizationsDelegates,
        theme: storeTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: OverviewCards(
              overview: _shot(
                  apple: _store(Store.apple),
                  google: _store(Store.google,
                      published: const Value(false),
                      downloads:
                          const Unavailable(UnavailableReason.notPublished),
                      revenue:
                          const Unavailable(UnavailableReason.notPublished))),
              portfolioMetrics: const {Store.apple: zero, Store.google: zero},
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    // Apple publicada: descargas 0 (los ingresos van como importe).
    expect(find.text('0'), findsOneWidget);
    // Google sin publicar: descargas e ingresos con guion.
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('tarjeta de 200 px: la puntuación no se sale', (tester) async {
    await tester.pumpWidget(ProviderScope(
      // Sin cuenta: la tarjeta consulta AdMob, y no debe tocar el disco.
      overrides: [credentialsProvider.overrideWith(_NoCredentials.new)],
      child: MaterialApp(
        locale: const Locale('es'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: deskLocalizationsDelegates,
        theme: storeTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: 200,
                child: OverviewCards(
                    overview: _shot(
                        apple: _store(Store.apple,
                            rating: const Value(
                                Rating(average: 4.6, count: 1321))))),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('1.321 valoraciones'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cifras largas en tarjetas estrechas no se desbordan',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              downloads: const Value(123456789),
              revenue: const Value(Revenue(usd: 98765432.1, unconverted: {}))),
        )),
        size: const Size(1000, 860));
    await tester.pump();
    expect(find.text('123.456.789'), findsOneWidget);
    expect(find.text('98.765.432,10 USD'), findsOneWidget);
    // Entera en una línea: la cifra se encoge para caber, nunca se parte ni
    // se recorta.
    for (final t in ['123.456.789', '98.765.432,10 USD']) {
      final text = tester.renderObject<RenderParagraph>(find.text(t));
      expect(text.size.width,
          greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
          reason: '$t no cabe entero');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ventana estrecha: las tarjetas se apilan', (tester) async {
    await _open(tester, _data(_shot()), size: const Size(900, 900));
    final apple = tester.getTopLeft(find.text('App Store').last);
    final google = tester.getTopLeft(find.text('Google Play').last);
    expect(google.dy, greaterThan(apple.dy));
  });

  testWidgets('CA-15: volver al Resumen con la foto ya antigua la renueva',
      (tester) async {
    await _open(tester, _data(_shot()));
    expect(_refresher.calls, 0);
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Precios')));
    await tester.pumpAndSettle();
    _clock = _now.add(const Duration(minutes: 56));
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Resumen')));
    await tester.pump();
    await tester.pump();
    expect(_refresher.calls, 1);
  });

  // Ronda 2 de T007.
  testWidgets('F1 volver desde Ajustes con la foto ya antigua la renueva',
      (tester) async {
    await _open(tester, _data(_shot()));
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    _clock = _now.add(const Duration(minutes: 56));
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Resumen')));
    await tester.pump();
    await tester.pump();
    expect(_refresher.calls, 1);
  });

  testWidgets('F1 guardar un acceso a informes vuelve a pedir las cifras',
      (tester) async {
    await _open(tester, _data(_shot()));
    expect(_refresher.calls, 0);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(SideNav)));
    await tester.runAsync(() => container
        .read(localDataProvider.notifier)
        .mutate((d) => d.withReportAccess(appleVendorNumber: '85')));
    await tester.pump();
    await tester.pump();
    expect(_refresher.calls, 1);
  });

  testWidgets('F2 el estado de publicación que falla enseña el mensaje',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
            apple: _store(Store.apple,
                published: const Failed(
                    status: 401, message: 'ASC: NOT_AUTHORIZED')))));
    expect(find.text('Estado desconocido'), findsOneWidget);
    expect(find.text('ASC: NOT_AUTHORIZED'), findsOneWidget);
  });

  testWidgets('F3 elegir otra app desde Precios abre su Resumen',
      (tester) async {
    const other = LinkedApp(id: 'b', name: 'Pixel', appleAppId: '2');
    await _open(
        tester,
        LocalData(
            apps: const [_app, other],
            lastAppId: 'a',
            overviews: {'a': _shot()}));
    await tester.tap(find.descendant(
        of: find.byType(SideNav), matching: find.text('Precios')));
    await tester.pumpAndSettle();
    expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 1);
    await tester.tap(find.byTooltip('Cambiar de app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pixel').last);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 0);
    expect(find.text('Cargando el resumen…'), findsOneWidget);
  });

  testWidgets('elegir la misma app desde Precios también abre su Resumen',
      (tester) async {
    await _open(
        tester,
        LocalData(
            apps: const [_app], lastAppId: 'a', overviews: {'a': _shot()}));
    // Dos veces: la primera fija la app elegida en la sesión (venía de
    // lastAppId); la segunda ya no cambia la app y solo la elección la lleva
    // al Resumen.
    for (var round = 0; round < 2; round++) {
      await tester.tap(find.descendant(
          of: find.byType(SideNav), matching: find.text('Precios')));
      await tester.pumpAndSettle();
      expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 1);
      await tester.tap(find.byTooltip('Cambiar de app'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_app.name).last);
      await tester.pumpAndSettle();
      expect(tester.widget<SideNav>(find.byType(SideNav)).selectedIndex, 0,
          reason: 'vuelta $round');
    }
  });

  testWidgets('F5 y F6: valor antiguo con su aviso; error sin valor previo',
      (tester) async {
    await _open(
        tester,
        _data(_shot(
          apple: _store(Store.apple,
              revenue: const Failed(
                  status: 500,
                  message: 'boom',
                  stale: Revenue(usd: 10, unconverted: {'XTS': 100}))),
          google: _store(Store.google,
              downloads: const Failed(status: 503, message: 'Play caída')),
        )));
    expect(find.text('10,00 USD'), findsOneWidget);
    expect(find.text('antiguo'), findsOneWidget);
    expect(find.text('Sin convertir, falta el tipo de cambio: 100,00 XTS'),
        findsOneWidget);
    expect(find.text('Play caída'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });
}
