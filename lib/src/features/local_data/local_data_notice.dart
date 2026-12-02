import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/local/local_store.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// Aviso sobre todo el contenido cuando los datos locales no se cargaron
/// bien: archivo ilegible, entradas saltadas o error al leer. Nunca se
/// empieza vacío en silencio (principios 9 y 17).
class LocalDataNotice extends ConsumerStatefulWidget {
  const LocalDataNotice({super.key});

  @override
  ConsumerState<LocalDataNotice> createState() => _LocalDataNoticeState();
}

class _LocalDataNoticeState extends ConsumerState<LocalDataNotice> {
  /// Aviso que la persona cerró; uno nuevo vuelve a mostrarse.
  LocalLoadIssue? _dismissed;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(localDataProvider);
    final l = context.l10n;
    final String text;
    LocalLoadIssue? issue;
    if (state.hasError && !state.hasValue) {
      // Sin cierre: mientras siga así no se guarda nada.
      text = l.localDataLoadError(errorText(l, state.error!));
    } else {
      issue = state.hasValue ? ref.read(localStoreProvider).loadIssue : null;
      if (issue == null || identical(issue, _dismissed)) {
        return const SizedBox.shrink();
      }
      text = switch (issue.problem) {
        LocalLoadProblem.unreadable =>
          l.localDataUnreadable(issue.detail ?? '', issue.backupPath),
        LocalLoadProblem.skippedEntries => l.localDataSkipped(
            issue.skipped.length, issue.skipped.join(', '), issue.backupPath),
      };
    }
    final cs = Theme.of(context).colorScheme;
    final shown = issue;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
            DeskSpace.xl, DeskSpace.md, DeskSpace.xl, 0),
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.md, vertical: DeskSpace.sm),
        decoration: BoxDecoration(
            color: cs.errorContainer,
            borderRadius: BorderRadius.circular(DeskRadius.lg)),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
          const SizedBox(width: DeskSpace.sm),
          Expanded(
            child: SelectableText(text,
                style: TextStyle(color: cs.onErrorContainer)),
          ),
          if (shown != null)
            TextButton(
              onPressed: () => setState(() => _dismissed = shown),
              child: Text(l.close),
            ),
        ]),
      ),
    );
  }
}
