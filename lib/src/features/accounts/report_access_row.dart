import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show LocalData, ReportAccess, ReportLibrary;

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../local_repositories.dart';
import '../../providers.dart';
import '../overview/overview_provider.dart';

/// Lo último que dijo «Guardar y comprobar» en esta sesión, por cuenta
/// (`apple` o `google`). Solo para la píldora de la cabecera de la cuenta:
/// no se guarda ni se vuelve a comprobar solo.
final reportAccessResultProvider = NotifierProvider<
    ValueState<Map<String, ReportAccess>>,
    Map<String, ReportAccess>>(() => ValueState(const {}));

/// Campo de un acceso a informes del Resumen (número de vendedor o bucket)
/// con «Guardar y comprobar» (CA-12). No es un secreto: va a los datos
/// locales, no al llavero.
class ReportAccessRow extends ConsumerStatefulWidget {
  const ReportAccessRow({
    super.key,
    required this.title,
    required this.help,
    required this.fieldKey,
    required this.read,
    required this.write,
    required this.normalize,
    required this.isValid,
    required this.invalidMessage,
    required this.check,
    this.clearCopy,
    this.accessKey,
  });

  final String title, help;
  final Key fieldKey;

  /// El valor guardado.
  final String? Function(LocalData) read;

  /// Los datos con el valor nuevo (null lo borra).
  final LocalData Function(LocalData, String?) write;

  /// Limpia lo escrito; null si queda vacío.
  final String? Function(String) normalize;

  /// Si el valor limpio tiene la forma esperada. Uno que no la tiene no se
  /// guarda ni se envía.
  final bool Function(String) isValid;

  /// Qué decir cuando el valor no tiene la forma esperada.
  final String Function(AppLocalizations) invalidMessage;

  /// Comprueba el acceso; null si la cuenta no está conectada.
  final Future<ReportAccess> Function(String value)? Function(WidgetRef) check;

  /// Forgets the local copy of this account's reports (spec
  /// cache-informes-tiendas). Null hides the button.
  final Future<void> Function(ReportLibrary library, String value)? clearCopy;

  /// Cuenta de este acceso en [reportAccessResultProvider]; null no lo anota.
  final String? accessKey;

  @override
  ConsumerState<ReportAccessRow> createState() => _ReportAccessRowState();
}

class _ReportAccessRowState extends ConsumerState<ReportAccessRow> {
  late final _field = TextEditingController(
      text:
          widget.read(ref.read(localDataProvider).value ?? const LocalData()) ??
              '');
  String Function(AppLocalizations)? _status;
  bool _busy = false;

  /// Si la persona ya escribió algo (no basta con tocar el campo).
  bool _edited = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// Anota (o borra, con null) el resultado para la cabecera de la cuenta.
  void _remember(ReportAccess? result) {
    final key = widget.accessKey;
    if (key == null) return;
    final notifier = ref.read(reportAccessResultProvider.notifier);
    final next = {...notifier.value};
    if (result == null) {
      next.remove(key);
    } else {
      next[key] = result;
    }
    notifier.value = next;
  }

  Future<void> _saveAndCheck() async {
    if (_busy) return;
    final value = widget.normalize(_field.text);
    if (value != null && !widget.isValid(value)) {
      setState(() => _status = widget.invalidMessage);
      return;
    }
    _field.text = value ?? '';
    final previous =
        widget.read(ref.read(localDataProvider).value ?? const LocalData());
    final library = ref.read(reportLibraryProvider);
    setState(() {
      _busy = true;
      _status = (l) => l.testing;
    });
    try {
      try {
        await ref
            .read(settingsStoreProvider)
            .setReportAccess((d) => widget.write(d, value));
      } catch (e) {
        if (mounted) {
          setState(() => _status = (l) => l.reportsSaveFailed(errorText(l, e)));
        }
        return;
      }
      // Another account, or none: the previous account's copy goes (Manel,
      // 2026-12-08). The same account keeps it.
      if (widget.clearCopy case final clear?
          when previous != null && previous != value) {
        await clear(library, previous);
        if (mounted) ref.invalidate(metricsHistoryProvider);
      }
      if (!mounted) return;
      _remember(null);
      if (value == null) {
        setState(() => _status = (l) => l.reportsCleared);
        return;
      }
      final check = widget.check(ref);
      if (check == null) {
        setState(() => _status = (l) => l.reportsSavedNoAccount);
        return;
      }
      final result = await check(value);
      if (!mounted) return;
      _remember(result);
      setState(() => _status = switch (result) {
            ReportAccess.ok => (l) => l.reportsOk,
            ReportAccess.noRecentReports => (l) => l.reportsNoRecent,
            ReportAccess.noPermission => (l) => l.reportsNoPermission,
          });
    } catch (e) {
      if (mounted) {
        setState(() => _status = (l) => l.reportsCheckFailed(errorText(l, e)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearCopy() async {
    final clear = widget.clearCopy;
    final saved =
        widget.read(ref.read(localDataProvider).value ?? const LocalData());
    if (clear == null || saved == null || _busy) return;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.reportCopyClearTitle),
        content: SizedBox(width: 420, child: Text(l.reportCopyClearBody)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          FilledButton(
              key: const ValueKey('confirm-clear-report-copy'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await clear(ref.read(reportLibraryProvider), saved);
      // El histórico de la cuenta se borró con la copia: se descarga de nuevo.
      ref.invalidate(metricsHistoryProvider);
      if (mounted) setState(() => _status = (l) => l.reportCopyCleared);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final hasSaved =
        widget.read(ref.watch(localDataProvider).value ?? const LocalData()) !=
            null;
    // Si Cuentas se abrió antes de cargar los datos, el campo toma el valor
    // guardado al llegar (sin pisar lo que ya se haya escrito).
    ref.listen(localDataProvider, (_, next) {
      final saved = next.value == null ? null : widget.read(next.value!);
      if (!_edited && saved != null && _field.text.isEmpty) {
        _field.text = saved;
      }
    });
    final row = DeskRow(
      title: widget.title,
      subtitle:
          _status == null ? widget.help : '${widget.help}\n${_status!(l)}',
      trailing:
          Wrap(spacing: DeskSpace.xs, runSpacing: DeskSpace.xs, children: [
        SizedBox(
          width: 220,
          child: TextField(
            key: widget.fieldKey,
            controller: _field,
            style: DeskType.technical,
            decoration: InputDecoration(hintText: widget.title),
            onChanged: (_) => _edited = true,
            onSubmitted: (_) => _busy ? null : _saveAndCheck(),
          ),
        ),
        OutlinedButton(
          onPressed: _busy ? null : _saveAndCheck,
          child: Text(l.reportsCheck),
        ),
      ]),
    );
    if (widget.clearCopy == null || !hasSaved) return row;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      row,
      DeskRow(
        title: l.reportCopyTitle,
        subtitle: l.reportCopyHelp,
        trailing: TextButton(
          onPressed: _busy ? null : _clearCopy,
          child: Text(l.reportCopyClear),
        ),
      ),
    ]);
  }
}
