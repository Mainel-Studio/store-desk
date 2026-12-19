import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/demo/demo_data.dart';
import 'providers.dart';

/// Composes the desktop app with the providers for the active workspace.
class StoreDeskWorkspace extends StatefulWidget {
  const StoreDeskWorkspace({super.key, this.liveOverrides = const []});

  final List<Override> liveOverrides;

  @override
  State<StoreDeskWorkspace> createState() => _StoreDeskWorkspaceState();
}

class _StoreDeskWorkspaceState extends State<StoreDeskWorkspace> {
  late final _live = ProviderContainer(retry: noRetry, overrides: [
    ...widget.liveOverrides,
    demoControlsProvider.overrideWithValue((active: false, change: _setDemo)),
  ]);
  List<Override>? _demo;

  void _setDemo(bool active) {
    if (active == (_demo != null)) return;
    setState(() {
      _demo = active
          ? [
              ...demoOverrides(),
              demoControlsProvider.overrideWithValue(
                (active: true, change: _setDemo),
              ),
            ]
          : null;
    });
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final demo = _demo;
    if (demo == null) {
      return UncontrolledProviderScope(
        container: _live,
        child: const StoreDeskApp(),
      );
    }
    return ProviderScope(
        retry: noRetry, overrides: demo, child: const StoreDeskApp());
  }
}
