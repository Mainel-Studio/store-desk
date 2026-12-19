// «Sincronizar claves con iCloud» (Manel, 2026-12-19): con la opción
// activada en un dispositivo, sus claves van al Llavero de iCloud y las leen
// los demás Mac, iPhone e iPad con el mismo Apple ID que también la activen.
// Para permisos distintos en cada dispositivo: cuentas distintas y la opción
// apagada.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../credential_writer.dart';
import '../../design_system/desk_layout.dart';
import '../../l10n.dart';
import '../../providers.dart';

/// Solo existe en macOS e iOS (Windows guarda las claves con DPAPI).
final icloudSyncSupportedProvider = Provider<bool>((ref) =>
    (Platform.isMacOS || Platform.isIOS) && !ref.watch(demoModeProvider));

/// Leer y cambiar la opción en el dispositivo (sustituible en tests).
final icloudSyncStoreProvider = Provider<
    ({Future<bool> Function() read, Future<void> Function(bool) write})>(
  (ref) =>
      (read: CredentialWriter.syncEnabled, write: CredentialWriter.setSync),
);

final icloudSyncProvider =
    AsyncNotifierProvider<IcloudSyncNotifier, bool>(IcloudSyncNotifier.new);

class IcloudSyncNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.read(icloudSyncStoreProvider).read();

  /// Cambia la opción y vuelve a leer las credenciales, que pueden ser otras
  /// (al activarla, mandan las ya sincronizadas).
  Future<void> set(bool on) async {
    await ref.read(icloudSyncStoreProvider).write(on);
    state = AsyncData(on);
    ref.invalidate(credentialsProvider);
  }
}

class IcloudSyncCard extends ConsumerStatefulWidget {
  const IcloudSyncCard({super.key});

  @override
  ConsumerState<IcloudSyncCard> createState() => _IcloudSyncCardState();
}

class _IcloudSyncCardState extends ConsumerState<IcloudSyncCard> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(on ? l.icloudSyncOnTitle : l.icloudSyncOffTitle),
        content: SingleChildScrollView(
            child: Text(on ? l.icloudSyncOnBody : l.icloudSyncOffBody)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(on ? l.icloudSyncOnConfirm : l.icloudSyncOffConfirm)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(icloudSyncProvider.notifier).set(on);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.icloudSyncFailed)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sync = ref.watch(icloudSyncProvider);
    final on = sync.value ?? false;
    return DeskGroup(
      children: [
        DeskRow(
          title: l.icloudSyncTitle,
          subtitle: on ? l.icloudSyncOnHelp : l.icloudSyncOffHelp,
          trailing: Switch(
            value: on,
            onChanged: _busy || !sync.hasValue ? null : _toggle,
          ),
        ),
      ],
    );
  }
}
