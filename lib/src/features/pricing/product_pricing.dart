import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../design_system/write_progress_view.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import 'discount_panel.dart';
import '../../l10n.dart';
import '../settings/rate_tables_page.dart';
import 'pricing_products.dart';
import 'pricing_table.dart';

// Los precios de un producto: ajustes, tabla regional, Simular y Aplicar.

/// Territorios con precio propuesto distinto del actual, por producto
/// abierto en esta sesión (clave `appId|productKey`). Solo lo que ya se ha
/// calculado al abrirlo: la lista de productos lo enseña y nunca lee la
/// tienda para saberlo.
final pricingChangesProvider =
    NotifierProvider<ValueState<Map<String, int>>, Map<String, int>>(
        () => ValueState(const {}));

/// Filtros de la tabla de precios regionales.
enum _RegionFilter { all, changes, noRate, fallback }

class ProductPricing extends ConsumerStatefulWidget {
  const ProductPricing({super.key, required this.app, required this.product});
  final LinkedApp app;
  final StoreProduct product;
  @override
  ConsumerState<ProductPricing> createState() => _ProductPricingState();
}

class _ProductPricingState extends ConsumerState<ProductPricing> {
  ProductPricingData? _data;
  Object? _error;
  bool _loading = true;

  /// Avance de la carga del precio de la app: territorios leídos y total.
  (int, int)? _progress;
  late PricingSettings _settings = widget.app.settings;
  final _base = TextEditingController();
  final _minF = TextEditingController();
  final _maxF = TextEditingController();
  final _search = TextEditingController();
  final Set<String> _excluded = {};
  // Como antes con «Solo cambios», se empieza viendo lo que cambia.
  _RegionFilter _filter = _RegionFilter.changes;
  Timer? _saveTimer;

  StoreProduct get p => widget.product;

  @override
  void initState() {
    super.initState();
    _minF.text = _settings.minFactor.toStringAsFixed(2);
    _maxF.text = _settings.maxFactor.toStringAsFixed(2);
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _base.dispose();
    _minF.dispose();
    _maxF.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _progress = null;
    });
    final reader = ref.read(pricingReaderProvider(p.store));
    if (!reader.canRead(p.store)) {
      setState(() {
        _error = missingCredentials(p.store).text;
        _loading = false;
      });
      return;
    }
    try {
      final data =
          await reader.loadPricing(widget.app, p, onProgress: (done, total) {
        if (mounted) setState(() => _progress = (done, total));
      });
      if (!mounted) return;
      final base = resolveBaseUsd(widget.app, p, data);
      setState(() {
        _data = data;
        if (_base.text.isEmpty) {
          final twoDecimals = base.toStringAsFixed(2);
          _base.text = double.tryParse(twoDecimals) == base
              ? twoDecimals
              : base.toString();
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = storeIssue(p.store, e).text;
        _loading = false;
      });
    }
  }

  double get _baseUsd =>
      double.tryParse(_base.text.replaceAll(',', '.')) ?? 0.99;

  void _changed(PricingSettings s) {
    setState(() {
      _settings = s;
      _excluded.clear();
    });
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), () {
      final current = ref.read(selectedAppProvider);
      if (current == null || current.id != widget.app.id) return;
      // Si la app se separó mientras tanto, el producto ya no es suyo.
      final stillHere = p.store == Store.apple
          ? current.appleAppId != null
          : (current.googlePackage ?? '').isNotEmpty;
      if (!stillHere) return;
      // Una tabla borrada en Ajustes mientras tanto no se vuelve a guardar.
      final local = ref.read(localDataProvider).value;
      final table = _settings.rateTableId;
      final gone = table != null &&
          table != kBuiltInRateTableId &&
          local?.rateTable(table) == null;
      ref.read(appCatalogProvider).save(current.copyWith(
            settings: gone ? _settings.withRateTable(null) : _settings,
            basePrices: {...current.basePrices, p.key: _baseUsd},
          ));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return PricingLoading(progress: _progress);
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SelectableText(
                context.l10n.pricesLoadError(errorText(context.l10n, _error!)),
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: Text(context.l10n.retry)),
          ]),
        ),
      );
    }
    final local = ref.watch(localDataProvider).value;
    if (local == null || _data == null) return const SizedBox.shrink();

    final demo = ref.watch(demoModeProvider);
    final viewOnly = ref.watch(viewOnlyProvider);
    final rows = computeRows(
        product: p,
        data: _data!,
        settings: _settings,
        local: local,
        baseUsd: _baseUsd);
    final q = _search.text.trim().toLowerCase();
    final theme = Theme.of(context);
    final onFallback = rowsOnFallbackFx(rows, _data!, local,
        rateTableId: _settings.rateTableId);
    final fallback = {for (final r in onFallback) r.iso2};
    bool inFilter(PriceRow r, _RegionFilter f) => switch (f) {
          _RegionFilter.all => true,
          _RegionFilter.changes => r.changes,
          _RegionFilter.noRate => r.proposed == null,
          _RegionFilter.fallback => fallback.contains(r.iso2),
        };
    final counts = {
      for (final f in _RegionFilter.values)
        f: rows.where((r) => inFilter(r, f)).length,
    };
    final visible = rows.where((r) {
      if (!inFilter(r, _filter)) return false;
      if (q.isEmpty) return true;
      // Both names, so a search works whatever the UI language.
      return '${r.country} ${countryName(context, r.iso2)} ${r.iso2} ${r.iso3} '
              '${r.proposed?.currency ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();
    final selected =
        rows.where((r) => r.changes && !_excluded.contains(r.iso2)).toList();
    final l = context.l10n;
    _publishChanges(counts[_RegionFilter.changes]!);
    final productName = p.name.isEmpty ? p.productId : p.name;

    final controls = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(productName, style: theme.textTheme.headlineMedium),
              Text('${p.store.label} · ${kindLabel(l, p.kind)} · ${p.subtitle}',
                  style: theme.textTheme.bodySmall),
            ]),
          ),
          IconButton(
              tooltip: l.reloadPrices,
              onPressed: _load,
              icon: const Icon(Icons.refresh)),
        ]),
      ),
      // Todos los ajustes en una franja: los mismos controles de siempre.
      if (!viewOnly) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xl),
          child: Container(
            key: const ValueKey('pricing-settings'),
            padding: const EdgeInsets.symmetric(
                horizontal: DeskSpace.md, vertical: DeskSpace.sm),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(DeskRadius.lg),
            ),
            child: Wrap(
                spacing: DeskSpace.xl,
                runSpacing: DeskSpace.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PricingInlineField(
                    label: l.basePrice,
                    width: 112,
                    child: TextField(
                      controller: _base,
                      style: DeskType.numeric,
                      decoration: InputDecoration(
                        hintText: l.basePriceUsd,
                        suffixText: 'US\$',
                      ),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                      ],
                      onChanged: (_) {
                        setState(_excluded.clear);
                        _scheduleSave();
                      },
                    ),
                  ),
                  MergeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: Text(l.pppAdjustment,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13)),
                      ),
                      Flexible(
                        flex: 2,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: Slider(
                            value: _settings.intensity.toDouble(),
                            min: 0,
                            max: 100,
                            divisions: 20,
                            label: '${_settings.intensity} %',
                            onChanged: (v) => _changed(
                                _settings.copyWith(intensity: v.round())),
                          ),
                        ),
                      ),
                      Text('${_settings.intensity} %',
                          style: DeskType.numeric.copyWith(fontSize: 13)),
                    ]),
                  ),
                  _tableSelector(l, local),
                  PricingInlineField(
                    label: l.minFactor,
                    child: TextField(
                      controller: _minF,
                      style: DeskType.numeric,
                      decoration: InputDecoration(hintText: l.minFactor),
                      onChanged: (v) {
                        final x = double.tryParse(v.replaceAll(',', '.'));
                        if (x != null && x > 0) {
                          _changed(_settings.copyWith(minFactor: x));
                        }
                      },
                    ),
                  ),
                  PricingInlineField(
                    label: l.maxFactor,
                    child: TextField(
                      controller: _maxF,
                      style: DeskType.numeric,
                      decoration: InputDecoration(hintText: l.maxFactor),
                      onChanged: (v) {
                        final x = double.tryParse(v.replaceAll(',', '.'));
                        if (x != null && x > 0) {
                          _changed(_settings.copyWith(maxFactor: x));
                        }
                      },
                    ),
                  ),
                  if (p.store == Store.google) ...[
                    DeskSelect<String>(
                      width: 220,
                      value: _settings.ending,
                      options: {
                        'auto': l.endingAuto,
                        'd99': l.endingAlways99,
                        'r': l.endingRound,
                      },
                      onChanged: (v) => _changed(_settings.copyWith(ending: v)),
                    ),
                    MergeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        DeskSwitch(
                          value: _settings.googleExtendedLimit,
                          onChanged: (v) => _changed(
                              _settings.copyWith(googleExtendedLimit: v)),
                        ),
                        const SizedBox(width: DeskSpace.xxs),
                        Flexible(
                            child: Text(l.googleExtendedLimit,
                                style: const TextStyle(fontSize: 13))),
                      ]),
                    ),
                  ],
                ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 6, 24, 0),
          child: Text(_noteFor(l, local), style: theme.textTheme.bodySmall),
        ),
      ],
      if (!demo)
        DiscountPanel(
            app: widget.app, product: p, data: _data!, onChanged: _load),
      Padding(
        padding: const EdgeInsets.fromLTRB(
            DeskSpace.xl, DeskSpace.xl, DeskSpace.xl, 0),
        child: Text(l.regionalPrices, style: theme.textTheme.headlineSmall),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
        child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: TextField(
                  controller: _search,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                      prefixIcon:
                          const Icon(Icons.search, size: DeskSize.smallIcon),
                      hintText: l.searchCountryOrCurrency,
                      isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              DeskFilterChips<_RegionFilter>(
                options: [
                  for (final (f, key, label) in [
                    (_RegionFilter.all, 'all', l.pricingFilterAll),
                    (_RegionFilter.changes, 'changes', l.pricingFilterChanges),
                    (_RegionFilter.noRate, 'no-rate', l.pricingFilterNoRate),
                    (
                      _RegionFilter.fallback,
                      'fallback',
                      l.pricingFilterFallback
                    ),
                  ])
                    // Los de un problema, solo si lo hay (o si está elegido).
                    if (counts[f]! > 0 ||
                        f == _filter ||
                        f == _RegionFilter.all ||
                        f == _RegionFilter.changes)
                      DeskFilterOption(f, label, counts[f]!,
                          key: ValueKey('pricing-filter-$key')),
                ],
                selected: _filter,
                onSelected: (f) => setState(() => _filter = f),
              ),
              if (!viewOnly) ...[
                TextButton(
                    onPressed: () => setState(_excluded.clear),
                    child: Text(l.selectAll)),
                TextButton(
                  onPressed: () =>
                      setState(() => _excluded.addAll(rows.map((r) => r.iso2))),
                  child: Text(l.selectNone),
                ),
              ],
              IconButton(
                tooltip: l.exportCsv,
                icon: const Icon(Icons.ios_share),
                onPressed: () => _exportCsv(rows, local),
              ),
            ]),
      ),
      if (onFallback.isNotEmpty) FallbackFxBanner(rows: onFallback),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: controls,
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                    DeskSpace.xl, 0, DeskSpace.xl, DeskSpace.xl),
                sliver: SliverToBoxAdapter(
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(DeskRadius.lg),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(DeskRadius.lg),
                      child: RegionalPriceTable(
                        rows: visible,
                        base: _baseUsd,
                        excluded: _excluded,
                        onChecked: viewOnly
                            ? null
                            : (row, value) => setState(() => value
                                ? _excluded.remove(row.iso2)
                                : _excluded.add(row.iso2)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Simular y Aplicar de siempre, con los territorios marcados. Precios
        // no guarda borrador: no hay Descartar.
        if (!viewOnly)
          DeskPendingBar(
            summary: selected.isEmpty
                ? null
                : l.pricingPendingSummary(
                    selected.length, productName, p.store.label),
            byStore: {
              if (selected.isNotEmpty)
                p.store: l.pricingPendingStore(selected.length, productName),
            },
            emptyText: counts[_RegionFilter.changes]! > 0
                ? l.pricingPendingNoneSelected
                : l.pricingPendingNone,
            showDiscard: false,
            onDiscard: null,
            onSimulate:
                selected.isEmpty ? null : () => _simulate(selected, local),
            onApply:
                demo || selected.isEmpty ? null : () => _apply(selected, local),
            simulateKey: const ValueKey('pricing-simulate'),
            applyKey: const ValueKey('pricing-apply'),
            // Los textos de siempre, con cuántos territorios se envían.
            simulateLabel: l.simulateChanges(selected.length),
            applyLabel: l.applyChanges(selected.length),
            stackWidth: 760,
          ),
      ],
    );
  }

  /// Deja dicho en la lista cuántos territorios cambian en este producto.
  /// Después del cuadro: no se cambia un provider mientras se construye.
  void _publishChanges(int count) {
    final key = '${widget.app.id}|${p.key}';
    if (ref.read(pricingChangesProvider)[key] == count) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(pricingChangesProvider.notifier);
      if (notifier.value[key] == count) return;
      notifier.value = {...notifier.value, key: count};
    });
  }

  String _noteFor(AppLocalizations l, LocalData local) {
    if (p.usesAppleSchedule) return l.noteAppleSchedule;
    if (p.store == Store.apple) {
      return local.preserveCurrentSubscribers
          ? l.noteApplePreserve
          : l.noteAppleAll;
    }
    if (p.kind == ProductKind.subscription) return l.noteGoogleSubscription;
    return l.noteGoogleRegions;
  }

  /// Guarda la tabla completa en CSV con el diálogo nativo de guardar.
  Future<void> _exportCsv(List<PriceRow> rows, LocalData local) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      final loc = await getSaveLocation(
        suggestedName: csvFileName(widget.app, p),
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv'])
        ],
      );
      if (loc == null) return; // cancelado
      final csv = pricesCsv(
          app: widget.app,
          product: p,
          data: _data!,
          local: local,
          rows: rows,
          rateTableId: _settings.rateTableId);
      await File(loc.path).writeAsString(csv);
      messenger.showSnackBar(SnackBar(content: Text(l.csvSaved(loc.path))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.csvSaveError('$e'))));
    }
  }

  /// Muestra las peticiones que enviaría Aplicar, sin enviar nada.
  Future<void> _simulate(List<PriceRow> selected, LocalData local) async {
    String text;
    String? error;
    var count = 0;
    var fallbackTerritories = const <String>[];
    final l = context.l10n;
    try {
      if (!ref.read(demoModeProvider)) {
        checkStoreClient(p,
            hasAsc:
                p.store == Store.apple && ref.read(ascClientProvider) != null,
            hasPlay: p.store == Store.google &&
                ref.read(playClientProvider) != null);
      }
      final preview = preparePricePreview(
        planners: kPricePlanners,
        product: p,
        data: _data!,
        app: widget.app,
        local: local,
        settings: _settings,
        baseUsd: _baseUsd,
        territories: selected.map((row) => row.iso2).toList(),
      );
      final plan = preview.plan;
      fallbackTerritories = preview.fallbackFxTerritories;
      count = plan.writes.length;
      text = plan.toText(
          text: (t) => coreText(l, t),
          country: (r) => countryName(context, r.iso2));
      if (text.isEmpty) text = l.noRequestsToSend;
    } catch (e) {
      error = errorText(l, e);
      text = error;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(error != null
            ? l.simulationWouldFail
            : l.priceSimulationTitle(l.requestCount(count), p.store.label)),
        content: SizedBox(
          width: 720,
          height: 480,
          child: ListView(children: [
            Text(error != null ? l.applyWouldFail : l.simulationNothingSent),
            if (fallbackTerritories.isNotEmpty)
              Text(l.fallbackFxList(fallbackTerritories.join(', '))),
            const SizedBox(height: 12),
            SelectableText(text,
                style: TextStyle(
                    fontFamily: DeskType.technical.fontFamily,
                    fontSize: 12,
                    color: error != null
                        ? Theme.of(ctx).colorScheme.error
                        : null)),
          ]),
        ),
        actions: [
          if (error == null)
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx)
                      .showSnackBar(SnackBar(content: Text(l.requestsCopied)));
                }
              },
              icon: const Icon(Icons.copy),
              label: Text(l.copy),
            ),
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
        ],
      ),
    );
  }

  /// «Tabla»: la de Ajustes (sin elegir) o una concreta. Cambiarla
  /// recalcula y se guarda en la app; no escribe en las tiendas.
  Widget _tableSelector(AppLocalizations l, LocalData local) {
    String label(String id, String name) => rateTableLabel(l, id, name);
    final fromSettings = local.ratesFor(null);
    final chosen = _settings.rateTableId;
    final known = chosen == kBuiltInRateTableId ||
        (chosen != null && local.rateTable(chosen) != null);
    return MergeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(l.rateTableField,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13)),
        ),
        const SizedBox(width: DeskSpace.xs),
        // Flexible: en una ficha estrecha el selector se encoge.
        Flexible(
          flex: 4,
          child: DeskSelect<String>(
            key: const ValueKey('pricing-rate-table'),
            width: 220,
            value: known ? chosen! : '',
            options: {
              '': l.tableFromSettings(
                  label(fromSettings.tableId, fromSettings.tableName)),
              kBuiltInRateTableId: l.builtInTableName,
              for (final t in local.rateTables) t.id: t.name,
            },
            onChanged: (id) =>
                _changed(_settings.withRateTable(id.isEmpty ? null : id)),
          ),
        ),
      ]),
    );
  }

  Future<void> _apply(List<PriceRow> selected, LocalData local) async {
    final reviewed = _data!;
    final l = context.l10n;

    // Todo lo que el historial necesita se toma antes de escribir en las
    // tiendas: si la página se cierra mientras tanto, `ref` y `widget` ya no
    // sirven, pero la entrada se guarda igual (las tiendas sí cambiaron).
    final history = ref.read(historyLogProvider);
    final app = widget.app;
    final product = p;
    // La tabla con la que se calcularon las filas, como texto: borrarla o
    // renombrarla después no cambia el historial.
    final rates = local.ratesFor(_settings.rateTableId);
    final asc = ref.read(ascClientProvider);
    final play = ref.read(playClientProvider);

    final log = ValueNotifier<List<String>>([]);
    final progress = ValueNotifier<WriteProgress?>(null);
    var done = false;
    Future<void>? dialog;

    // El plan aquí son los precios con fecha que se conservan (CA-7): se
    // dicen antes de aplicar. Las filas revisadas no se vuelven a leer; que
    // la tienda no haya cambiado lo comprueba el envío antes de escribir.
    final flow = ApplyFlow<List<String>, ApplyResult>(
      read: () async {
        try {
          return planChanges(
                  planners: kPricePlanners,
                  product: product,
                  data: reviewed,
                  selected: selected,
                  app: app,
                  local: local)
              .keptDated;
        } catch (_) {
          // Si el plan no se puede construir, el envío mostrará el error.
          return const <String>[];
        }
      },
      canApply: (_) => true,
      covers: (confirmed, fresh) => listEquals(confirmed, fresh),
      send: (_, report) => applyChanges(
        planners: kPricePlanners,
        product: product,
        data: reviewed,
        selected: selected,
        app: app,
        local: local,
        asc: asc,
        play: play,
        progress: (line) => log.value = [...log.value, coreText(l, line)],
        onProgress: report,
      ),
      history: (_, result) => [
        HistoryEntry(
          date: DateTime.now(),
          appId: app.id,
          productKey: product.key,
          productName: '${app.name} · '
              '${product.name.isEmpty ? product.productId : product.name}',
          store: product.store,
          changed: result.ok,
          failed: result.failed,
          details: result.details,
          rateTableName: rateTableLabel(l, rates.tableId, rates.tableName),
          rateTableVersion: rates.version,
        ),
      ],
      saveHistory: history.add,
      saveDraft: (_, __) async {},
    );

    final ApplyOutcome<List<String>, ApplyResult> outcome;
    try {
      outcome = await flow.run(
        reading: (work) => work(),
        confirm: (kept) async =>
            mounted && await _confirmApply(selected, local, kept) && mounted,
        sending: (_, work) {
          dialog = _showApplyLog(log, progress, () => done);
          return work((w) => progress.value = w);
        },
      );
    } catch (e) {
      // Un fallo inesperado se ve en el registro y el diálogo se puede cerrar.
      done = true;
      final shown = dialog;
      if (shown == null) {
        log.dispose();
        progress.dispose();
        rethrow;
      }
      log.value = [...log.value, errorText(l, e)];
      await shown;
      log.dispose();
      progress.dispose();
      return;
    }
    done = true;
    switch (outcome) {
      case ApplyNothingToSend() || ApplyDeclined():
        break;
      case ApplyStoreChanged():
        log.value = [...log.value, l.releaseStoreChanged];
      case ApplySent(:final historyError):
        // Las tiendas ya respondieron: si el historial no se guarda, se
        // avisa en el registro y el diálogo se puede cerrar igualmente.
        log.value = [
          ...log.value,
          if (historyError != null) l.historySaveError('$historyError'),
          l.reloadingPrices,
        ];
    }
    final shown = dialog;
    if (shown == null) {
      log.dispose();
      progress.dispose();
      return;
    }
    await shown;
    log.dispose();
    progress.dispose();
    if (mounted) await _load();
  }

  /// Lo que se va a cambiar, país a país, y la pregunta.
  Future<bool> _confirmApply(
      List<PriceRow> selected, LocalData local, List<String> kept) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.applyChangesTitle(selected.length, p.store.label)),
        scrollable: true,
        content: SizedBox(
          width: 480,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_noteFor(l, local)),
            const SizedBox(height: 12),
            if (kept.isNotEmpty) ...[
              Text(l.keptDatedPrices(kept.length, kept.join(', ')),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
            ],
            for (final r in selected)
              Text(
                  '${countryName(context, r.iso2)}: ${r.current == null ? '—' : money(l, r.current!.amount, r.current!.currency)}'
                  ' → ${money(l, r.proposed!.amount, r.proposed!.currency, decimals: r.proposed!.decimals)}'),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l.apply)),
        ],
      ),
    );
    return ok == true;
  }

  /// El avance y el registro del envío; solo se cierra cuando [isDone].
  Future<void> _showApplyLog(ValueNotifier<List<String>> log,
      ValueNotifier<WriteProgress?> progress, bool Function() isDone) {
    final l = context.l10n;
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l.applyingChanges),
        content: SizedBox(
          width: 480,
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WriteProgressView(
                progress: progress,
                units: l.writeProgressCountries,
                detail: (w) => [
                  if (w.store != null) w.store!.label,
                  if (w.target != null) countryName(ctx, w.target!),
                ].join(' · '),
              ),
              const Divider(height: 24),
              Expanded(
                child: ValueListenableBuilder<List<String>>(
                  valueListenable: log,
                  builder: (_, lines, __) => ListView(children: [
                    for (final line in lines) SelectableText(line)
                  ]),
                ),
              ),
            ],
          ),
        ),
        actions: [
          ValueListenableBuilder<List<String>>(
            valueListenable: log,
            builder: (_, __, ___) => TextButton(
              onPressed: isDone() ? () => Navigator.pop(ctx) : null,
              child: Text(l.close),
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso visible: estos países usan un tipo de cambio que no es el de la tienda.
