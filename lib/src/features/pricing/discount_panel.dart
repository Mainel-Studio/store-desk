import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/discount_engine.dart';
import '../../data/google/play_client.dart';
import '../../data/local/local_store.dart';
import '../../domain/discount_service.dart';
import '../../domain/models.dart';
import '../../domain/pricing_service.dart';
import '../../providers.dart';
import 'discount_dialog.dart';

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
          throw StateError('Falta la cuenta de servicio de Google Play.');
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
          product: _p,
          data: reviewed,
          discount: d,
          googlePackage: widget.app.googlePackage);
    } catch (e) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('No se puede retirar el descuento'),
          content: SelectableText('$e'),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cerrar'))
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final what = d.store == Store.apple
        ? 'Vuelven al precio normal ${d.appleRecord?.discountedPointByIso3.length ?? 0} territorios.'
        : 'Se desactiva la oferta ${d.googleOffer?.offerId ?? ''}.';
    final ok = await confirmChanges(context,
        title: '¿Retirar el descuento en ${d.store.label}?',
        lines: [
          'Producto: ${productLabel(_p)} (${_p.productId}) de ${widget.app.name}.',
          if (d.percent != null) 'Descuento: ${d.percent} %.',
          'Periodo: ${formatPeriod(d.startLabel, d.endLabel)} ($kDiscountTimeZoneLabel).',
          what,
        ],
        confirmLabel: 'Retirar');
    if (!ok || !mounted) return;
    var outcome = await withProgress(context, 'Retirando el descuento…',
        () => sendDiscountRemove(ref, plan, d, _p, reviewed));
    // Nunca lanza: un fallo del historial viaja dentro del resultado.
    outcome = await recordDiscountHistory(ref,
        app: widget.app,
        products: {d.store: _p},
        action: 'remove',
        percent: d.percent,
        startDay: d.startLabel,
        endDay: d.endLabel,
        outcome: outcome,
        offerId: d.googleOffer?.offerId);
    if (!mounted) return;
    await showDiscountOutcome(context, 'Resultado de retirar', outcome);
    if (mounted) await widget.onChanged();
  }

  Future<void> _forget(Discount d) async {
    final r = d.appleRecord;
    if (r == null) return;
    final ok = await confirmChanges(context,
        title: '¿Olvidar este registro?',
        lines: [
          'Store Desk guardó este descuento (${formatPeriod(d.startLabel, d.endLabel)}), pero ya no está en App Store Connect.',
          'Solo se borra el registro local; no se envía nada a la tienda.',
        ],
        confirmLabel: 'Olvidar');
    if (!ok || !mounted) return;
    try {
      await ref.read(localDataProvider.notifier).forgetAppleDiscount(r);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo olvidar el registro: $e')));
      return;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final local = ref.watch(localDataProvider).valueOrNull;
    final ds = local == null || _loading || _error != null
        ? const <Discount>[]
        : _discounts(local);
    final reason = _loading
        ? 'Cargando descuentos…'
        : _error != null
            ? 'No se pueden crear descuentos sin leer los existentes.'
            : storeBlockReason(_p, ds);
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 4, 24, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              IconButton(
                tooltip: _open ? 'Ocultar descuentos' : 'Mostrar descuentos',
                icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
                onPressed: () => setState(() => _open = !_open),
              ),
              Text('Descuentos', style: theme.textTheme.titleSmall),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              FilledButton.tonalIcon(
                onPressed: reason == null ? () => _new(ds) : null,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo descuento'),
              ),
            ]),
        if (reason != null && !_loading)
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
                      'No se pudieron cargar los descuentos de ${_p.store.label}: $_error',
                      style: TextStyle(color: cs.error)),
                ),
                TextButton(
                    onPressed: _loadOffers, child: const Text('Reintentar')),
              ]),
            )
          else if (!_loading && ds.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
              child: Text('Este producto no tiene descuentos.',
                  style: theme.textTheme.bodySmall),
            ),
          for (final d in ds)
            _DiscountLine(
              discount: d,
              onRemove: () => _remove(d),
              onForget: () => _forget(d),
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
  final VoidCallback onRemove;
  final VoidCallback onForget;

  static String _status(DiscountStatus s) => switch (s) {
        DiscountStatus.scheduled => 'Programado',
        DiscountStatus.active => 'Activo',
        DiscountStatus.ended => 'Terminado',
        DiscountStatus.draft => 'Borrador',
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
            label: Text(_status(d.status)),
            backgroundColor: bg,
            visualDensity: VisualDensity.compact,
          ),
          Text(d.percent == null ? '—' : '−${d.percent} %',
              style: theme.textTheme.titleSmall),
          Text(
              '${formatPeriod(d.startLabel, d.endLabel)} · $kDiscountTimeZoneLabel'),
          Text(d.store.label),
          Text(
              d.source == DiscountSource.storeDesk
                  ? 'Store Desk'
                  : 'creado en la consola',
              style: theme.textTheme.bodySmall),
          if (d.removable)
            OutlinedButton(onPressed: onRemove, child: const Text('Retirar'))
          else if (d.notRemovableReason != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Tooltip(
                message: d.notRemovableReason!,
                child: Text(d.notRemovableReason!,
                    style: theme.textTheme.bodySmall),
              ),
            ),
          if (d.stale && d.appleRecord != null)
            TextButton(onPressed: onForget, child: const Text('Olvidar')),
        ],
      ),
    );
  }
}
