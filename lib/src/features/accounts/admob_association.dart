import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'admob_card.dart';

// Asociación de apps de AdMob con las apps de la tienda (spec admob-ciclo2,
// CA5): la lista de Ajustes y el banner del portafolio. Se lee y se guarda en
// este equipo (macOS, Windows o iOS); sin enlace no hay nada que mostrar.

/// El histórico guardado, o null si no hay cuenta enlazada. Sin red.
final admobHistoryProvider = FutureProvider<AdHistory?>((ref) async {
  if (!ref.watch(admobCanSyncProvider)) return null;
  if (ref.watch(admobCredentialsProvider).valueOrNull == null) return null;
  return ref.watch(admobLocalHistoryProvider).read();
});

/// Elección de la lista que ignora la app de AdMob (no es un id de app).
const kAdMobIgnoreChoice = '\u0000ignore';

/// Guarda la elección de una app de AdMob: una app de la tienda, null (sin
/// asociar) o [kAdMobIgnoreChoice].
final admobSaveLinkProvider =
    Provider<Future<void> Function(String adAppId, String? appId)>((ref) {
  return (adAppId, appId) async {
    final local = ref.read(admobLocalHistoryProvider);
    final h = await local.read();
    if (h == null) return;
    await local.write(appId == kAdMobIgnoreChoice
        ? h.withIgnored(adAppId, true)
        : h.withIgnored(adAppId, false).withLink(adAppId, appId));
    ref.invalidate(admobHistoryProvider);
  };
});

/// Abre la lista de asociación. Cada elección se guarda al momento, así que
/// solo hay «Cerrar».
Future<void> showAdMobAssociationDialog(BuildContext context) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.admobAssociateTitle),
      content: const SizedBox(
        width: 620,
        child: SingleChildScrollView(child: AdMobAssociationPanel()),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l.close),
        ),
      ],
    ),
  );
}

/// El valor del desplegable para «Sin asociar» ([DeskSelect] no admite null).
const _none = '';

/// Lista de apps de AdMob, cada una con su asociación y la coincidencia
/// automática cuando la hay. Las ignoradas van al final.
class AdMobAssociationPanel extends ConsumerWidget {
  const AdMobAssociationPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final history = ref.watch(admobHistoryProvider).valueOrNull;
    final apps = ref.watch(localDataProvider).valueOrNull?.apps ?? const [];
    if (history == null || history.apps.isEmpty) {
      return Text(l.admobNoLinkedApps);
    }
    final entries = history.apps.entries.toList()
      ..sort((a, b) {
        final ia = history.ignored.contains(a.key) ? 1 : 0;
        final ib = history.ignored.contains(b.key) ? 1 : 0;
        return ia != ib ? ia - ib : a.value.name.compareTo(b.value.name);
      });
    return DeskGroup(children: [
      for (final MapEntry(:key, :value) in entries)
        _AssociationRow(
          adAppId: key,
          app: value,
          ignored: history.ignored.contains(key),
          current: linkedAppFor(key, value, history, apps),
          automatic:
              linkedAppFor(key, value, history.withLink(key, null), apps),
          apps: apps,
        ),
    ]);
  }
}

class _AssociationRow extends ConsumerWidget {
  const _AssociationRow({
    required this.adAppId,
    required this.app,
    required this.ignored,
    required this.current,
    required this.automatic,
    required this.apps,
  });

  final String adAppId;
  final AdApp app;
  final bool ignored;
  final String? current;
  final String? automatic;
  final List<LinkedApp> apps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final autoName = automatic == null
        ? null
        : apps.where((a) => a.id == automatic).firstOrNull?.name;
    final platform = switch (app.platform) {
      AdPlatform.android => 'Android',
      AdPlatform.ios => 'iOS',
      AdPlatform.other => null,
    };
    final note = ignored
        ? l.admobIgnored
        : autoName != null
            ? l.admobAutoMatch(autoName)
            : null;
    return DeskRow(
      title: app.name,
      titleStyle:
          ignored ? TextStyle(fontSize: 13, color: theme.disabledColor) : null,
      subtitle: [if (platform != null) platform, if (note != null) note]
          .join(' · ')
          .ifEmpty,
      trailing: DeskSelect<String>(
        key: ValueKey('link-$adAppId'),
        width: 220,
        value: ignored ? kAdMobIgnoreChoice : (current ?? _none),
        options: {
          _none: l.admobNoLink,
          for (final a in apps) a.id: a.name,
          kAdMobIgnoreChoice: l.admobIgnoreApp,
        },
        onChanged: (v) =>
            ref.read(admobSaveLinkProvider)(adAppId, v == _none ? null : v),
      ),
    );
  }
}

extension on String {
  String? get ifEmpty => isEmpty ? null : this;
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
          onPressed: () => showAdMobAssociationDialog(context),
          child: Text(l.admobAssign),
        ),
      ]),
    );
  }
}
