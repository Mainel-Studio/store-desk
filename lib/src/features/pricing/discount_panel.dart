import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../local_repositories.dart';
import '../../providers.dart';
import 'discount_dialog.dart';
import '../../l10n.dart';

/// Descuentos de un producto: lista, «Nuevo descuento», retirar y olvidar.
class DiscountPanel extends ConsumerStatefulWidget {
  const DiscountPanel({
    super.key,
    required this.app,
    required this.product,
    required this.data,
    required this.onChanged,
  });
  final LinkedApp app;
  final StoreProduct product;
  final ProductPricingData data;

  /// Se llama tras una escritura para recargar precios y descuentos.
  final Future<void> Function() onChanged;

  @override
  ConsumerState<DiscountPanel> createState() => _DiscountPanelState();
}

class _DiscountPanelState extends ConsumerState<DiscountPanel> {
  List<GoogleOffer> _offers = const [];
  Object? _error;
  bool _loading = true;
  bool _open = true;

  StoreProduct get _p => widget.product;

  @override
  void initState() {
    super.initState();
    _loadOffers();
  }

  Future<void> _loadOffers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var offers = const <GoogleOffer>[];
      if (_p.store == Store.google) {
        final play = ref.read(playClientProvider);
        final pkg = widget.app.googlePackage;
        if (play == null || pkg == null || pkg.isEmpty) {
          throw const _MissingGoogleAccount();
        }
        offers = await play.listOffers(pkg, _p);
      }
      if (!mounted) return;
      setState(() {
        _offers = offers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<Discount> _discounts(LocalData local) => readDiscounts(
      product: _p,
      data: widget.data,
      records: local.appleDiscounts,
      offers: _offers,
      nowUtc: ref.read(discountClockProvider)().toUtc());

  Future<void> _new(List<Discount> ds) async {
    final changed = await showNewDiscountDialog(context,
        app: widget.app,
        current: DiscountTarget(
            product: _p, data: widget.data, offers: _offers, existing: ds));
    if (changed && mounted) await widget.onChanged();
  }

  Future<void> _remove(Discount d) async {
    final reviewed = widget.data;
    final WritePlan plan;
    try {
      plan = buildRemove(
          requests: kDiscountRequests,
          product: _p,
          data: reviewed,
          discount: d,
          googlePackage: widget.app.googlePackage);
    } catch (e) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.l10n.cannotRemoveDiscount),
          content: SelectableText(errorText(context.l10n, e)),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.l10n.close))
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final l = context.l10n;
    final what = d.store == Store.apple
        ? l.removeDiscountAppleWhat(
            d.appleRecord?.discountedPointByIso3.length ?? 0)
        : l.removeDiscountGoogleWhat(d.googleOffer?.offerId ?? '');
    final outcome = await runDiscountFlow<WritePlan>(
      context,
      ref,
      // El plan ya está construido con lo revisado; que la tienda no haya
      // cambiado lo comprueba el envío antes de escribir.
      read: () => plan,
      confirm: (_) async =>
          await confirmChanges(context,
              title: l.removeDiscountTitle(d.store.label),
              lines: [
                l.productOfApp(productLabel(_p), _p.productId, widget.app.name),
                if (d.percent != null) l.discountPercentLine('${d.percent}'),
                l.periodLine(formatPeriod(context, d.startLabel, d.endLabel),
                    l.pacificTimeZone),
                what,
              ],
              confirmLabel: l.withdraw) &&
          mounted,
      progressTitle: l.removingDiscount,
      send: (plan, report) =>
          sendDiscountRemove(ref, plan, d, _p, reviewed, onProgress: report),
      app: widget.app,
      products: {d.store: _p},
      action: 'remove',
      percent: d.percent,
      startDay: d.startLabel,
      endDay: d.endLabel,
      offerId: d.googleOffer?.offerId,
    );
    if (outcome == null || !mounted) return;
    await showDiscountOutcome(context, l.removeOutcome, outcome);
    if (mounted) await widget.onChanged();
  }

  Future<void> _forget(Discount d) async {
    final r = d.appleRecord;
    if (r == null) return;
    final l = context.l10n;
    final ok = await confirmChanges(context,
        title: l.forgetRecordTitle,
        lines: [
          l.forgetRecordBody(formatPeriod(context, d.startLabel, d.endLabel)),
          l.forgetRecordLocalOnly,
        ],
        confirmLabel: l.forget);
    if (!ok || !mounted) return;
    try {
      await ref.read(discountRecordsProvider).forget(r);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.forgetRecordError('$e'))));
      return;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final local = ref.watch(localDataProvider).value;
    final viewOnly = ref.watch(viewOnlyProvider);
    final ds = local == null || _loading || _error != null
        ? const <Discount>[]
        : _discounts(local);
    final reason = _loading
        ? context.l10n.loadingDiscounts
        : _error != null
            ? context.l10n.cannotCreateWithoutReading
            : storeBlockReason(context.l10n, _p, ds);
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              IconButton(
                tooltip: _open
                    ? context.l10n.hideDiscounts
                    : context.l10n.showDiscounts,
                icon: AnimatedRotation(
                    turns: _open ? .25 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: const Icon(Icons.chevron_right)),
                onPressed: () => setState(() => _open = !_open),
              ),
              Text(context.l10n.discounts, style: theme.textTheme.titleSmall),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              if (!viewOnly)
                FilledButton.tonalIcon(
                  onPressed: reason == null ? () => _new(ds) : null,
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.newDiscount),
                ),
            ]),
        if (reason != null && !_loading && !viewOnly)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
            child: Text(reason, style: theme.textTheme.bodySmall),
          ),
        if (_open) ...[
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(children: [
                Expanded(
                  child: SelectableText(
                      context.l10n.discountsLoadError(
                          _p.store.label,
                          _error is _MissingGoogleAccount
                              ? context.l10n.missingGoogleServiceAccount
                              : errorText(context.l10n, _error!)),
                      style: TextStyle(color: cs.error)),
                ),
                TextButton(
                    onPressed: _loadOffers, child: Text(context.l10n.retry)),
              ]),
            )
          else if (!_loading && ds.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
              child: Text(context.l10n.noDiscounts,
                  style: theme.textTheme.bodySmall),
            ),
          for (final d in ds)
            _DiscountLine(
              discount: d,
              onRemove: viewOnly ? null : () => _remove(d),
              onForget: viewOnly ? null : () => _forget(d),
            ),
        ],
      ]),
    );
  }
}

class _DiscountLine extends StatelessWidget {
  const _DiscountLine(
      {required this.discount, required this.onRemove, required this.onForget});
  final Discount discount;

  /// null en modo consulta: la fila solo se lee.
  final VoidCallback? onRemove;
  final VoidCallback? onForget;

  static String _status(AppLocalizations l, DiscountStatus s) => switch (s) {
        DiscountStatus.scheduled => l.statusScheduled,
        DiscountStatus.active => l.statusActive,
        DiscountStatus.ended => l.statusEnded,
        DiscountStatus.draft => l.statusDraft,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = discount;
    final bg = switch (d.status) {
      DiscountStatus.active => cs.primaryContainer,
      DiscountStatus.scheduled => cs.secondaryContainer,
      DiscountStatus.draft => cs.tertiaryContainer,
      DiscountStatus.ended => cs.surfaceContainerHighest,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 8, 6),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            label: Text(_status(context.l10n, d.status)),
            backgroundColor: bg,
            visualDensity: VisualDensity.compact,
          ),
          Text(d.percent == null ? '—' : '−${d.percent} %',
              style: theme.textTheme.titleSmall),
          Text(
              '${formatPeriod(context, d.startLabel, d.endLabel)} · ${context.l10n.pacificTimeZone}'),
          Text(d.store.label),
          Text(
              d.source == DiscountSource.storeDesk
                  ? 'Store Desk'
                  : context.l10n.createdInConsole,
              style: theme.textTheme.bodySmall),
          if (onRemove == null)
            const SizedBox.shrink()
          else if (d.removable)
            OutlinedButton(
                onPressed: onRemove, child: Text(context.l10n.withdraw))
          else if (d.notRemovable != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Tooltip(
                message: coreText(context.l10n, d.notRemovable!),
                child: Text(coreText(context.l10n, d.notRemovable!),
                    style: theme.textTheme.bodySmall),
              ),
            ),
          if (d.stale && d.appleRecord != null && onForget != null)
            TextButton(onPressed: onForget, child: Text(context.l10n.forget)),
        ],
      ),
    );
  }
}

/// No Google service account: shown translated, so it follows the language.
class _MissingGoogleAccount implements Exception {
  const _MissingGoogleAccount();
}
