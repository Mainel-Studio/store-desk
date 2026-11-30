import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/accounts/accounts_page.dart';
import 'features/apps/apps_page.dart';
import 'features/history/history_page.dart';
import 'features/settings/settings_page.dart';
import 'providers.dart';

class StoreDeskApp extends StatelessWidget {
  const StoreDeskApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
          useMaterial3: true,
          brightness: b,
          colorSchemeSeed: const Color(0xFF2B5CD8),
          visualDensity: VisualDensity.compact,
        );
    return MaterialApp(
      title: 'Store Desk',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const _Shell(),
    );
  }
}

class _Shell extends ConsumerStatefulWidget {
  const _Shell();
  @override
  ConsumerState<_Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<_Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final creds = ref.watch(credentialsProvider);
    final noKeys = creds.hasValue &&
        creds.value!.apple == null &&
        creds.value!.google == null;
    final pages = const [
      AppsPage(),
      AccountsPage(),
      HistoryPage(),
      SettingsPage()
    ];
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Icon(Icons.storefront, size: 28),
            ),
            destinations: [
              const NavigationRailDestination(
                  icon: Icon(Icons.apps), label: Text('Apps')),
              NavigationRailDestination(
                icon: Badge(
                    isLabelVisible: noKeys,
                    child: const Icon(Icons.key_outlined)),
                label: const Text('Cuentas'),
              ),
              const NavigationRailDestination(
                  icon: Icon(Icons.history), label: Text('Historial')),
              const NavigationRailDestination(
                  icon: Icon(Icons.tune), label: Text('Ajustes')),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ],
      ),
    );
  }
}
