// Imágenes del modo demo: iconos de las apps y capturas de ejemplo para
// Capturas e imágenes. Se pintan en Dart, sin red ni ficheros del
// repositorio, y se guardan como PNG en una carpeta temporal propia de la
// demo (nunca en la biblioteca real de capturas).
//
// Las capturas se pintan a un sexto u octavo de su tamaño: en la app solo se
// ven como miniaturas. Sus medidas declaradas en la biblioteca son las de la tienda,
// para que los grupos de App Store y Google Play las den por buenas.

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Color RGB como entero 0xRRGGBB.
typedef DemoRgb = int;

/// Lienzo RGB mínimo con rectángulos, rectángulos redondeados y círculos.
class _Raster {
  _Raster(this.width, this.height) : rgb = Uint8List(width * height * 3);

  final int width, height;
  final Uint8List rgb;

  void _put(int x, int y, DemoRgb c) {
    if (x < 0 || y < 0 || x >= width || y >= height) return;
    final i = (y * width + x) * 3;
    rgb[i] = (c >> 16) & 255;
    rgb[i + 1] = (c >> 8) & 255;
    rgb[i + 2] = c & 255;
  }

  void fill(DemoRgb c) => rect(0, 0, width, height, c);

  void rect(num x, num y, num w, num h, DemoRgb c) {
    final x0 = x.round().clamp(0, width), x1 = (x + w).round().clamp(0, width);
    final y0 = y.round().clamp(0, height),
        y1 = (y + h).round().clamp(0, height);
    for (var j = y0; j < y1; j++) {
      for (var i = x0; i < x1; i++) {
        _put(i, j, c);
      }
    }
  }

  void roundRect(num x, num y, num w, num h, num r, DemoRgb c) {
    final rr = r.toDouble().clamp(0, w < h ? w / 2 : h / 2);
    final x0 = x.round(), x1 = (x + w).round();
    final y0 = y.round(), y1 = (y + h).round();
    for (var j = y0; j < y1; j++) {
      if (j < 0 || j >= height) continue;
      final dy = j + .5 < y0 + rr
          ? y0 + rr - (j + .5)
          : j + .5 > y1 - rr
              ? (j + .5) - (y1 - rr)
              : 0.0;
      for (var i = x0; i < x1; i++) {
        final dx = i + .5 < x0 + rr
            ? x0 + rr - (i + .5)
            : i + .5 > x1 - rr
                ? (i + .5) - (x1 - rr)
                : 0.0;
        if (dx * dx + dy * dy <= rr * rr) _put(i, j, c);
      }
    }
  }

  void circle(num cx, num cy, num r, DemoRgb c) =>
      roundRect(cx - r, cy - r, 2 * r, 2 * r, r, c);

  /// PNG sin compresión de filtros (tipo 0), color RGB de 8 bits.
  Uint8List png() {
    final raw = BytesBuilder(copy: false);
    final row = width * 3;
    for (var y = 0; y < height; y++) {
      raw.addByte(0);
      raw.add(Uint8List.sublistView(rgb, y * row, (y + 1) * row));
    }
    final out = BytesBuilder(copy: false)
      ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    void chunk(String type, List<int> data) {
      final body = Uint8List.fromList([...type.codeUnits, ...data]);
      out
        ..add(_be32(data.length))
        ..add(body)
        ..add(_be32(_crc32(body)));
    }

    chunk('IHDR', [..._be32(width), ..._be32(height), 8, 2, 0, 0, 0]);
    chunk('IDAT', ZLibCodec(level: 6).encode(raw.takeBytes()));
    chunk('IEND', const []);
    return out.takeBytes();
  }
}

List<int> _be32(int v) =>
    [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}

DemoRgb _mix(DemoRgb a, DemoRgb b, double t) {
  int ch(int s) =>
      (((a >> s) & 255) * (1 - t) + ((b >> s) & 255) * t).round() & 255;
  return (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

const _white = 0xFFFFFF;
const _ink = 0x1C1B22;

/// Icono de app: fondo sólido del color de la app y una figura blanca.
Uint8List demoIconPng(DemoRgb color, int glyph, {int size = 256}) {
  final r = _Raster(size, size)..fill(color);
  final s = size.toDouble();
  switch (glyph % 4) {
    case 0: // Notas: una hoja con renglones.
      r.roundRect(s * .26, s * .2, s * .48, s * .6, s * .06, _white);
      for (var i = 0; i < 4; i++) {
        r.roundRect(s * .33, s * (.32 + i * .11), s * (i == 3 ? .2 : .34),
            s * .04, s * .02, _mix(color, _white, .35));
      }
    case 1: // Enfoque: diana.
      r.circle(s / 2, s / 2, s * .3, _white);
      r.circle(s / 2, s / 2, s * .21, color);
      r.circle(s / 2, s / 2, s * .12, _white);
    case 2: // Hábitos: tres círculos de progreso.
      for (var i = 0; i < 3; i++) {
        r.circle(s * (.28 + i * .22), s / 2, s * .085, _white);
      }
      r.roundRect(s * .2, s * .68, s * .6, s * .06, s * .03, _white);
    default: // Presupuesto: barras.
      for (var i = 0; i < 4; i++) {
        final h = s * (.18 + i * .1);
        r.roundRect(
            s * (.22 + i * .15), s * .76 - h, s * .1, h, s * .03, _white);
      }
  }
  return r.png();
}

/// Una pantalla de ejemplo: fondo del color de la app, dos líneas de
/// titular y un dispositivo con una interfaz sencilla. [variant] cambia lo
/// que enseña el dispositivo; [tint] distingue idiomas sin texto.
Uint8List _shotPng(int w, int h, DemoRgb color, int variant, double tint) {
  final bg = _mix(color, _white, tint);
  final r = _Raster(w, h)..fill(bg);
  final landscape = w > h;
  final unit = (landscape ? h : w) / 100;
  // Titular.
  r.roundRect(w * .12, h * .06, w * .76, unit * 6, unit * 3, _white);
  r.roundRect(w * .24, h * .06 + unit * 9, w * .52, unit * 4, unit * 2,
      _mix(bg, _white, .55));
  // Dispositivo.
  final dx = landscape ? w * .22 : w * .12;
  final dy = landscape ? h * .3 : h * .2;
  final dw = w - 2 * dx;
  final dh = h - dy + unit * 10;
  r.roundRect(dx, dy, dw, dh, unit * 9, _ink);
  final sx = dx + unit * 2.5, sy = dy + unit * 2.5;
  final sw = dw - unit * 5, sh = dh - unit * 5;
  r.roundRect(sx, sy, sw, sh, unit * 7, 0xF6F5FA);
  r.rect(sx, sy + unit * 7, sw, unit * 12, color);
  r.roundRect(
      sx + unit * 5, sy + unit * 11, sw * .45, unit * 3.5, unit * 1.7, _white);
  final top = sy + unit * 24;
  final pad = unit * 5;
  switch (variant % 4) {
    case 0: // Lista de tarjetas.
      for (var i = 0; i < 6; i++) {
        final y = top + i * unit * 15;
        r.roundRect(sx + pad, y, sw - 2 * pad, unit * 12, unit * 3, _white);
        r.circle(sx + pad + unit * 6, y + unit * 6, unit * 3,
            _mix(color, _white, .3 + i * .08));
        r.roundRect(sx + pad + unit * 12, y + unit * 3, sw * .45, unit * 2.4,
            unit * 1.2, 0xC9C6D4);
        r.roundRect(sx + pad + unit * 12, y + unit * 7, sw * .3, unit * 2,
            unit * 1, 0xE2E0EA);
      }
    case 1: // Gráfico de barras.
      r.roundRect(sx + pad, top, sw - 2 * pad, unit * 46, unit * 4, _white);
      for (var i = 0; i < 7; i++) {
        final bh = unit * (10 + ((i * 37) % 28));
        r.roundRect(
            sx + pad + unit * (5 + i * ((sw / unit - 2 * pad / unit - 10) / 7)),
            top + unit * 40 - bh,
            unit * 5,
            bh,
            unit * 1.5,
            i == 5 ? color : _mix(color, _white, .55));
      }
      for (var i = 0; i < 3; i++) {
        r.roundRect(sx + pad, top + unit * (52 + i * 14), sw - 2 * pad,
            unit * 11, unit * 3, _white);
      }
    case 2: // Cuadrícula.
      final cw = (sw - 3 * pad) / 2;
      for (var i = 0; i < 6; i++) {
        r.roundRect(sx + pad + (i % 2) * (cw + pad), top + (i ~/ 2) * unit * 30,
            cw, unit * 26, unit * 4, i == 0 ? color : _white);
      }
    default: // Detalle con un círculo de progreso.
      r.circle(sx + sw / 2, top + unit * 22, unit * 20, color);
      r.circle(sx + sw / 2, top + unit * 22, unit * 14, 0xF6F5FA);
      for (var i = 0; i < 4; i++) {
        r.roundRect(sx + pad, top + unit * (50 + i * 10), sw - 2 * pad,
            unit * 7, unit * 2, _white);
      }
  }
  return r.png();
}

/// Gráfico destacado de Google Play (1024×500).
Uint8List _featurePng(DemoRgb color, int glyph) {
  final r = _Raster(512, 250)..fill(color);
  r.roundRect(60, 65, 120, 120, 28, _mix(color, _white, .25));
  r.roundRect(80, 85, 80, 80, 18, _white);
  r.roundRect(220, 90, 220, 26, 13, _white);
  r.roundRect(220, 132, 160, 18, 9, _mix(color, _white, .5));
  if (glyph.isOdd) r.circle(450, 200, 30, _mix(color, _white, .15));
  return r.png();
}

/// Una imagen de la biblioteca de la demo: su ficha y dónde está el PNG.
class DemoImage {
  DemoImage(this.image, this.file);
  final LibraryImage image;
  final File file;

  /// URL que la miniatura de la tienda sabe pintar sin red.
  String get uri => file.uri.toString();
}

/// Carpeta de las imágenes de la demo. Se borra al salir del proceso del
/// sistema, nunca la usa el espacio habitual.
Directory demoImagesDir() =>
    Directory('${Directory.systemTemp.path}/store_desk_demo');

/// Pinta (o reutiliza) una imagen y la deja donde la busca la biblioteca de
/// la demo: `<carpeta>/library/<appId>/<sha256>.png`.
DemoImage _store(String appId, String fileName, int width, int height,
    Uint8List Function() paint, DateTime addedAt) {
  final bytes = paint();
  final id = sha256.convert(bytes).toString();
  final file = File('${demoImagesDir().path}/library/$appId/$id.png');
  if (!file.existsSync()) {
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes, flush: true);
  }
  return DemoImage(
    LibraryImage(
      id: id,
      fileName: fileName,
      format: 'png',
      width: width,
      height: height,
      // Tamaño plausible de la imagen a tamaño real.
      fileSize: width * height ~/ 3,
      hasAlpha: false,
      addedAt: addedAt,
    ),
    file,
  );
}

/// Las imágenes de una app en la demo, por tipo y orden.
class DemoShotSet {
  DemoShotSet({
    required this.iphone,
    required this.ipad,
    required this.android,
    required this.feature,
  });

  /// iPhone 6,3" (1206×2622), una por idioma y pantalla.
  final Map<String, List<DemoImage>> iphone;

  /// iPad 13" (2064×2752).
  final Map<String, List<DemoImage>> ipad;

  /// Teléfono Android (1080×1920).
  final Map<String, List<DemoImage>> android;

  /// Gráfico destacado (1024×500), uno por app.
  final DemoImage feature;

  List<LibraryImage> get library => [
        for (final m in [iphone, ipad, android])
          for (final list in m.values)
            for (final i in list) i.image,
        feature.image,
      ];
}

final _sets = <String, DemoShotSet>{};

/// Las capturas de ejemplo de [appId] en [locales]. Se pintan la primera
/// vez y se reutilizan durante la sesión.
DemoShotSet demoShotSet(String appId, DemoRgb color, int glyph,
    List<String> locales, DateTime now) {
  final key = '$appId|${locales.join(',')}';
  return _sets[key] ??= () {
    Map<String, List<DemoImage>> kind(String prefix, int w, int h, int count,
            {required int scale}) =>
        {
          for (final (li, locale) in locales.indexed)
            locale: [
              for (var i = 0; i < count; i++)
                _store(
                    appId,
                    '$prefix-$locale-${i + 1}.png',
                    w,
                    h,
                    () => _shotPng(
                        w ~/ scale, h ~/ scale, color, i + glyph, li * .06),
                    now.subtract(Duration(days: 6 - i))),
            ],
        };
    return DemoShotSet(
      iphone: kind('iphone', 1206, 2622, 4, scale: 6),
      ipad: kind('ipad', 2064, 2752, 3, scale: 8),
      android: kind('android', 1080, 1920, 4, scale: 6),
      feature: _store(
          appId,
          'feature-graphic.png',
          1024,
          500,
          () => _featurePng(color, glyph),
          now.subtract(const Duration(days: 9))),
    );
  }();
}
