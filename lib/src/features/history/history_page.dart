import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/countries.dart';
import '../../domain/models.dart';
import '../../providers.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(localDataProvider).valueOrNull?.history ??
        const <HistoryEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text('Historial de cambios',
              style: Theme.of(context).textTheme.headlineMedium),
        ),
        Expanded(
          child: history.isEmpty
              ? const Center(
                  child: Text('Aún no has aplicado cambios de precio.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: history.length,
                  itemBuilder: (_, i) {
                    final h = history[i];
                    final date = '${h.date.day}/${h.date.month}/${h.date.year} '
                        '${h.date.hour.toString().padLeft(2, '0')}:${h.date.minute.toString().padLeft(2, '0')}';
                    return ExpansionTile(
                      leading: Icon(
                          h.store == Store.apple ? Icons.apple : Icons.android),
                      title: Text(h.productName),
                      subtitle: Text(
                          '$date · ${h.changed} cambiados${h.failed > 0 ? ' · ${h.failed} con error' : ''}'),
                      children: [
                        for (final d in h.details)
                          ListTile(
                            dense: true,
                            leading: Icon(
                                d['ok'] == true
                                    ? Icons.check
                                    : Icons.error_outline,
                                size: 18),
                            title: Text(d['type'] == 'discount'
                                ? 'Descuento ${d['action'] == 'remove' ? 'retirado' : 'creado'}'
                                    '${d['percent'] != null ? ' −${d['percent']} %' : ''}'
                                : countryByIso2('${d['iso2']}')?.name ??
                                    '${d['iso2']}'),
                            subtitle: d['error'] != null
                                ? Text('${d['error']}')
                                : null,
                            trailing: Text(d['type'] == 'discount'
                                ? '${d['start'] ?? '—'} → ${d['end'] ?? '—'}'
                                : '${d['from'] ?? '—'} → ${d['to'] ?? '—'} ${d['currency'] ?? ''}'),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
