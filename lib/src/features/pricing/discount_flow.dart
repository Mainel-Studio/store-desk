import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../providers.dart';
import '../../l10n.dart';
import '../../design_system/write_progress_view.dart';
import 'discount_dialog.dart';

// El envío de descuentos: crear, retirar, confirmar y enseñar el resultado.

/// Resultado de una operación de descuento: una línea por tienda y, si falló
/// guardar o borrar el registro local de Apple o apuntar el historial, el aviso.
class DiscountOutcome {
  final List<DiscountSendResult> results;
  final CoreText? recordError;

  /// Fallo al apuntar el historial (las tiendas ya habían respondido).
  final String? historyError;
  const DiscountOutcome(this.results, {this.recordError, this.historyError});

  DiscountOutcome withHistoryError(String error) =>
      DiscountOutcome(results, recordError: recordError, historyError: error);
}

/// Único punto que llama a `applyDiscountCreate`.
Future<DiscountOutcome> sendDiscountCreate(
  AppLocalizations l,
  WidgetRef ref,
  DiscountCreatePlan plan,
  Map<Store, DiscountTarget> targets,
  String? googlePackage, {
  WriteProgressFn? onProgress,
}) async {
  final notifier = ref.read(localDataProvider.notifier);
  final asc = ref.read(ascClientProvider);
  final play = ref.read(playClientProvider);
  final now = ref.read(discountClockProvider);
  final apple = targets[Store.apple];
  final google = targets[Store.google];
  final googleUpsert = plan.plans[Store.google]?.writes.first.request;
  Future<void> checkGoogle(
      PlayClient client, DiscountTarget target, String pkg) async {
    final List<GoogleOffer> offers;
    try {
      offers = await client.listOffers(pkg, target.product);
    } catch (e) {
      throw ApiException(0, l.googleOffersCheckFailed(errorText(l, e)));
    }
    if (googleDiscountOffersChanged(
      product: target.product,
      data: target.data!,
      offers: offers,
      plannedOfferId: plan.googleOfferId,
      now: now(),
    )) {
      throw ApiException(0, l.googleOffersChanged);
    }
  }

  final o = await applyDiscountCreate(
      plan,
      {
        if (asc != null && apple != null)
          Store.apple: (request) => asc.send(request,
              beforeWrite: () =>
                  asc.ensureIapScheduleUnchanged(apple.product, apple.data!)),
        if (play != null && google != null && googlePackage != null)
          Store.google: (request) => play.send(request,
              beforeWrite: identical(request, googleUpsert)
                  ? () => checkGoogle(play, google, googlePackage)
                  : null),
      },
      record: notifier.addAppleDiscount,
      onProgress: onProgress);
  return DiscountOutcome(o.results, recordError: o.recordErrorText);
}

/// Único punto que llama a `applyDiscountRemove`.
Future<DiscountOutcome> sendDiscountRemove(WidgetRef ref, WritePlan plan,
    Discount d, StoreProduct product, ProductPricingData reviewed,
    {WriteProgressFn? onProgress}) async {
  final notifier = ref.read(localDataProvider.notifier);
  final asc = ref.read(ascClientProvider);
  final play = ref.read(playClientProvider);
  final o = await applyDiscountRemove({
    plan.store: plan
  }, {
    if (asc != null)
      Store.apple: (request) => asc.send(request,
          beforeWrite: () => asc.ensureIapScheduleUnchanged(product, reviewed)),
    if (play != null) Store.google: play.send,
  },
      appleRecord: d.appleRecord,
      forget: notifier.forgetAppleDiscount,
      onProgress: onProgress);
  return DiscountOutcome(o.results, recordError: o.recordErrorText);
}

/// Aplicar un descuento (crearlo o retirarlo) con el flujo único de la capa
/// de aplicación: [read] da el plan revisado (null si ya no vale), [confirm]
/// pregunta, [read] se repite justo antes de enviar y solo entonces [send]
/// escribe en las tiendas. Después se apunta una entrada por tienda en el
/// historial; si guardar falla, el fallo vuelve dentro del resultado
/// (`historyError`), porque las tiendas ya respondieron.
///
/// Devuelve null si no se envió nada.
Future<DiscountOutcome?> runDiscountFlow<P extends Object>(
  BuildContext context,
  WidgetRef ref, {
  required P? Function() read,
  required Future<bool> Function(P plan) confirm,
  required String progressTitle,
  required Future<DiscountOutcome> Function(P plan, WriteProgressFn report)
      send,
  required LinkedApp app,
  required Map<Store, StoreProduct> products,
  required String action,
  required int? percent,
  required String? startDay,
  required String? endDay,
  String? offerId,
  VoidCallback? onSending,
}) async {
  final l = context.l10n;
  // Lo que el historial necesita se toma antes de escribir en las tiendas.
  final notifier = ref.read(localDataProvider.notifier);
  final clock = ref.read(discountClockProvider);
  final flow = ApplyFlow<P?, DiscountOutcome>(
    read: () async => read(),
    canApply: (plan) => plan != null,
    covers: (_, fresh) => fresh != null,
    send: (plan, report) => send(plan!, report),
    history: (_, outcome) => [
      for (final r in outcome.results)
        if (products[r.store] case final p?)
          discountHistoryEntry(
            app: app,
            product: p,
            action: action,
            percent: percent,
            startDay: startDay,
            endDay: endDay,
            result: r,
            offerId: offerId,
            now: clock(),
          ),
    ],
    saveHistory: notifier.addHistory,
    saveDraft: (_, __) async {},
  );
  final outcome = await flow.run(
    reading: (work) => work(),
    confirm: (plan) => confirm(plan!),
    sending: (_, work) {
      onSending?.call();
      return runWithWriteProgress(context,
          title: progressTitle,
          units: l.writeProgressRequests,
          detail: (p) => p.store?.label,
          work: work);
    },
  );
  return switch (outcome) {
    ApplySent(:final result, :final historyError) => historyError == null
        ? result
        : result.withHistoryError(l.historySaveError('$historyError')),
    _ => null,
  };
}

// -------------------------------------------------------- Diálogos comunes

/// Confirmación previa a una escritura: lista de lo que va a pasar.
Future<bool> confirmChanges(
  BuildContext context, {
  required String title,
  required List<String> lines,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final l in lines)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(l)),
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return ok == true;
}

/// Resultado por tienda, con el mensaje de la tienda tal cual si falló.
Future<void> showDiscountOutcome(
    BuildContext context, String title, DiscountOutcome outcome) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in outcome.results)
                    ListTile(
                      dense: true,
                      leading: Icon(
                          r.ok ? Icons.check_circle_outline : Icons.error,
                          color: r.ok ? null : cs.error),
                      title: Text(r.ok
                          ? context.l10n
                              .outcomeDone(r.store.label, r.sent, r.total)
                          : context.l10n
                              .outcomeError(r.store.label, r.sent, r.total)),
                      subtitle: r.errorText == null
                          ? null
                          : SelectableText(coreText(context.l10n, r.errorText!),
                              style: TextStyle(color: cs.error)),
                    ),
                  if (outcome.recordError != null)
                    ListTile(
                      dense: true,
                      leading:
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                      title: Text(context.l10n.localRecordWarning),
                      subtitle: SelectableText(
                          coreText(context.l10n, outcome.recordError!)),
                    ),
                  if (outcome.historyError != null)
                    ListTile(
                      dense: true,
                      leading:
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                      title: Text(context.l10n.historyWarning),
                      subtitle: SelectableText(outcome.historyError!),
                    ),
                ]),
          ),
        ),
        actions: [
          FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.close)),
        ],
      );
    },
  );
}

// ------------------------------------------------------------ Objetivos

/// Un producto de una tienda candidato a recibir el descuento.
class DiscountTarget {
  final StoreProduct product;
  final ProductPricingData? data;
  final List<GoogleOffer> offers;
  final List<Discount> existing;

  /// Motivo por el que no se puede usar; null si sí.
  final String? unavailable;
  const DiscountTarget({
    required this.product,
    this.data,
    this.offers = const [],
    this.existing = const [],
    this.unavailable,
  });
  bool get usable => data != null && unavailable == null;
  Store get store => product.store;
}

Future<DiscountTarget> loadDiscountTarget(
    AppLocalizations l, WidgetRef ref, LinkedApp app, StoreProduct p) async {
  try {
    final prepared = await prepareDiscountTarget(
      reader: PricingReader(
        asc: p.store == Store.apple ? ref.read(ascClientProvider) : null,
        play: p.store == Store.google ? ref.read(playClientProvider) : null,
      ),
      app: app,
      product: p,
      records: () =>
          ref.read(localDataProvider).valueOrNull?.appleDiscounts ?? const [],
      now: () => ref.read(discountClockProvider)(),
    );
    final reason = prepared.blockReason;
    return DiscountTarget(
      product: p,
      data: prepared.data,
      offers: prepared.offers,
      existing: prepared.existing,
      unavailable: reason == null ? null : coreText(l, reason),
    );
  } on MissingCredentials {
    return DiscountTarget(
      product: p,
      unavailable: p.store == Store.apple
          ? l.missingAppleKey
          : l.missingGoogleServiceAccount,
    );
  } catch (e) {
    return DiscountTarget(
        product: p,
        unavailable: l.storeReadError(p.store.label, errorText(l, e)));
  }
}
