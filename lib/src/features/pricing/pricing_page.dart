import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../providers.dart';
import 'pricing_products.dart';
import 'product_pricing.dart';

export 'product_pricing.dart';

/// Precios de una app: sus productos a la izquierda y la tabla a la derecha.
class PricingPage extends ConsumerStatefulWidget {
  const PricingPage({super.key, required this.app});
  final LinkedApp app;

  @override
  ConsumerState<PricingPage> createState() => _PricingPageState();
}

class _PricingPageState extends ConsumerState<PricingPage> {
  bool _showProducts = true;
  String? _editorIdentity;
  GlobalKey _editorKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final selKey = ref.watch(currentProductKeyProvider);
    StoreProduct? product;
    for (final p in products.valueOrNull?.products ?? const <StoreProduct>[]) {
      // Una app gratuita o sin precio no se edita (aunque venga recordada).
      if (p.key == selKey && p.editable) product = p;
    }
    final identity = product == null ? null : '${widget.app.id}|${product.key}';
    if (identity != _editorIdentity) {
      _editorIdentity = identity;
      _editorKey = GlobalKey();
    }
    return LayoutBuilder(builder: (context, constraints) {
      final platform = Theme.of(context).platform;
      final mobile = (platform == TargetPlatform.iOS ||
              platform == TargetPlatform.android) &&
          MediaQuery.sizeOf(context).width < 700;
      if (mobile) {
        return IndexedStack(
            index: _showProducts || product == null ? 0 : 1,
            children: [
              PricingSidebar(
                  key: const ValueKey('mobile-product-list'),
                  // The app header already says where this is.
                  showTitle: false,
                  onProductSelected: () =>
                      setState(() => _showProducts = false)),
              Column(children: [
                Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      key: const ValueKey('mobile-product-back'),
                      tooltip:
                          MaterialLocalizations.of(context).backButtonTooltip,
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => setState(() => _showProducts = true),
                    )),
                Expanded(
                    child: product == null
                        ? const PricingEmpty()
                        : ProductPricing(
                            key: _editorKey,
                            app: widget.app,
                            product: product)),
              ]),
            ]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: constraints.maxWidth < 820 ? 176 : DeskSize.sidebar,
            child: const PricingSidebar(),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: product == null
                ? const PricingEmpty()
                : ProductPricing(
                    key: _editorKey, app: widget.app, product: product),
          ),
        ],
      );
    });
  }
}
