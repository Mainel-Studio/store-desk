import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/countries.dart';
import '../../data/local/local_store.dart';
import '../../providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _plr = TextEditingController();
  final _fx = TextEditingController();
  final _rv = TextEditingController();
  bool _filled = false;
  String? _msg;

  @override
  void dispose() {
    _plr.dispose();
    _fx.dispose();
    _rv.dispose();
    super.dispose();
  }

  void _fill(LocalData d) {
    _plr.text = kCountries
        .map((c) => '${c.iso2};${d.plrOverrides[c.iso2] ?? c.plr}')
        .join('\n');
    final fx = {...kFallbackFx, ...d.fxOverrides};
    _fx.text = (fx.keys.toList()..sort())
        .where((k) => k != 'USD')
        .map((k) => '$k;${fx[k]}')
        .join('\n');
    _rv.text = d.googleRegionsVersion;
    _filled = true;
  }

  Map<String, double> _parse(String text) {
    final out = <String, double>{};
    for (final line in text.split('\n')) {
      final parts = line.split(';');
      if (parts.length < 2) continue;
      final v = double.tryParse(parts[1].trim().replaceAll(',', '.'));
      if (v != null && v > 0) out[parts[0].trim().toUpperCase()] = v;
    }
    return out;
  }

  Future<void> _saveData() async {
    final plr = _parse(_plr.text);
    final fx = _parse(_fx.text);
    final plrOverrides = <String, double>{};
    for (final c in kCountries) {
      final v = plr[c.iso2];
      if (v != null && (v - c.plr).abs() > 1e-9) plrOverrides[c.iso2] = v;
    }
    final fxOverrides = <String, double>{};
    fx.forEach((k, v) {
      if (kFallbackFx[k] == null || (kFallbackFx[k]! - v).abs() > 1e-9) {
        fxOverrides[k] = v;
      }
    });
    await ref.read(localDataProvider.notifier).mutate((d) => d.copyWith(
          plrOverrides: plrOverrides,
          fxOverrides: fxOverrides,
          googleRegionsVersion:
              _rv.text.trim().isEmpty ? '2022/02' : _rv.text.trim(),
        ));
    setState(() => _msg =
        'Guardado: ${plrOverrides.length} índices y ${fxOverrides.length} tipos de cambio personalizados.');
  }

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(localDataProvider).valueOrNull;
    if (local == null) return const Center(child: CircularProgressIndicator());
    if (!_filled) _fill(local);
    final notifier = ref.read(localDataProvider.notifier);
    final mono =
        Theme.of(context).textTheme.bodySmall?.copyWith(fontFamily: 'Menlo');

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Ajustes', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Usar los tipos de cambio de cada tienda'),
          subtitle: const Text(
              'Apple: equivalencias de sus puntos de precio (incluyen impuestos). '
              'Google: su conversión oficial desde US\$. Si se desactiva, se usan los de abajo.'),
          value: local.useStoreFx,
          onChanged: (v) => notifier.mutate((d) => d.copyWith(useStoreFx: v)),
        ),
        SwitchListTile(
          title: const Text(
              'Mantener el precio a los suscriptores actuales de Apple'),
          subtitle: const Text(
              'Si se desactiva, las bajadas se aplican a todos y las subidas piden consentimiento.'),
          value: local.preserveCurrentSubscribers,
          onChanged: (v) =>
              notifier.mutate((d) => d.copyWith(preserveCurrentSubscribers: v)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 320,
          child: TextField(
            controller: _rv,
            decoration: const InputDecoration(
              labelText: 'Versión de regiones de Google Play',
              helperText:
                  'regionsVersion.version. Cámbiala si Google pide una más reciente.',
            ),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(spacing: 24, runSpacing: 24, children: [
          SizedBox(
            width: 320,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Índice de nivel de precios por país',
                  style: Theme.of(context).textTheme.titleMedium),
              const Text('ISO;valor, con EE. UU. = 1'),
              const SizedBox(height: 8),
              TextField(
                  controller: _plr,
                  maxLines: 18,
                  style: mono,
                  decoration:
                      const InputDecoration(border: OutlineInputBorder())),
            ]),
          ),
          SizedBox(
            width: 320,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tipos de cambio de respaldo',
                  style: Theme.of(context).textTheme.titleMedium),
              const Text('MONEDA;unidades por 1 US\$'),
              const SizedBox(height: 8),
              TextField(
                  controller: _fx,
                  maxLines: 18,
                  style: mono,
                  decoration:
                      const InputDecoration(border: OutlineInputBorder())),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 12, children: [
          FilledButton(
              onPressed: _saveData, child: const Text('Guardar datos')),
          OutlinedButton(
            onPressed: () => setState(() => _fill(const LocalData())),
            child: const Text('Restaurar valores por defecto'),
          ),
          OutlinedButton(
            onPressed: () async {
              final json = await ref.read(localStoreProvider).exportJson(local);
              await Clipboard.setData(ClipboardData(text: json));
              if (mounted) {
                setState(
                    () => _msg = 'Copia de seguridad copiada al portapapeles.');
              }
            },
            child: const Text('Copiar copia de seguridad'),
          ),
        ]),
        if (_msg != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg!)),
      ],
    );
  }
}
