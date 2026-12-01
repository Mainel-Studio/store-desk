import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show
        PricingReader,
        missingCredentials,
        preparePricePreview,
        resolveBaseUsd,
        storeIssue;

import '../../core/pricing_engine.dart';
import '../../data/local/local_store.dart';
import '../../domain/models.dart';
import '../../domain/price_table.dart';
import '../../domain/pricing_service.dart';
import '../../providers.dart';
import 'discount_panel.dart';

/// Precios de una app: sus productos a la izquierda y la tabla a la derecha.
class PricingPage extends ConsumerWidget {
  const PricingPage({super.key, required this.app});
  final LinkedApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final selKey = ref.watch(currentProductKeyProvider);
    StoreProduct? product;
    for (final p in products.valueOrNull?.products ?? const <StoreProduct>[]) {
      // Una app gratuita o sin precio no se edita (aunque venga recordada).
      if (p.key == selKey && p.editable) product = p;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(width: 320, child: _Sidebar()),
        const VerticalDivider(width: 1),
        Expanded(
          child: product == null
              ? const _Empty()
              : ProductPricing(
                  key: ValueKey('${app.id}|${product.key}'),
                  app: app,
                  product: product),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
              'Elige un producto a la izquierda para ver y ajustar sus precios.',
              textAlign: TextAlign.center),
        ),
      );
}

// ------------------------------------------------------------------ Lateral

class _Sidebar extends ConsumerWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final selKey = ref.watch(currentProductKeyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(children: [
            Expanded(
              child: Text('Precios',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            IconButton(
              tooltip: 'Recargar productos',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(productsProvider),
            ),
          ]),
        ),
        const Divider(),
        Expanded(
          child: products.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) =>
                Padding(padding: const EdgeInsets.all(16), child: Text('$e')),
            data: (r) => _ProductList(result: r, selectedKey: selKey),
          ),
        ),
      ],
    );
  }
}

/// Lista de productos agrupada por tipo. Cada grupo es una cabecera que se
/// despliega al pulsarla; solo hay uno abierto a la vez. Al entrar, se abre el
/// del producto elegido, si lo hay.
class _ProductList extends ConsumerStatefulWidget {
  const _ProductList({required this.result, required this.selectedKey});
  final ProductsResult result;
  final String? selectedKey;

  @override
  ConsumerState<_ProductList> createState() => _ProductListState();
}

class _ProductListState extends ConsumerState<_ProductList> {
  static const _groups = <(String, ProductKind, IconData)>[
    ('App', ProductKind.app, Icons.apps_outlined),
    ('Productos', ProductKind.iap, Icons.shopping_bag_outlined),
    ('Suscripciones', ProductKind.subscription, Icons.autorenew),
  ];

  /// Grupo abierto por la persona. Hasta que pulse uno, manda la selección.
  ProductKind? _open;
  bool _touched = false;

  ProductKind? get _openKind {
    if (_touched) return _open;
    for (final p in widget.result.products) {
      if (p.key == widget.selectedKey && p.editable) return p.kind;
    }
    return null;
  }

  void _toggle(ProductKind kind) => setState(() {
        _open = _openKind == kind ? null : kind;
        _touched = true;
      });

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(selectedAppProvider);
    final result = widget.result;
    final open = _openKind;
    final children = <Widget>[];
    if (result.appleError != null) {
      children.add(_ErrorTile('App Store: ${result.appleError}'));
    }
    if (result.googleError != null) {
      children.add(_ErrorTile('Google Play: ${result.googleError}'));
    }
    for (final g in _groups) {
      final items = result.products.where((p) => p.kind == g.$2).toList()
        ..sort((a, b) {
          final byStore = a.store.index.compareTo(b.store.index);
          return byStore != 0 ? byStore : a.productId.compareTo(b.productId);
        });
      // Google Play no expone el precio de la app: solo un aviso.
      final googleAppNote =
          g.$2 == ProductKind.app && app?.googlePackage != null;
      if (items.isEmpty && !googleAppNote) continue;
      final expanded = open == g.$2;
      children.add(_GroupHeader(
        key: ValueKey('group-${g.$2.name}'),
        title: g.$1,
        icon: g.$3,
        count: items.length + (googleAppNote ? 1 : 0),
        expanded: expanded,
        onTap: () => _toggle(g.$2),
      ));
      if (expanded) {
        for (final p in items) {
          final status = switch (p.state) {
            _ when p.kind != ProductKind.app => null,
            StoreProduct.appFree => 'Gratis',
            StoreProduct.appNoPrice => 'Sin precio',
            _ => null,
          };
          children.add(ListTile(
            key: ValueKey('product-${p.key}'),
            dense: true,
            contentPadding: const EdgeInsets.only(left: 44, right: 16),
            enabled: p.editable,
            selected: p.key == widget.selectedKey && p.editable,
            title: Text(p.name.isEmpty ? p.productId : p.name,
                overflow: TextOverflow.ellipsis),
            subtitle: Text(
                [p.store.label, if (status != null) status, p.subtitle]
                    .join(' · '),
                overflow: TextOverflow.ellipsis),
            onTap: p.editable
                ? () => selectAppAndProduct(
                    ref, ref.read(selectedAppProvider)?.id, p.key)
                : null,
          ));
        }
        if (googleAppNote) {
          children.add(const ListTile(
            key: ValueKey('google-app-price-note'),
            dense: true,
            contentPadding: EdgeInsets.only(left: 44, right: 16),
            enabled: false,
            title: Text('Google Play'),
            subtitle: Text('El precio de la app se gestiona en Play Console.'),
          ));
        }
        children.add(const SizedBox(height: 8));
      }
      children.add(const Divider(height: 1));
    }
    if (children.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
            'No hay productos. Revisa que la app tenga enlazada su ficha de Apple o su package de Android.'),
      ));
    }
    return ListView(children: children);
  }
}

/// Cabecera de un grupo: icono, nombre, número de entradas y flecha.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.count,
    required this.expanded,
    required this.onTap,
  });
  final String title;
  final IconData icon;
  final int count;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      expanded: expanded,
      label: '$title, $count',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          color: expanded ? scheme.surfaceContainerHigh : null,
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('$count', style: theme.textTheme.labelSmall),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: Icon(Icons.expand_more,
                  size: 20, color: scheme.onSurfaceVariant),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Carga de precios. Con avance (precio de la app), dice cuántos territorios
/// lleva: la tienda tarda y un indicador sin más parece colgado.
class _LoadingPrices extends StatelessWidget {
  const _LoadingPrices({this.progress});
  final (int, int)? progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    if (p == null) return const Center(child: CircularProgressIndicator());
    final (done, total) = p;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 240,
          child:
              LinearProgressIndicator(value: total == 0 ? null : done / total),
        ),
        const SizedBox(height: 12),
        Text('Cargando precios de la app: $done de $total territorios',
            key: const ValueKey('app-price-progress'),
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text('App Store da los precios de la app país a país.',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

class _ErrorTile extends StatelessWidget {
  const _ErrorTile(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(text,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );
}

// ------------------------------------------------------- Precios de un producto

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
  bool _onlyChanges = true;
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
    final reader = PricingReader(
      asc: p.store == Store.apple ? ref.read(ascClientProvider) : null,
      play: p.store == Store.google ? ref.read(playClientProvider) : null,
    );
    if (!reader.canRead(p.store)) {
      setState(() {
        _error = missingCredentials(p.store).message;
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
        _error = storeIssue(p.store, e).message;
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
      ref.read(localDataProvider.notifier).upsertApp(current.copyWith(
            settings: _settings,
            basePrices: {...current.basePrices, p.key: _baseUsd},
          ));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _LoadingPrices(progress: _progress);
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SelectableText('No se pudieron cargar los precios:\n$_error',
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Reintentar')),
          ]),
        ),
      );
    }
    final local = ref.watch(localDataProvider).valueOrNull;
    if (local == null || _data == null) return const SizedBox.shrink();

    final rows = computeRows(
        product: p,
        data: _data!,
        settings: _settings,
        local: local,
        baseUsd: _baseUsd);
    final q = _search.text.trim().toLowerCase();
    final visible = rows.where((r) {
      if (_onlyChanges && !r.changes) return false;
      if (q.isEmpty) return true;
      return '${r.country} ${r.iso2} ${r.iso3} ${r.proposed?.currency ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();
    final selected =
        rows.where((r) => r.changes && !_excluded.contains(r.iso2)).toList();
    final theme = Theme.of(context);
    final onFallback = rowsOnFallbackFx(rows, _data!, local);

    final controls = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name.isEmpty ? p.productId : p.name,
                  style: theme.textTheme.headlineSmall),
              Text('${p.store.label} · ${p.kind.label} · ${p.subtitle}',
                  style: theme.textTheme.bodySmall),
            ]),
          ),
          IconButton(
              tooltip: 'Recargar precios',
              onPressed: _load,
              icon: const Icon(Icons.refresh)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 140,
                child: TextField(
                  controller: _base,
                  decoration:
                      const InputDecoration(labelText: 'Precio base (US\$)'),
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
              SizedBox(
                width: 260,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Ajuste por poder adquisitivo: ${_settings.intensity} %'),
                      Slider(
                        value: _settings.intensity.toDouble(),
                        min: 0,
                        max: 100,
                        divisions: 20,
                        label: '${_settings.intensity} %',
                        onChanged: (v) =>
                            _changed(_settings.copyWith(intensity: v.round())),
                      ),
                    ]),
              ),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _minF,
                  decoration: const InputDecoration(labelText: 'Factor mín.'),
                  onChanged: (v) {
                    final x = double.tryParse(v.replaceAll(',', '.'));
                    if (x != null && x > 0) {
                      _changed(_settings.copyWith(minFactor: x));
                    }
                  },
                ),
              ),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _maxF,
                  decoration: const InputDecoration(labelText: 'Factor máx.'),
                  onChanged: (v) {
                    final x = double.tryParse(v.replaceAll(',', '.'));
                    if (x != null && x > 0) {
                      _changed(_settings.copyWith(maxFactor: x));
                    }
                  },
                ),
              ),
              if (p.store == Store.google) ...[
                SizedBox(
                  width: 220,
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _settings.ending,
                    items: const [
                      DropdownMenuItem(
                          value: 'auto',
                          child: Text('Terminación automática',
                              overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(
                          value: 'd99', child: Text('Siempre ,99')),
                      DropdownMenuItem(value: 'r', child: Text('Redondos')),
                    ],
                    onChanged: (v) => _changed(_settings.copyWith(ending: v)),
                  ),
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(
                    value: _settings.googleExtendedLimit,
                    onChanged: (v) =>
                        _changed(_settings.copyWith(googleExtendedLimit: v)),
                  ),
                  const Flexible(child: Text('Límite de 10.000 US\$')),
                ]),
              ],
            ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Text(_noteFor(local), style: theme.textTheme.bodySmall),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
        child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar país o moneda',
                      isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              FilterChip(
                label: const Text('Solo cambios'),
                selected: _onlyChanges,
                onSelected: (v) => setState(() => _onlyChanges = v),
              ),
              Text(
                  '${rows.length} territorios · ${rows.where((r) => r.changes).length} cambian'),
              IconButton(
                tooltip: 'Exportar CSV',
                icon: const Icon(Icons.download_outlined),
                onPressed: () => _exportCsv(rows, local),
              ),
              TextButton(
                  onPressed: () => setState(_excluded.clear),
                  child: const Text('Todos')),
              TextButton(
                onPressed: () =>
                    setState(() => _excluded.addAll(rows.map((r) => r.iso2))),
                child: const Text('Ninguno'),
              ),
              OutlinedButton.icon(
                onPressed:
                    selected.isEmpty ? null : () => _simulate(selected, local),
                icon: const Icon(Icons.preview_outlined),
                label: Text('Simular ${selected.length} cambios'),
              ),
              FilledButton.icon(
                onPressed:
                    selected.isEmpty ? null : () => _apply(selected, local),
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text('Aplicar ${selected.length} cambios'),
              ),
            ]),
      ),
      if (onFallback.isNotEmpty) _FallbackFxBanner(rows: onFallback),
      DiscountPanel(
          app: widget.app, product: p, data: _data!, onChanged: _load),
      const _HeaderRow(),
      const Divider(height: 1),
    ];
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: controls,
          ),
        ),
        SliverFixedExtentList.builder(
          itemCount: visible.length,
          itemExtent: 44,
          itemBuilder: (_, i) {
            final r = visible[i];
            return _PriceRowView(
              row: r,
              base: _baseUsd,
              checked: r.changes && !_excluded.contains(r.iso2),
              onChecked: r.changes
                  ? (v) => setState(() =>
                      v ? _excluded.remove(r.iso2) : _excluded.add(r.iso2))
                  : null,
            );
          },
        ),
      ],
    );
  }

  String _noteFor(LocalData local) {
    if (p.usesAppleSchedule) {
      return 'Apple: se envía el calendario completo. Los precios manuales no seleccionados se conservan; '
          'los automáticos siguen calculándose desde el territorio base. '
          'Los precios propuestos son puntos de precio reales de Apple.';
    }
    if (p.store == Store.apple) {
      return local.preserveCurrentSubscribers
          ? 'Apple: los suscriptores actuales conservan su precio (cambiable en Ajustes).'
          : 'Apple: el cambio también afectará a los suscriptores actuales. Las subidas requieren su consentimiento.';
    }
    if (p.kind == ProductKind.subscription) {
      return 'Google: el nuevo precio se aplica a nuevos suscriptores. Los actuales siguen con su precio hasta que migres '
          'la cohorte desde Play Console.';
    }
    return 'Google: solo se cambian las regiones que el producto ya tiene configuradas.';
  }

  /// Guarda la tabla completa en CSV con el diálogo nativo de guardar.
  Future<void> _exportCsv(List<PriceRow> rows, LocalData local) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final loc = await getSaveLocation(
        suggestedName: csvFileName(widget.app, p),
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV', extensions: ['csv'])
        ],
      );
      if (loc == null) return; // cancelado
      final csv = pricesCsv(
          app: widget.app, product: p, data: _data!, local: local, rows: rows);
      await File(loc.path).writeAsString(csv);
      messenger
          .showSnackBar(SnackBar(content: Text('CSV guardado: ${loc.path}')));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('No se pudo guardar el CSV: $e')));
    }
  }

  /// Muestra las peticiones que enviaría Aplicar, sin enviar nada.
  Future<void> _simulate(List<PriceRow> selected, LocalData local) async {
    String text;
    String? error;
    var count = 0;
    var fallbackTerritories = const <String>[];
    try {
      checkStoreClient(p,
          hasAsc: p.store == Store.apple && ref.read(ascClientProvider) != null,
          hasPlay:
              p.store == Store.google && ref.read(playClientProvider) != null);
      final preview = preparePricePreview(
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
      text = plan.toText();
      if (text.isEmpty) text = 'No hay ninguna petición que enviar.';
    } catch (e) {
      error = '$e';
      text = error;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(error != null
            ? 'Simulación: no se podría aplicar'
            : 'Simulación: $count ${count == 1 ? 'petición' : 'peticiones'} a ${p.store.label}'),
        content: SizedBox(
          width: 720,
          height: 480,
          child: ListView(children: [
            Text(error != null
                ? 'Aplicar fallaría con este error. No se ha enviado nada.'
                : 'Nada se ha enviado. Esto es exactamente lo que enviaría «Aplicar».'),
            if (fallbackTerritories.isNotEmpty)
              Text(
                  'Tipo de cambio de respaldo: ${fallbackTerritories.join(', ')}.'),
            const SizedBox(height: 12),
            SelectableText(text,
                style: TextStyle(
                    fontFamily: 'Menlo',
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
                  ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Peticiones copiadas')));
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar'),
            ),
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Future<void> _apply(List<PriceRow> selected, LocalData local) async {
    final reviewed = _data!;
    // CA-7: los precios con fecha que se conservan se dicen antes de aplicar.
    var kept = const <String>[];
    try {
      kept = planChanges(
              product: p,
              data: reviewed,
              selected: selected,
              app: widget.app,
              local: local)
          .keptDated;
    } catch (_) {
      // Si el plan no se puede construir, Aplicar mostrará el error.
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Aplicar ${selected.length} cambios en ${p.store.label}?'),
        content: SizedBox(
          width: 480,
          height: 320,
          child: ListView(children: [
            Text(_noteFor(local)),
            const SizedBox(height: 12),
            if (kept.isNotEmpty) ...[
              Text(
                  'Se conservan los precios con fecha (descuentos o cambios programados) de ${kept.length} ${kept.length == 1 ? 'territorio' : 'territorios'}: ${kept.join(', ')}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
            ],
            for (final r in selected)
              Text(
                  '${r.country}: ${r.current == null ? '—' : formatMoney(r.current!.amount, r.current!.currency)}'
                  ' → ${formatMoney(r.proposed!.amount, r.proposed!.currency, decimals: r.proposed!.decimals)}'),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Aplicar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final log = ValueNotifier<List<String>>([]);
    var done = false;
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Aplicando cambios'),
        content: SizedBox(
          width: 480,
          height: 300,
          child: ValueListenableBuilder<List<String>>(
            valueListenable: log,
            builder: (_, lines, __) =>
                ListView(children: [for (final l in lines) SelectableText(l)]),
          ),
        ),
        actions: [
          ValueListenableBuilder<List<String>>(
            valueListenable: log,
            builder: (_, __, ___) => TextButton(
              onPressed: done ? () => Navigator.pop(ctx) : null,
              child: const Text('Cerrar'),
            ),
          ),
        ],
      ),
    );

    final result = await applyChanges(
      product: p,
      data: reviewed,
      selected: selected,
      app: widget.app,
      local: local,
      asc: ref.read(ascClientProvider),
      play: ref.read(playClientProvider),
      progress: (l) => log.value = [...log.value, l],
    );
    // Las tiendas ya respondieron: si el historial no se guarda, se avisa en el
    // registro y el diálogo se puede cerrar igualmente.
    try {
      await ref.read(localDataProvider.notifier).addHistory(HistoryEntry(
            date: DateTime.now(),
            appId: widget.app.id,
            productKey: p.key,
            productName:
                '${widget.app.name} · ${p.name.isEmpty ? p.productId : p.name}',
            store: p.store,
            changed: result.ok,
            failed: result.failed,
            details: result.details,
          ));
    } catch (e) {
      log.value = [...log.value, 'No se pudo guardar el historial: $e'];
    }
    done = true;
    log.value = [...log.value, 'Recargando precios…'];
    await dialog;
    log.dispose();
    if (mounted) await _load();
  }
}

/// Aviso visible: estos países usan un tipo de cambio que no es el de la tienda.
class _FallbackFxBanner extends StatelessWidget {
  const _FallbackFxBanner({required this.rows});
  final List<PriceRow> rows;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final names = rows.take(8).map((r) => r.iso2).join(', ');
    final more = rows.length > 8 ? ' y ${rows.length - 8} más' : '';
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: cs.errorContainer, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Tipo de cambio de respaldo en ${rows.length} '
            '${rows.length == 1 ? 'país' : 'países'} ($names$more): la tienda no dio el suyo. '
            'Se usa el de Ajustes o la tabla interna. Revisa esos precios antes de aplicar.',
            style: TextStyle(color: cs.onErrorContainer),
          ),
        ),
      ]),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).textTheme.labelMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Row(children: [
        const SizedBox(width: 40),
        Expanded(flex: 4, child: Text('País', style: s)),
        Expanded(
            flex: 1, child: Text('PPA', style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 1,
            child: Text('Factor', style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 3,
            child: Text('Actual', style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 3,
            child: Text('Propuesto', style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 2,
            child: Text('≈ US\$', style: s, textAlign: TextAlign.right)),
        Expanded(
            flex: 2,
            child: Text('vs base', style: s, textAlign: TextAlign.right)),
      ]),
    );
  }
}

class _PriceRowView extends StatelessWidget {
  const _PriceRowView(
      {required this.row,
      required this.base,
      required this.checked,
      this.onChecked});
  final PriceRow row;
  final double base;
  final bool checked;
  final ValueChanged<bool>? onChecked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = row;
    final ns = theme.textTheme.bodyMedium
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final pct = (r.proposedUsd != null && base > 0)
        ? ((r.proposedUsd! / base - 1) * 100).round()
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(children: [
        SizedBox(
          width: 40,
          child: Checkbox(
              value: checked,
              onChanged:
                  onChecked == null ? null : (v) => onChecked!(v ?? false)),
        ),
        Expanded(
          flex: 4,
          child: LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 72) {
              return Tooltip(message: r.country, child: Text(r.iso2));
            }
            return Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(3)),
                child: Text(r.iso2, style: theme.textTheme.labelSmall),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(r.country, overflow: TextOverflow.ellipsis)),
            ]);
          }),
        ),
        Expanded(
            flex: 1,
            child: Text(r.plr.toStringAsFixed(2),
                style: ns, textAlign: TextAlign.right)),
        Expanded(
            flex: 1,
            child: Text(r.factor.toStringAsFixed(2),
                style: ns, textAlign: TextAlign.right)),
        Expanded(
          flex: 3,
          child: Text(
              r.current == null
                  ? '—'
                  : formatMoney(r.current!.amount, r.current!.currency),
              style: ns,
              textAlign: TextAlign.right),
        ),
        Expanded(
          flex: 3,
          child: Text(
            r.proposed == null
                ? 'Sin tipo de cambio'
                : formatMoney(r.proposed!.amount, r.proposed!.currency,
                        decimals: r.proposed!.decimals) +
                    (r.proposed!.atMinimum ? ' (mín.)' : ''),
            style: ns?.copyWith(
              fontWeight: r.changes ? FontWeight.w700 : FontWeight.w400,
              color: r.changes ? theme.colorScheme.primary : null,
            ),
            textAlign: TextAlign.right,
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
              r.proposedUsd == null ? '' : r.proposedUsd!.toStringAsFixed(2),
              style: ns,
              textAlign: TextAlign.right),
        ),
        Expanded(
          flex: 2,
          child: Text(pct == null ? '' : '${pct > 0 ? '+' : ''}$pct %',
              style: ns, textAlign: TextAlign.right),
        ),
      ]),
    );
  }
}
