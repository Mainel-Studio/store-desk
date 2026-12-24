import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../overview/estimate_provider.dart';

/// Fila de la tarjeta de Google Play que activa la estimación de descargas
/// recientes con Firebase (spec estimacion-firebase). Usa la misma cuenta de
/// servicio, así que no es otra conexión.
class FirebaseEstimateRow extends ConsumerStatefulWidget {
  const FirebaseEstimateRow({super.key, required this.email});

  /// La cuenta de servicio, a la que hay que dar acceso en Analytics.
  final String email;

  @override
  ConsumerState<FirebaseEstimateRow> createState() =>
      _FirebaseEstimateRowState();
}

class _FirebaseEstimateRowState extends ConsumerState<FirebaseEstimateRow> {
  bool _busy = false;

  /// La búsqueda acabó bien y ninguna app coincide.
  bool _none = false;

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _none = false;
    });
    try {
      final notifier = ref.read(firstOpensProvider.notifier);
      await notifier.connect();
      if (mounted) {
        setState(() => _none = ref.read(firstOpensProvider).value == null);
      }
    } catch (_) {
      // El fallo se ve debajo: queda en [firstOpensErrorProvider].
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final opens = ref.watch(firstOpensProvider).value;
    final error = ref.watch(firstOpensErrorProvider);
    final apps = ref.watch(localDataProvider).value?.apps ?? const [];
    final names = [
      for (final a in apps)
        if ([
          for (final store in kEstimatedStores)
            if (hasFirstOpens(opens, a, store)) store.label,
        ]
            case final stores when stores.isNotEmpty)
          '${a.name} (${stores.join(', ')})',
    ];
    final on = opens != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DeskRow(
          title: l.firebaseEstimate,
          subtitle: !on
              ? l.firebaseEstimateHelp
              : names.isEmpty
                  ? l.firebaseEstimateNoApps
                  : l.firebaseEstimateOn(names.join(', ')),
          trailing:
              Wrap(spacing: DeskSpace.xs, runSpacing: DeskSpace.xs, children: [
            if (on)
              TextButton(
                key: const ValueKey('firebase-estimate-off'),
                onPressed: _busy
                    ? null
                    : () => ref.read(firstOpensProvider.notifier).disconnect(),
                child: Text(l.firebaseEstimateTurnOff),
              ),
            if (!on)
              TextButton(
                key: const ValueKey('firebase-estimate-copy'),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: widget.email));
                  messenger.showSnackBar(
                      SnackBar(content: Text(l.firebaseEstimateEmailCopied)));
                },
                child: Text(l.firebaseEstimateCopyEmail),
              ),
            OutlinedButton(
              key: const ValueKey('firebase-estimate-connect'),
              onPressed: _busy ? null : _connect,
              child: Text(_busy
                  ? l.testing
                  : on
                      ? l.firebaseEstimateCheck
                      : l.firebaseEstimateTurnOn),
            ),
          ]),
        ),
        if (!_busy && (error != null || _none))
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.md, 0, DeskSpace.md, DeskSpace.sm),
            // Seleccionable: el error de Google trae el enlace para activar
            // la API que falte.
            child: SelectableText(
                error == null ? l.firebaseEstimateNoApps : errorText(l, error),
                style: theme.textTheme.bodySmall?.copyWith(
                    color: error == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.error)),
          ),
      ],
    );
  }
}
