import 'api_exception.dart';
import 'core_text.dart';

/// Si ahora solo se puede leer (modo consulta). Se pregunta en cada envío,
/// así que cambiar el modo no obliga a crear otro cliente.
typedef ViewOnlyCheck = bool Function();

/// Lanza si [viewOnly] dice que solo se puede leer y [method] escribe. Lo
/// llaman los clientes de las tiendas antes de enviar un cambio: es la
/// última barrera, aunque una pantalla deje una acción a la vista.
void ensureCanWrite(ViewOnlyCheck? viewOnly, String method) {
  if (method == 'GET' || !(viewOnly?.call() ?? false)) return;
  throw ApiException.coded(0, const CoreText(CoreCode.viewOnly));
}
