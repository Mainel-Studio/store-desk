import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';

// Los textos de Capturas: nombres de dispositivos y tipos, líneas del plan
// y avisos, y la vista del plan simulado.

/// Nombre legible de un grupo de capturas de App Store: dispositivo y
/// pulgadas, «obligatoria» si lo es y las medidas que admite.
String appleGroupLabel(AppLocalizations l, AppleShotGroup? g, String id) => [
      appleDeviceName(l, g, id),
      if (g != null && appleGroupDetail(l, g).isNotEmpty)
        appleGroupDetail(l, g),
    ].join(' · ');

/// «obligatoria · 1206×2622»: si es obligatoria y las medidas que admite.
String appleGroupDetail(AppLocalizations l, AppleShotGroup g) {
  // Solo las verticales cuando las hay: las horizontales son las mismas
  // giradas (en Mac y TV solo hay horizontales).
  final portrait = g.specs.where((s) => s.minHeight >= s.minWidth).toList();
  final sizes = (portrait.isEmpty ? g.specs : portrait)
      .map((s) => s.sizeLabel)
      .toSet()
      .join(', ');
  return [
    if (g.required) l.shotsRequired,
    if (sizes.isNotEmpty) sizes,
  ].join(' · ');
}

/// Título de un grupo de App Store: el dispositivo, con «Cabecera» o
/// «Búsqueda» delante si lo es.
String appleGroupTitle(AppLocalizations l, AppleShotGroup g) => g.creative
    ? '${appleKindLabel(l, g.placementType)} · ${appleDeviceName(l, g, g.id)}'
    : appleDeviceName(l, g, g.id);

/// Solo el dispositivo de un grupo de App Store: «iPhone 6,3" · Dynamic
/// Island mediano», sin «obligatoria» ni medidas.
String appleDeviceName(AppLocalizations l, AppleShotGroup? g, String id) {
  String inch(String v) =>
      l.localeName.startsWith('es') ? v.replaceAll('.', ',') : v;
  final dc = g?.displayClass;
  final upper = id.toUpperCase();
  return switch (dc) {
    'IPHONE_DUO' => upper.contains('OUTER')
        ? l.shotsDuoOuter
        : upper.contains('INNER')
            ? l.shotsDuoInner
            : 'iPhone Duo',
    'IPHONE_DYNAMIC_ISLAND_LARGE_DISPLAY' =>
      'iPhone ${inch('6.9')}" · ${l.shotsDynamicIslandLarge}',
    'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY' =>
      'iPhone ${inch('6.3')}" · ${l.shotsDynamicIslandMedium}',
    'IPHONE_FACE_ID_LARGE_DISPLAY' =>
      'iPhone ${inch('6.5')}" · ${l.shotsFaceIdLarge}',
    'IPHONE_FACE_ID_MEDIUM_DISPLAY' =>
      'iPhone ${inch('6.1')}" · ${l.shotsFaceIdMedium}',
    'IPHONE_HOME_BUTTON_LARGE_DISPLAY' => 'iPhone ${inch('5.5')}"',
    'IPHONE_HOME_BUTTON_MEDIUM_DISPLAY' => 'iPhone ${inch('4.7')}"',
    'IPHONE_HOME_BUTTON_40_DISPLAY' => 'iPhone 4"',
    'IPHONE_HOME_BUTTON_35_DISPLAY' => 'iPhone ${inch('3.5')}"',
    'IPAD_13_DISPLAY' => 'iPad 13"',
    'IPAD_129_DISPLAY' => 'iPad ${inch('12.9')}"',
    'IPAD_11_DISPLAY' => 'iPad 11"',
    'IPAD_105_DISPLAY' => 'iPad ${inch('10.5')}"',
    'IPAD_97_DISPLAY' => 'iPad ${inch('9.7')}"',
    _ => switch (g?.platform) {
        kAppleAnyPlatform => l.shotsAnyDevice,
        'MAC_APP_STORE' => 'Mac',
        'TV_APP_STORE' => 'Apple TV',
        'VISION_PRO_APP_STORE' => 'Apple Vision Pro',
        _ => id.replaceAll('_PROFILE', '').replaceAll('_', ' ').toLowerCase(),
      },
  };
}

String googleShotTypeLabel(AppLocalizations l, String type) => switch (type) {
      'phoneScreenshots' => l.shotsGooglePhone,
      'sevenInchScreenshots' => l.shotsGoogleTablet7,
      'tenInchScreenshots' => l.shotsGoogleTablet10,
      'tvScreenshots' => l.shotsGoogleTv,
      'wearScreenshots' => l.shotsGoogleWear,
      'featureGraphic' => l.shotsGoogleFeature,
      'icon' => l.shotsGoogleIcon,
      'tvBanner' => l.shotsGoogleTvBanner,
      _ => type,
    };

/// Capturas, cabecera o búsqueda.
String appleKindLabel(AppLocalizations l, String placementType) =>
    switch (placementType) {
      kAppleHeader => l.shotsKindHeader,
      kAppleSearch => l.shotsKindSearch,
      _ => l.shotsKindScreenshots,
    };

/// «App Store · es-ES · IPHONE…» para planes, resultados e historial.
String shotSlotLine(AppLocalizations l, ShotSlot s) {
  if (s.store == Store.google) {
    return [s.store.label, s.locale, googleShotTypeLabel(l, s.slot)]
        .join(' · ');
  }
  final type = applePlacementTypeOf(s.slot);
  return [
    s.store.label,
    s.locale,
    if (type != kAppleScreenshot) appleKindLabel(l, type),
    s.slot.substring(s.slot.indexOf(':') + 1),
  ].join(' · ');
}

/// Qué lote se envía ahora: «App Store · es-ES · iPhone 6,9"» (sin las
/// medidas, para que quepa en el diálogo de avance).
String? shotProgressLine(
    AppLocalizations l, WriteProgress p, AppleShotsState? apple) {
  final store = p.store, locale = p.locale, slot = p.target;
  if (store == null || locale == null || slot == null) return null;
  if (store == Store.google) {
    return shotSlotLine(l, ShotSlot(store, locale, slot));
  }
  final type = applePlacementTypeOf(slot);
  final base = slot.substring(slot.indexOf(':') + 1);
  final group = apple?.group(slot) ?? apple?.group(base);
  return [
    store.label,
    locale,
    if (type != kAppleScreenshot) appleKindLabel(l, type),
    appleGroupLabel(l, group, base).split(' · ').first,
  ].join(' · ');
}

/// Texto de un problema o motivo del plan o de la aplicación.
String shotIssueText(AppLocalizations l, String code, AppScreenshots shots) {
  final i = code.indexOf(': ');
  if (i > 0) {
    final head = code.substring(0, i);
    final rest = code.substring(i + 2);
    switch (head) {
      case 'tooMany':
        return l.shotsIssueTooMany(rest);
      case 'tooFew':
        return l.shotsIssueTooFew(rest);
      case 'appleSize':
        return l.shotsIssueAppleSize(rest);
      case 'exactSize':
        return l.shotsIssueExactSize(rest);
      case 'assetFailed':
        return l.shotsIssueAssetFailed(rest);
    }
    final img = shots.image(head);
    return '${img?.fileName ?? head}: ${shotIssueText(l, rest, shots)}';
  }
  return switch (code) {
    'noAppleApp' => l.shotsIssueNoAppleApp,
    'noAppleReading' => l.shotsIssueNoAppleReading,
    'noEditableVersion' => l.shotsIssueNoEditableVersion,
    'unknownGroup' => l.shotsIssueUnknownGroup,
    'noLocale' => l.shotsIssueNoLocale,
    'notInLibrary' => l.shotsIssueNotInLibrary,
    'noGoogleApp' => l.shotsIssueNoGoogleApp,
    'noGoogleReading' => l.shotsIssueNoGoogleReading,
    'format' => l.shotsIssueFormat,
    'pngOnly' => l.shotsIssuePngOnly,
    'alpha' => l.shotsIssueAlpha,
    'tooBig' => l.shotsIssueTooBig,
    'googleSize' => l.shotsIssueGoogleSize,
    'googleRatio' => l.shotsIssueGoogleRatio,
    'storeChanged' => l.shotsIssueStoreChanged,
    'uploadFailed' => l.shotsIssueUploadFailed,
    'assetProcessing' => l.shotsIssueAssetProcessing,
    'partial' => l.shotsIssuePartial,
    'commitOutcomeUnknown' => l.listingHistoryUnknown,
    'editDiscarded' => l.shotsIssueEditDiscarded,
    'googleEditFailed' => l.shotsIssueGoogleEditFailed,
    _ => code,
  };
}

/// Lista de lo que hará Aplicar (o lo que lo impide).
class ShotPlanView extends StatelessWidget {
  const ShotPlanView({super.key, required this.plan, required this.shots});
  final ShotPlan plan;
  final AppScreenshots shots;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final changes = plan.changes;
    final blocked = plan.blocked;
    final upload = {for (final s in changes) ...s.toUpload};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (changes.isEmpty)
        Text(l.releaseNothing)
      else ...[
        Text(l.shotsPlanChanges(changes.length),
            style: theme.textTheme.titleSmall),
        for (final s in changes)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(
                '${shotSlotLine(l, s.slot)}: ${l.shotsPlanCounts(s.current.length, s.want.length)}'),
          ),
        if (upload.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xs),
            child: Text(l.shotsPlanUpload(upload.length)),
          ),
      ],
      if (blocked.isNotEmpty) ...[
        const SizedBox(height: DeskSpace.md),
        Text(l.releaseNotSent,
            style: theme.textTheme.titleSmall
                ?.copyWith(color: theme.colorScheme.error)),
        for (final s in blocked)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(
              '${shotSlotLine(l, s.slot)}: '
              '${s.issues.map((i) => shotIssueText(l, i, shots)).join(' · ')}',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
      ],
      if (plan.slots.any((s) => s.status == ShotSlotStatus.unchanged)) ...[
        const SizedBox(height: DeskSpace.md),
        Text(l.shotsPlanUnchanged(plan.slots
            .where((s) => s.status == ShotSlotStatus.unchanged)
            .length)),
      ],
    ]);
  }
}
