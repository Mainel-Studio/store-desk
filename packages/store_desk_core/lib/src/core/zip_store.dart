import 'dart:typed_data';

/// Un ZIP sin comprimir (método «stored»), lo justo para subir paquetes e
/// imágenes a Partner Center: los MSIX ya van comprimidos, así que
/// comprimirlos otra vez no ahorra nada. Sin ZIP64: cada fichero y el total
/// tienen que caber en 4 GiB.
Uint8List storedZip(Map<String, List<int>> files, {DateTime? at}) {
  final when = at ?? DateTime(2026, 1, 1);
  final dosTime = (when.hour << 11) | (when.minute << 5) | (when.second ~/ 2);
  final dosDate =
      ((when.year - 1980).clamp(0, 127) << 9) | (when.month << 5) | when.day;
  final out = BytesBuilder(copy: false);
  final central = BytesBuilder(copy: false);
  var offset = 0;
  void u16(BytesBuilder b, int v) => b.add([v & 0xff, (v >> 8) & 0xff]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);

  for (final e in files.entries) {
    final name = Uint8List.fromList(
        e.key.codeUnits.any((c) => c > 0x7f) ? _utf8(e.key) : e.key.codeUnits);
    final data = e.value;
    if (data.length >= 0xffffffff || offset >= 0xffffffff) {
      throw ArgumentError('El ZIP pasaría de 4 GiB (${e.key}).');
    }
    final crc = crc32(data);
    final local = BytesBuilder(copy: false);
    u32(local, 0x04034b50);
    u16(local, 20); // versión necesaria
    u16(local, 0x0800); // nombres en UTF-8
    u16(local, 0); // sin comprimir
    u16(local, dosTime);
    u16(local, dosDate);
    u32(local, crc);
    u32(local, data.length);
    u32(local, data.length);
    u16(local, name.length);
    u16(local, 0);
    local.add(name);
    final header = local.takeBytes();
    out
      ..add(header)
      ..add(data);

    u32(central, 0x02014b50);
    u16(central, 20); // hecho por
    u16(central, 20);
    u16(central, 0x0800);
    u16(central, 0);
    u16(central, dosTime);
    u16(central, dosDate);
    u32(central, crc);
    u32(central, data.length);
    u32(central, data.length);
    u16(central, name.length);
    u16(central, 0); // extra
    u16(central, 0); // comentario
    u16(central, 0); // disco
    u16(central, 0); // atributos internos
    u32(central, 0); // atributos externos
    u32(central, offset);
    central.add(name);
    offset += header.length + data.length;
  }
  final dir = central.takeBytes();
  out.add(dir);
  final end = BytesBuilder(copy: false);
  u32(end, 0x06054b50);
  u16(end, 0);
  u16(end, 0);
  u16(end, files.length);
  u16(end, files.length);
  u32(end, dir.length);
  u32(end, offset);
  u16(end, 0);
  out.add(end.takeBytes());
  return out.takeBytes();
}

List<int> _utf8(String s) {
  final out = <int>[];
  for (final r in s.runes) {
    if (r < 0x80) {
      out.add(r);
    } else if (r < 0x800) {
      out.addAll([0xc0 | (r >> 6), 0x80 | (r & 0x3f)]);
    } else if (r < 0x10000) {
      out.addAll(
          [0xe0 | (r >> 12), 0x80 | ((r >> 6) & 0x3f), 0x80 | (r & 0x3f)]);
    } else {
      out.addAll([
        0xf0 | (r >> 18),
        0x80 | ((r >> 12) & 0x3f),
        0x80 | ((r >> 6) & 0x3f),
        0x80 | (r & 0x3f)
      ]);
    }
  }
  return out;
}

final Uint32List _crcTable = () {
  final t = Uint32List(256);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
    }
    t[n] = c;
  }
  return t;
}();

/// CRC-32 (IEEE 802.3), el que pide el formato ZIP.
int crc32(List<int> data) {
  var c = 0xffffffff;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xff] ^ (c >> 8);
  }
  return (c ^ 0xffffffff) & 0xffffffff;
}
