import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../l10n_locales.dart';
import '../versions/screenshots_pieces.dart' show ShotImageTile;
import 'pages_controller.dart';
import 'pages_labels.dart';

// Los diálogos de Páginas. Enseñan lo que reciben y devuelven lo que la
// persona elige.

Widget _requests(BuildContext context, Iterable<WriteRequest> all) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in all)
          Text('${r.method} ${r.url}',
              style: DeskType.technical.copyWith(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );

/// Los pasos de un plan, por página, con sus avisos y peticiones.
class PagesPlanView extends StatelessWidget {
  const PagesPlanView({super.key, required this.plan, required this.shots});
  final PagesPlan plan;
  final AppScreenshots shots;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    Widget step(PageStep s) {
      final detail = pageStepDetail(l, s);
      return Padding(
        padding: const EdgeInsets.only(top: DeskSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s.page} · ${pageStepLabel(l, s)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (detail.isNotEmpty) Text(detail),
            if (!s.ready)
              Text(pageBlockText(l, s, shots),
                  style: TextStyle(color: theme.colorScheme.error))
            else ...[
              if (s.live)
                Text(l.pagesLiveWarning('keywords'),
                    style: TextStyle(color: DeskStatus.of(context).warning)),
              if (s.shots?.toUpload.isNotEmpty ?? false)
                Text(l.shotsPlanUpload(s.shots!.toUpload.length)),
              _requests(context, s.requests),
            ],
          ],
        ),
      );
    }

    final ready = plan.steps.where((s) => s.ready).toList();
    final blocked = plan.steps.where((s) => !s.ready).toList();
    Widget heading(String t) => Padding(
        padding: const EdgeInsets.only(top: DeskSpace.md),
        child: Text(t, style: theme.textTheme.titleSmall));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plan.steps.isEmpty) Text(l.listingNothingToSend),
        if (ready.isNotEmpty) heading(l.listingPlanSend),
        for (final s in ready) step(s),
        if (blocked.isNotEmpty) heading(l.listingPlanSkipped),
        for (final s in blocked) step(s),
      ],
    );
  }
}

/// Lo que se enviaría: no envía nada.
Future<void> showPagesPlan(
        BuildContext context, PagesPlan plan, AppScreenshots shots) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('pages-plan-dialog'),
        title: Text(ctx.l10n.releaseSimulateTitle),
        content: SizedBox(
          width: 720,
          height: 480,
          child: SelectionArea(
            child: ListView(children: [
              Text(ctx.l10n.simulationNothingSent),
              PagesPlanView(plan: plan, shots: shots),
            ]),
          ),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.close)),
        ],
      ),
    );

/// La confirmación antes de enviar: true solo si la persona acepta.
Future<bool> confirmPagesPlan(BuildContext context, String appName,
        PagesPlan plan, AppScreenshots shots) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('pages-confirm-dialog'),
        title: Text(ctx.l10n.pagesConfirmTitle(appName)),
        content: SizedBox(
          width: 720,
          height: 520,
          child: SelectionArea(
            child: ListView(children: [
              Text(ctx.l10n.pagesConfirmIntro),
              PagesPlanView(plan: plan, shots: shots),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
              key: const ValueKey('pages-confirm-apply'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.l10n.apply)),
        ],
      ),
    ) ??
    false;

/// El resultado, paso a paso. [next] es lo que queda por hacer.
Future<void> showPagesResult(BuildContext context, List<PageStepResult> steps,
    {String? next, List<String> warnings = const []}) {
  final l = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final status = DeskStatus.of(ctx);
      return AlertDialog(
        key: const ValueKey('pages-result-dialog'),
        title: Text(l.pagesResultTitle),
        content: SizedBox(
          width: 640,
          child: SelectionArea(
            child: ListView(shrinkWrap: true, children: [
              for (final r in steps)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: switch (r.outcome) {
                    PageOutcome.ok => Icon(Icons.check_circle,
                        color: status.success, size: DeskSize.smallIcon),
                    PageOutcome.failed => Icon(Icons.error,
                        color: scheme.error, size: DeskSize.smallIcon),
                    PageOutcome.unknown || PageOutcome.skipped => Icon(
                        Icons.help_outline,
                        color: status.warning,
                        size: DeskSize.smallIcon),
                  },
                  title: Text('${r.step.page} · ${pageStepLabel(l, r.step)}'),
                  subtitle: r.ok
                      ? null
                      : Text([
                          if (r.outcome == PageOutcome.skipped)
                            l.pagesUnsentReason,
                          if (r.reason != null) pageReasonText(l, r.reason!),
                          if (r.error != null)
                            r.outcome == PageOutcome.unknown
                                ? l.gamesUnknown(r.error!.message)
                                : r.error!.message,
                        ].join(' · ')),
                ),
              if (next != null && steps.any((r) => r.ok))
                Padding(
                    padding: const EdgeInsets.only(top: DeskSpace.sm),
                    child: Text(next)),
              for (final w in warnings)
                Text(w, style: TextStyle(color: scheme.error)),
            ]),
          ),
        ),
        actions: [
          FilledButton(
              key: const ValueKey('pages-result-close'),
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.close)),
        ],
      );
    },
  );
}

/// Confirma una acción suelta. Sin [canSend] (demo) solo se mira.
Future<bool> confirmPageAction(
  BuildContext context, {
  required String title,
  required List<String> body,
  String? warning,
  required String action,
  required PageAction plan,
  required bool canSend,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('pages-action-dialog'),
        title: Text(title),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final b in body)
                  Padding(
                      padding: const EdgeInsets.only(bottom: DeskSpace.sm),
                      child: Text(b)),
                if (warning != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DeskSpace.sm),
                    child: Text(warning,
                        key: const ValueKey('pages-action-warning'),
                        style: TextStyle(color: DeskStatus.of(ctx).warning)),
                  ),
                Text(ctx.l10n.gamesReviewRequests,
                    style: Theme.of(ctx).textTheme.titleSmall),
                _requests(ctx, plan.steps.expand((s) => s.requests)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
              key: const ValueKey('pages-action-confirm'),
              onPressed: canSend ? () => Navigator.pop(ctx, true) : null,
              child: Text(action)),
        ],
      ),
    ) ??
    false;

// ------------------------------------------------------------------ Crear

Future<PageCreateChoice?> showCreatePage(
        BuildContext context, String appleAppId, PageCreateInfo info,
        {required bool canSend}) =>
    showDialog<PageCreateChoice>(
        context: context,
        builder: (_) => _CreateDialog(appleAppId, info, canSend));

class _CreateDialog extends StatefulWidget {
  const _CreateDialog(this.appleAppId, this.info, this.canSend);
  final String appleAppId;
  final PageCreateInfo info;
  final bool canSend;

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  final _name = TextEditingController();
  late String _locale = kAppleListingLocales.contains(widget.info.primaryLocale)
      ? widget.info.primaryLocale!
      : 'en-US';
  late String _from = widget.info.published == null ? 'blank' : 'version';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  PageSource get _source => switch (_from) {
        'blank' => BlankPageSource(_locale),
        'version' => AppVersionPageSource(
            widget.info.published!.id, widget.info.published!.version),
        final id =>
          CopyPageSource(widget.info.pages.firstWhere((p) => p.id == id)),
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final published = widget.info.published;
    final name = _name.text.trim();
    final request = createPageAction(
        widget.appleAppId, name.isEmpty ? '…' : name, _source, kPageRequests);
    return AlertDialog(
      key: const ValueKey('pages-create-dialog'),
      title: Text(l.pagesNew),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.pagesCreateIntro),
              if (published == null)
                Padding(
                  padding: const EdgeInsets.only(top: DeskSpace.xs),
                  child: Text(l.pagesNoPublished,
                      style: TextStyle(color: DeskStatus.of(context).warning)),
                ),
              const SizedBox(height: DeskSpace.md),
              TextField(
                key: const ValueKey('pages-create-name'),
                controller: _name,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: l.pagesName, helperText: l.pagesNameHelp),
              ),
              const SizedBox(height: DeskSpace.md),
              DropdownButtonFormField<String>(
                key: const ValueKey('pages-create-from'),
                isExpanded: true,
                initialValue: _from,
                decoration: InputDecoration(labelText: l.pagesCreateFrom),
                items: [
                  if (published != null)
                    DropdownMenuItem(
                        value: 'version',
                        child: Text(l.pagesFromVersion(published.version),
                            overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(
                      value: 'blank', child: Text(l.pagesFromBlank)),
                  for (final p in widget.info.pages)
                    if (p.latest != null)
                      DropdownMenuItem(
                          value: p.id,
                          child: Text(l.pagesFromPage(p.name),
                              overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _from = v ?? _from),
              ),
              const SizedBox(height: DeskSpace.md),
              if (_from == 'blank')
                DropdownButtonFormField<String>(
                  key: const ValueKey('pages-create-locale'),
                  isExpanded: true,
                  initialValue: _locale,
                  decoration: InputDecoration(labelText: l.pagesFirstLocale),
                  items: [
                    for (final x in kAppleListingLocales)
                      DropdownMenuItem(
                          value: x, child: Text(localeName(context, x))),
                  ],
                  onChanged: (v) => setState(() => _locale = v ?? _locale),
                )
              else
                Text(l.pagesCreateCompletes),
              const SizedBox(height: DeskSpace.md),
              Text(l.gamesReviewRequests,
                  style: Theme.of(context).textTheme.titleSmall),
              _requests(context, request.steps.single.requests),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('pages-create-confirm'),
            onPressed: name.isEmpty || !widget.canSend
                ? null
                : () => Navigator.pop(context, (name: name, source: _source)),
            child: Text(l.pagesCreate)),
      ],
    );
  }
}

// --------------------------------------------------------------- Revisión

Future<GameReviewTarget?> showPageReview(BuildContext context,
        String appleAppId, CustomPage page, List<GameReviewTarget> options,
        {required bool canSend}) =>
    showDialog<GameReviewTarget>(
        context: context,
        builder: (_) => _ReviewDialog(appleAppId, page, options, canSend));

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog(this.appleAppId, this.page, this.options, this.canSend);
  final String appleAppId;
  final CustomPage page;
  final List<GameReviewTarget> options;
  final bool canSend;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late GameReviewTarget _target = widget.options.first;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String name(GameReviewTarget t) {
      final d = t.draft;
      return d == null
          ? l.gamesReviewCreate('iOS')
          : l.gamesReviewExisting('iOS', d.appVersion ?? 'none', d.itemCount);
    }

    return AlertDialog(
      key: const ValueKey('pages-review-dialog'),
      title: Text(l.pagesReviewTitle(widget.page.name)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.pagesReviewIntro),
              const SizedBox(height: DeskSpace.md),
              if (widget.options.length == 1)
                Text('${l.gamesReviewTarget}: ${name(_target)}')
              else
                DropdownButtonFormField<String>(
                  key: const ValueKey('pages-review-target'),
                  isExpanded: true,
                  initialValue: _target.id,
                  decoration: InputDecoration(labelText: l.gamesReviewTarget),
                  items: [
                    for (final o in widget.options)
                      DropdownMenuItem(
                          value: o.id,
                          child:
                              Text(name(o), overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (id) => setState(() =>
                      _target = widget.options.firstWhere((o) => o.id == id)),
                ),
              const SizedBox(height: DeskSpace.md),
              Text(l.gamesReviewRequests,
                  style: Theme.of(context).textTheme.titleSmall),
              _requests(
                  context,
                  pageReviewAction(widget.appleAppId, widget.page, _target,
                          kPageRequests)
                      .steps
                      .expand((s) => s.requests)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('pages-review-confirm'),
            onPressed: widget.canSend && _target.room > 0
                ? () => Navigator.pop(context, _target)
                : null,
            child: Text(l.pagesReviewAdd)),
      ],
    );
  }
}

// ------------------------------------------------------- Listas para elegir

/// Elige palabras clave. Devuelve las marcadas, o null si se cancela.
Future<Set<String>?> pickPageKeywords(
    BuildContext context, List<String> words, Set<String> selected) {
  final on = {...selected};
  return showDialog<Set<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        key: const ValueKey('pages-keywords-dialog'),
        title: Text(ctx.l10n.pagesKeywords),
        content: SizedBox(
          width: 420,
          height: 420,
          child: ListView(children: [
            Text(ctx.l10n.pagesKeywordsHelp),
            const SizedBox(height: DeskSpace.sm),
            for (final w in words)
              CheckboxListTile(
                key: ValueKey('pages-keyword-$w'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: on.contains(w),
                title: Text(w),
                onChanged: (v) =>
                    setState(() => v == true ? on.add(w) : on.remove(w)),
              ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
              key: const ValueKey('pages-keywords-ok'),
              onPressed: () => Navigator.pop(ctx, on),
              child: Text(ctx.l10n.pagesKeywordsOk)),
        ],
      ),
    ),
  );
}

/// Elige imágenes de la biblioteca que sirven para [group].
Future<List<String>?> pickPageImages(BuildContext context, LinkedApp app,
    AppScreenshots shots, AppleShotGroup group) {
  final fitting = [
    for (final i in shots.library)
      if (appleImageIssues(i, group).isEmpty) i
  ];
  final on = <String>[];
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        key: const ValueKey('pages-images-dialog'),
        title: Text(ctx.l10n.shotsLibrary),
        content: SizedBox(
          width: 640,
          height: 460,
          child: SingleChildScrollView(
            child: fitting.isEmpty
                ? Text(ctx.l10n.shotsLibraryNoFit)
                : Wrap(
                    spacing: DeskSpace.sm,
                    runSpacing: DeskSpace.sm,
                    children: [
                      for (final i in fitting)
                        ShotImageTile(
                          app: app,
                          image: i,
                          highlight: on.contains(i.id),
                          actions: [
                            Checkbox(
                              key: ValueKey('pages-image-${i.id}'),
                              semanticLabel: i.fileName,
                              value: on.contains(i.id),
                              onChanged: (v) => setState(() =>
                                  v == true ? on.add(i.id) : on.remove(i.id)),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
              key: const ValueKey('pages-images-ok'),
              onPressed: on.isEmpty ? null : () => Navigator.pop(ctx, on),
              child: Text(ctx.l10n.listingAddLocaleAction)),
        ],
      ),
    ),
  );
}
