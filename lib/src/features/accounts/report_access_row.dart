import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show LocalData, ReportAccess;

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';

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

  @override
  ConsumerState<ReportAccessRow> createState() => _ReportAccessRowState();
}

class _ReportAccessRowState extends ConsumerState<ReportAccessRow> {
  late final _field = TextEditingController(
      text: widget.read(
              ref.read(localDataProvider).valueOrNull ?? const LocalData()) ??
          '');
  String Function(AppLocalizations)? _status;
  bool _busy = false;
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _field.addListener(() => _edited = true);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _saveAndCheck() async {
    if (_busy) return;
    final value = widget.normalize(_field.text);
    if (value != null && !widget.isValid(value)) {
      setState(() => _status = widget.invalidMessage);
      return;
    }
    _field.text = value ?? '';
    setState(() {
      _busy = true;
      _status = (l) => l.testing;
    });
    try {
      try {
        await ref
            .read(localDataProvider.notifier)
            .mutateOrRevert((d) => widget.write(d, value));
      } catch (e) {
        if (mounted) {
          setState(() => _status = (l) => l.reportsSaveFailed(errorText(l, e)));
        }
        return;
      }
      if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Si Cuentas se abrió antes de cargar los datos, el campo toma el valor
    // guardado al llegar (sin pisar lo que ya se haya escrito).
    ref.listen(localDataProvider, (_, next) {
      final saved = next.valueOrNull == null ? null : widget.read(next.value!);
      if (!_edited && saved != null && _field.text.isEmpty) {
        _field.text = saved;
        _edited = false;
      }
    });
    return DeskRow(
      title: widget.title,
      subtitle:
          _status == null ? widget.help : '${widget.help}\n${_status!(l)}',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 220,
          child: TextField(
            key: widget.fieldKey,
            controller: _field,
            style: DeskType.technical,
            decoration: InputDecoration(hintText: widget.title),
            onSubmitted: (_) => _busy ? null : _saveAndCheck(),
          ),
        ),
        const SizedBox(width: DeskSpace.xs),
        OutlinedButton(
          onPressed: _busy ? null : _saveAndCheck,
          child: Text(l.reportsCheck),
        ),
      ]),
    );
  }
}
