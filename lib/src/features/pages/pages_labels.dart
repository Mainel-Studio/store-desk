import 'package:store_desk_core/store_desk_core.dart';

import '../../l10n.dart';
import '../versions/screenshots_labels.dart' show shotIssueText;

// Los textos de Páginas: estados, pasos y motivos.

/// El estado de una página: el de su última versión y, si hay otra a la
/// vista, que la hay.
String pageStateLabel(AppLocalizations l, CustomPage p) {
  final latest = p.latest;
  if (latest == null) return l.pagesState('none');
  if (latest.approved) return l.pagesState(p.visible ? 'live' : 'hidden');
  final state = l.pagesState(latest.state);
  return p.published ? l.pagesStateWithLive(state) : state;
}

/// «Texto promocional · es-ES».
String pageStepLabel(AppLocalizations l, PageStep s) => [
      l.pagesStep(s.kind.name),
      if (s.locale != null) s.locale!,
      if (s.shots != null) s.shots!.slot.slot,
    ].join(' · ');

/// Lo que cambia: «antes → después», las palabras o cuántas capturas.
String pageStepDetail(AppLocalizations l, PageStep s) {
  String or(String v) => v.isEmpty ? '—' : v;
  return switch (s.kind) {
    PageStepKind.name ||
    PageStepKind.deepLink ||
    PageStepKind.promo =>
      '${or(s.from)} → ${or(s.to)}',
    PageStepKind.locale => s.to,
    PageStepKind.addKeywords ||
    PageStepKind.removeKeywords =>
      s.words.join(', '),
    PageStepKind.shots => l.pagesShotsChange(
        '${s.shots!.current.length}', '${s.shots!.want.length}'),
    PageStepKind.visible => l.pagesVisible(s.to),
    _ => '',
  };
}

/// Por qué no se envía un paso.
String pageBlockText(AppLocalizations l, PageStep s, AppScreenshots shots) =>
    s.block == PageBlock.shots
        ? s.shots!.issues.map((i) => shotIssueText(l, i, shots)).join(' · ')
        : l.pagesBlock(s.block!.name);

/// El motivo de un resultado. Los códigos se traducen; lo demás es de la
/// tienda y va tal cual.
String pageReasonText(AppLocalizations l, String reason) => reason
    .split(' · ')
    .map((r) => switch (r) {
          'noLocale' || 'noImageId' => l.pagesBlock(r),
          _ => shotIssueText(l, r, AppScreenshots()),
        })
    .join(' · ');

/// Una línea del historial.
String pageHistoryLine(AppLocalizations l, Map<String, dynamic> d) {
  final step = '${d['step']}';
  final after = '${d['after'] ?? ''}';
  return [
    '${d['title'] ?? ''}',
    step == 'visible' ? l.pagesVisible(after) : l.pagesStep(step),
    if (d['locale'] != null) '${d['locale']}',
    if (d['slot'] != null) ...[
      '${d['slot']}',
      l.pagesShotsChange('${d['before']}', after),
    ],
    if (d['words'] != null) '${d['words']}',
    if (const {'name', 'deepLink', 'promo'}.contains(step))
      '${d['before'] ?? '—'} → ${d['after'] ?? '—'}',
  ].where((x) => x.isNotEmpty).join(' · ');
}
