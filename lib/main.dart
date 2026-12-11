import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'src/workspace.dart';

/// Nivel de la traza en la consola, con `--dart-define=STORE_DESK_LOG=...`:
/// un nivel general (`finest`, `fine`/`debug`, `info`, `warning`, `off`) y,
/// si se quiere, niveles por área: `info,http=fine,sync=finest`. Las áreas
/// son `sync`, `reports`, `http` y `app`. Sin valor: `fine` en depuración y
/// `warning` en las versiones publicadas.
const _logSpec = String.fromEnvironment('STORE_DESK_LOG');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureDeskLogging(
      spec: _logSpec,
      fallback: kDebugMode ? Level.FINE : Level.WARNING,
      sink: debugPrint);
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'JetBrainsMono']) {
      final notice = await rootBundle.loadString('assets/fonts/$font-OFL.txt');
      yield LicenseEntryWithLineBreaks([font], notice);
    }
  });
  runApp(const StoreDeskWorkspace());
}
