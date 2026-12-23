import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

/// Los archivos de un ZIP en memoria, por su ruta. Lanza [FormatException]
/// si no es un ZIP, está roto o, descomprimido, pasa de [maxBytes]: un ZIP
/// pequeño puede esconder uno enorme.
Map<String, Uint8List> readZip(Uint8List zip, {required int maxBytes}) {
  final b = ByteData.sublistView(zip);
  int u16(int i) => b.getUint16(i, Endian.little);
  int u32(int i) => b.getUint32(i, Endian.little);
  try {
    var end = zip.length - 22;
    while (end >= 0 && u32(end) != 0x06054b50) {
      end--;
    }
    if (end < 0) throw const FormatException('no es un zip');
    final entries = u16(end + 10);
    var p = u32(end + 16);
    final out = <String, Uint8List>{};
    var left = maxBytes;
    for (var n = 0; n < entries; n++) {
      if (u32(p) != 0x02014b50) throw const FormatException('zip roto');
      final method = u16(p + 10);
      final compressed = u32(p + 20);
      final nameLength = u16(p + 28);
      final local = u32(p + 42);
      final name = utf8.decode(
          Uint8List.sublistView(zip, p + 46, p + 46 + nameLength),
          allowMalformed: true);
      p += 46 + nameLength + u16(p + 30) + u16(p + 32);
      if (name.endsWith('/')) continue;
      if (u32(local) != 0x04034b50) {
        throw const FormatException('cabecera local rota');
      }
      final start = local + 30 + u16(local + 26) + u16(local + 28);
      final data = Uint8List.sublistView(zip, start, start + compressed);
      final sink = _Limited(left);
      switch (method) {
        case 0:
          sink.add(data);
        case 8:
          ZLibDecoder(raw: true).startChunkedConversion(sink)
            ..add(data)
            ..close();
        default:
          throw const FormatException('compresión desconocida');
      }
      out[name] = sink.bytes.takeBytes();
      left -= out[name]!.length;
    }
    return out;
  } on RangeError {
    throw const FormatException('zip cortado');
  }
}

/// Junta lo descomprimido y se para al pasar del límite.
class _Limited implements Sink<List<int>> {
  _Limited(this.left);
  int left;
  final bytes = BytesBuilder();

  @override
  void add(List<int> data) {
    left -= data.length;
    if (left < 0) throw const FormatException('zip demasiado grande');
    bytes.add(data);
  }

  @override
  void close() {}
}
