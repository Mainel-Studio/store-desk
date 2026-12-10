import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../l10n.dart';
import 'store_theme.dart';

/// Texto de las unidades: «12 de 30 imágenes».
typedef WriteUnitsText = String Function(int done, int total);

/// Línea de qué se envía ahora: «App Store · es-ES · iPhone 6,9"».
typedef WriteDetailText = String? Function(WriteProgress p);

/// «1:05» o «1:02:03».
String formatProgressDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Barra de avance real de un envío: %, unidades, lote, qué se envía,
/// tiempo transcurrido y estimación del que falta.
class WriteProgressView extends StatefulWidget {
  const WriteProgressView({
    super.key,
    required this.progress,
    required this.units,
    this.title,
    this.detail,
    this.note,
    this.clock,
  });

  final ValueListenable<WriteProgress?> progress;
  final WriteUnitsText units;
  final String? title;
  final WriteDetailText? detail;
  final String? note;

  /// Reloj del tiempo transcurrido; los tests lo sustituyen.
  final Stopwatch? clock;

  @override
  State<WriteProgressView> createState() => _WriteProgressViewState();
}

class _WriteProgressViewState extends State<WriteProgressView> {
  late final Stopwatch _clock = widget.clock ?? (Stopwatch()..start());
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // El tiempo corre aunque la tienda tarde en responder.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    widget.progress.addListener(_onProgress);
  }

  /// Al llegar al 100 % el reloj se para.
  void _onProgress() {
    final p = widget.progress.value;
    if (p != null && p.total > 0 && p.done >= p.total) {
      _clock.stop();
      _tick?.cancel();
    }
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onProgress);
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ValueListenableBuilder<WriteProgress?>(
      valueListenable: widget.progress,
      builder: (context, p, _) {
        final elapsed = _clock.elapsed;
        final fraction = p?.fraction;
        final remaining =
            fraction == null ? null : estimateRemaining(elapsed, fraction);
        final detail = p == null ? null : widget.detail?.call(p);
        final pct = fraction == null ? null : (fraction * 100).floor();
        return Column(
          key: const Key('write-progress'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.title != null) ...[
              Text(widget.title!, style: theme.textTheme.titleMedium),
              const SizedBox(height: DeskSpace.md),
            ],
            LinearProgressIndicator(
              key: const Key('write-progress-bar'),
              value: p == null || p.total == 0 ? null : fraction,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: DeskSpace.sm),
            Row(children: [
              Text(pct == null ? '' : '$pct %',
                  key: const Key('write-progress-percent'),
                  style: theme.textTheme.titleSmall),
              const Spacer(),
              if (p != null && p.total > 0)
                Text(widget.units(p.done, p.total),
                    key: const Key('write-progress-units')),
            ]),
            if (p?.batch != null && p?.batches != null && p!.batches! > 1)
              Text(l.writeProgressBatch(p.batch!, p.batches!), style: muted),
            if (detail != null && detail.isNotEmpty)
              Text(detail,
                  key: const Key('write-progress-detail'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            const SizedBox(height: DeskSpace.sm),
            Text(
              [
                l.writeProgressElapsed(formatProgressDuration(elapsed)),
                remaining == null
                    ? l.writeProgressEstimating
                    : l.writeProgressRemaining(
                        formatProgressDuration(remaining)),
              ].join(' · '),
              key: const Key('write-progress-time'),
              style: muted,
            ),
            if (widget.note != null) ...[
              const SizedBox(height: DeskSpace.sm),
              Text(widget.note!, style: muted),
            ],
            Text(l.writeProgressRetryNote, style: muted),
          ],
        );
      },
    );
  }
}

/// Muestra un diálogo que no se puede cerrar con [WriteProgressView]
/// mientras corre [work], que avisa del avance con la función que recibe.
Future<T> runWithWriteProgress<T>(
  BuildContext context, {
  required String title,
  required WriteUnitsText units,
  WriteDetailText? detail,
  String? note,
  required Future<T> Function(WriteProgressFn report) work,
}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final progress = ValueNotifier<WriteProgress?>(null);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: SizedBox(
          width: 460,
          child: WriteProgressView(
            progress: progress,
            title: title,
            units: units,
            detail: detail,
            note: note,
          ),
        ),
      ),
    ),
  ));
  try {
    return await work((p) => progress.value = p);
  } finally {
    // [progress] no se libera: el diálogo aún lo escucha mientras se cierra.
    nav.pop();
  }
}
