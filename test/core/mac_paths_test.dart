import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Dónde están los datos de la app de macOS (FTD admob-historico-cli). La app
// va en sandbox: guarda en su contenedor. La CLI y el MCP, que corren fuera,
// tienen que leer ese contenedor; la app, dentro, ya tiene HOME apuntando a él.

const _home = '/Users/m';
const _container = '/Users/m/Library/Containers/com.mainelstudio.store-desk';
const _inside = '$_container/Data';

void main() {
  test('desde la CLI, con la app instalada, lee el contenedor de la app', () {
    expect(
        storeDeskSupportDir(_home, exists: (p) => p == _container),
        '$_inside/Library/Application Support/com.mainelstudio.store-desk');
  });

  test('dentro de la app (HOME ya es el contenedor) no lo duplica', () {
    expect(storeDeskSupportDir(_inside, exists: (_) => false),
        '$_inside/Library/Application Support/com.mainelstudio.store-desk');
    expect(storeDeskSupportDir('$_inside/', exists: (_) => false),
        '$_inside/Library/Application Support/com.mainelstudio.store-desk');
  });

  test('sin contenedor (compilación sin sandbox), la carpeta de siempre', () {
    expect(storeDeskSupportDir(_home, exists: (_) => false),
        '/Users/m/Library/Application Support/com.mainelstudio.store-desk');
  });
}
