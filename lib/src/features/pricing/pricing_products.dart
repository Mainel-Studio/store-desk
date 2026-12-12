import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_review_pieces.dart';
import '../../design_system/store_theme.dart';
import '../../providers.dart';
import '../../l10n.dart';
import 'product_pricing.dart';

// La lista de productos de Precios: grupos por tipo, marcas de cambios
// pendientes y los estados de carga y error.

class PricingEmpty extends StatelessWidget {
  const PricingEmpty({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(context.l10n.chooseProduct, textAlign: TextAlign.center),
        ),
      );
}

// ------------------------------------------------------------------ Lateral

class PricingSidebar extends ConsumerWidget {
  const PricingSidebar(
      {super.key, this.onProductSelected, this.showTitle = true});
  final VoidCallback? onProductSelected;
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final selKey = ref.watch(currentProductKeyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
          child: Row(children: [
            Expanded(
              child: showTitle
                  ? Text(context.l10n.navPricing,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant))
                  : const SizedBox.shrink(),
            ),
            IconButton(
              tooltip: context.l10n.reloadProducts,
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(productsProvider),
            ),
          ]),
        ),
        Expanded(
          child: products.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: Text(errorText(context.l10n, e))),
            data: (r) => _ProductList(
                result: r,
                selectedKey: selKey,
                onProductSelected: onProductSelected),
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
  const _ProductList(
      {required this.result,
      required this.selectedKey,
      this.onProductSelected});
  final ProductsResult result;
  final String? selectedKey;
  final VoidCallback? onProductSelected;

  @override
  ConsumerState<_ProductList> createState() => _ProductListState();
}

class _ProductListState extends ConsumerState<_ProductList> {
  static const _groups = <(ProductKind, IconData)>[
    (ProductKind.app, Icons.apps_outlined),
    (ProductKind.iap, Icons.shopping_bag_outlined),
    (ProductKind.subscription, Icons.autorenew),
  ];

  static String _groupTitle(AppLocalizations l, ProductKind kind) =>
      switch (kind) {
        ProductKind.app => l.groupApp,
        ProductKind.iap => l.groupProducts,
        ProductKind.subscription => l.groupSubscriptions,
      };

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
    final changes = ref.watch(pricingChangesProvider);
    final result = widget.result;
    final open = _openKind;
    final l = context.l10n;
    final children = <Widget>[];
    String issueText(List<QueryIssue> issues) => issues
        .map((issue) =>
            issue.text == null ? issue.message : coreText(l, issue.text!))
        .join('\n');
    if (result.appleIssues.isNotEmpty) {
      children.add(
          _ErrorTile('${Store.apple.label}: ${issueText(result.appleIssues)}'));
    }
    if (result.googleIssues.isNotEmpty) {
      children.add(_ErrorTile(
          '${Store.google.label}: ${issueText(result.googleIssues)}'));
    }
    for (final g in _groups) {
      final items = result.products.where((p) => p.kind == g.$1).toList()
        ..sort((a, b) {
          final byStore = a.store.index.compareTo(b.store.index);
          return byStore != 0 ? byStore : a.productId.compareTo(b.productId);
        });
      // Google Play no expone el precio de la app: solo un aviso.
      final googleAppNote =
          g.$1 == ProductKind.app && app?.googlePackage != null;
      if (items.isEmpty && !googleAppNote) continue;
      final expanded = open == g.$1;
      children.add(_GroupHeader(
        key: ValueKey('group-${g.$1.name}'),
        title: _groupTitle(l, g.$1),
        icon: g.$2,
        count: items.length + (googleAppNote ? 1 : 0),
        expanded: expanded,
        onTap: () => _toggle(g.$1),
      ));
      if (expanded) {
        for (final p in items) {
          final status = switch (p.state) {
            _ when p.kind != ProductKind.app => null,
            StoreProduct.appFree => l.appFree,
            StoreProduct.appNoPrice => l.appNoPrice,
            _ => null,
          };
          children.add(Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              child: ListTile(
                key: ValueKey('product-${p.key}'),
                dense: true,
                contentPadding: const EdgeInsets.only(left: 30, right: 10),
                enabled: p.editable,
                selected: p.key == widget.selectedKey && p.editable,
                title: Text(p.name.isEmpty ? p.productId : p.name,
                    overflow: TextOverflow.ellipsis),
                subtitle: Text(
                    [p.store.label, if (status != null) status, p.subtitle]
                        .join(' · '),
                    overflow: TextOverflow.ellipsis),
                trailing: _ProductMarks(
                    base: app?.basePrices[p.key],
                    changes: changes['${app?.id}|${p.key}'] ?? 0),
                onTap: p.editable
                    ? () {
                        selectAppAndProduct(
                            ref, ref.read(selectedAppProvider)?.id, p.key);
                        widget.onProductSelected?.call();
                      }
                    : null,
              )));
        }
        if (googleAppNote) {
          children.add(ListTile(
            key: const ValueKey('google-app-price-note'),
            dense: true,
            contentPadding: const EdgeInsets.only(left: 38, right: 18),
            enabled: false,
            title: const Text('Google Play'),
            subtitle: Text(l.googleAppPriceNote),
          ));
        }
        children.add(const SizedBox(height: 8));
      }
    }
    if (children.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l.noProducts),
      ));
    }
    return ListView(children: children);
  }
}

/// Precio base guardado y territorios con cambios de un producto de la
/// lista; nada de lo que no se sabe sin abrirlo.
class _ProductMarks extends StatelessWidget {
  const _ProductMarks({required this.base, required this.changes});
  final double? base;
  final int changes;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final price = base;
    if (price == null && changes == 0) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (price != null)
          Text(money(l, price, 'USD'),
              style: theme.textTheme.bodySmall?.merge(DeskType.numeric)),
        if (changes > 0)
          DeskStatusPill(
              state: DeskCellState.changed,
              label: l.pricingProductChanges(changes)),
      ],
    );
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DeskRadius.md),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
            child: Row(children: [
              AnimatedRotation(
                turns: expanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 150),
                child: Icon(Icons.chevron_right,
                    size: 16, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              Icon(icon, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              Text('$count',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Carga de precios. Con avance (precio de la app), dice cuántos territorios
/// lleva: la tienda tarda y un indicador sin más parece colgado.
class PricingLoading extends StatelessWidget {
  const PricingLoading({super.key, this.progress});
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
        Text(context.l10n.loadingAppPrices(done, total),
            key: const ValueKey('app-price-progress'),
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(context.l10n.appPricesPerCountry,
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
