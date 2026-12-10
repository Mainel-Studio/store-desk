import 'dart:typed_data';

// Cabeceras mínimas de PNG y JPEG para probar medidas sin ficheros reales.
// Solo lo que lee `readImageHeader`; no son imágenes que se puedan pintar.

Uint8List _be32(int v) => Uint8List.fromList(
    [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]);

Uint8List _chunk(String type, List<int> data) => Uint8List.fromList([
      ..._be32(data.length),
      ...type.codeUnits,
      ...data,
      0, 0, 0, 0, // CRC: no se comprueba
    ]);

/// PNG de [w]×[h]. [alpha]: tipo de color 6; [trns]: bloque de transparencia.
/// [pad] añade bytes para simular el tamaño del fichero.
Uint8List testPng(int w, int h,
        {bool alpha = false, bool trns = false, int pad = 0}) =>
    Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      ..._chunk('IHDR', [..._be32(w), ..._be32(h), 8, alpha ? 6 : 2, 0, 0, 0]),
      if (trns) ..._chunk('tRNS', [0, 0, 0, 0, 0, 0]),
      ..._chunk('IDAT', List.filled(4 + pad, 0)),
      ..._chunk('IEND', const []),
    ]);

/// JPEG de [w]×[h] (APP0 y SOF0).
Uint8List testJpeg(int w, int h) => Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      0x00,
      0x10,
      ...'JFIF'.codeUnits,
      0,
      1,
      1,
      0,
      0,
      1,
      0,
      1,
      0,
      0,
      0xFF,
      0xC0,
      0x00,
      0x11,
      8,
      (h >> 8) & 255,
      h & 255,
      (w >> 8) & 255,
      w & 255,
      3,
      1,
      0x22,
      0,
      2,
      0x11,
      1,
      3,
      0x11,
      1,
      0xFF,
      0xD9,
    ]);
