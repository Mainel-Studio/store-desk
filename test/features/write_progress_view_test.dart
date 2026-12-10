import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk/src/design_system/store_theme.dart';
import 'package:store_desk/src/design_system/write_progress_view.dart';
import 'package:store_desk/src/features/versions/screenshots_panel.dart'
    show shotProgressLine;
import 'package:store_desk/src/l10n.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Barra de avance real de los envíos: spec gestion-de-versiones, fase 5c.

/// Reloj fijo: el tiempo transcurrido lo decide el test.
class _FixedClock extends Stopwatch {
  _FixedClock(this.value);
  Duration value;
  @override
  Duration get elapsed => value;
}

void main() {
  Widget host(Widget child) => MaterialApp(
        theme: storeTheme(Brightness.light),
        localizationsDelegates: deskLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: Scaffold(body: child),
      );

  testWidgets('muestra %, imágenes, lote, qué se envía y tiempos',
      (tester) async {
    final progress = ValueNotifier<WriteProgress?>(null);
    final clock = _FixedClock(const Duration(seconds: 1));
    late AppLocalizations l;
    await tester.pumpWidget(host(Builder(builder: (context) {
      l = context.l10n;
      return WriteProgressView(
        progress: progress,
        title: l.shotsSendingTitle,
        units: l.writeProgressImages,
        detail: (p) => shotProgressLine(l, p, null),
        clock: clock,
      );
    })));

    // Antes del primer aviso: barra sin valor (leyendo), sin estimación.
    final bar = find.byKey(const Key('write-progress-bar'));
    expect(tester.widget<LinearProgressIndicator>(bar).value, isNull);
    expect(find.textContaining('Calculando'), findsOneWidget);

    clock.value = const Duration(seconds: 30);
    progress.value = const WriteProgress(
      done: 10,
      total: 40,
      store: Store.google,
      locale: 'es-ES',
      target: 'phoneScreenshots',
      batch: 3,
      batches: 12,
    );
    await tester.pump();
    expect(tester.widget<LinearProgressIndicator>(bar).value, 0.25);
    expect(find.text('25 %'), findsOneWidget);
    expect(find.text('10 de 40 imágenes'), findsOneWidget);
    expect(find.text('Lote 3 de 12'), findsOneWidget);
    expect(find.text('Google Play · es-ES · Teléfono'), findsOneWidget);
    expect(find.text('Transcurrido: 0:30 · Quedan unos 1:30'), findsOneWidget);

    progress.value = const WriteProgress(done: 40, total: 40);
    await tester.pump();
    expect(find.text('100 %'), findsOneWidget);
    expect(find.textContaining('Quedan unos 0:00'), findsOneWidget);
  });

  testWidgets('el diálogo se abre mientras dura el envío y se cierra solo',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(host(Builder(builder: (context) {
      ctx = context;
      return const SizedBox();
    })));
    final l = ctx.l10n;
    WriteProgressFn? report;
    final gate = Completer<void>();
    final run = runWithWriteProgress(ctx,
        title: l.shotsSendingTitle,
        units: l.writeProgressImages, work: (r) async {
      report = r;
      await gate.future;
      return 7;
    });
    await tester.pump();
    expect(find.text('Enviando las capturas'), findsOneWidget);
    report!(const WriteProgress(done: 1, total: 4));
    await tester.pump();
    expect(find.text('1 de 4 imágenes'), findsOneWidget);
    gate.complete();
    expect(await run, 7);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('write-progress')), findsNothing);
  });

  test('formato de duraciones', () {
    expect(formatProgressDuration(const Duration(seconds: 5)), '0:05');
    expect(
        formatProgressDuration(const Duration(minutes: 2, seconds: 3)), '2:03');
    expect(formatProgressDuration(const Duration(hours: 1, minutes: 2)),
        '1:02:00');
  });
}
