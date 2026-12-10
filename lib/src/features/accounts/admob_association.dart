import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'admob_card.dart';

// Asociación de apps de AdMob con las apps de la tienda (spec admob-ciclo2,
// CA5): la lista de Ajustes y el banner del portafolio. Solo se lee y se
// guarda en el Mac; sin enlace no hay nada que mostrar.

/// El histórico guardado, o null si no hay cuenta enlazada. Sin red.
final admobHistoryProvider = FutureProvider<AdHistory?>((ref) async {
  if (!ref.watch(admobOnMacProvider)) return null;
  if (ref.watch(admobCredentialsProvider).valueOrNull == null) return null;
  return ref.watch(admobLocalHistoryProvider).read();
});

/// Guarda la asociación a mano de una app de AdMob (null quita la
/// asociación).
final admobSaveLinkProvider =
    Provider<Future<void> Function(String adAppId, String? appId)>((ref) {
  return (adAppId, appId) async {
    final local = ref.read(admobLocalHistoryProvider);
    final h = await local.read();
    if (h == null) return;
    await local.write(h.withLink(adAppId, appId));
    ref.invalidate(admobHistoryProvider);
  };
});

/// Lista de apps de AdMob, cada una con su asociación y la coincidencia
/// automática cuando la hay.
class AdMobAssociationPanel extends ConsumerWidget {
  const AdMobAssociationPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final history = ref.watch(admobHistoryProvider).valueOrNull;
    final apps = ref.watch(localDataProvider).valueOrNull?.apps ?? const [];
    if (history == null) return Text(l.admobNoLinkedApps);
    final entries = history.apps.entries.toList()
      ..sort((a, b) => a.value.name.compareTo(b.value.name));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entries.isEmpty) Text(l.admobNoLinkedApps),
        for (final MapEntry(:key, :value) in entries)
          _AssociationRow(
            adAppId: key,
            name: value.name,
            manual: linkedAppFor(key, value, history, apps),
            automatic:
                linkedAppFor(key, value, history.withLink(key, null), apps),
            apps: apps,
          ),
      ],
    );
  }
}

class _AssociationRow extends ConsumerWidget {
  const _AssociationRow({
    required this.adAppId,
    required this.name,
    required this.manual,
    required this.automatic,
    required this.apps,
  });

  final String adAppId;
  final String name;
  final String? manual;
  final String? automatic;
  final List<LinkedApp> apps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final autoName = automatic == null
        ? null
        : apps.where((a) => a.id == automatic).firstOrNull?.name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DeskSpace.xs),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name),
              if (autoName != null)
                Text(l.admobAutoMatch(autoName),
                    style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        DropdownButton<String?>(
          key: ValueKey('link-$adAppId'),
          value: manual,
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(l.admobNoLink)),
            for (final a in apps)
              DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
          ],
          onChanged: (v) async {
            await ref.read(admobSaveLinkProvider)(adAppId, v);
          },
        ),
      ]),
    );
  }
}

/// Banner del portafolio: cuántas apps de AdMob no tienen app de tienda.
class AdMobUnassignedBanner extends ConsumerWidget {
  const AdMobUnassignedBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final history = ref.watch(admobHistoryProvider).valueOrNull;
    if (history == null) return const SizedBox.shrink();
    final apps = ref.watch(localDataProvider).valueOrNull?.apps ?? const [];
    final today = DateTime.now().toUtc();
    final count = adRevenueByApp(history, apps, (from: today, through: today))
        .unassigned
        .length;
    if (count == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DeskSpace.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DeskRadius.md),
      ),
      child: Row(children: [
        Expanded(child: Text(l.admobUnassignedBanner(count))),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l.admobAssociateTitle),
              content: const SizedBox(
                width: 560,
                child: SingleChildScrollView(child: AdMobAssociationPanel()),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l.cancel),
                ),
              ],
            ),
          ),
          child: Text(l.admobAssign),
        ),
      ]),
    );
  }
}
