import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../../core/core_text.dart';
import '../../core/releases.dart';

/// Lee lo que hace falta de un Android App Bundle (.aab) sin abrirlo entero:
/// el paquete, el versionCode y el versionName del manifiesto del módulo
/// `base`, el tamaño y el SHA-256 del archivo.
///
/// Un .aab es un zip; su manifiesto (`base/manifest/AndroidManifest.xml`) va
/// en el formato protobuf de aapt2 (`XmlNode` de `Resources.proto`).
Future<GoogleBundleFile> inspectAab(String path) async {
  final file = File(path);
  final name = path.split(RegExp(r'[/\\]')).last;
  final RandomAccessFile raf;
  try {
    raf = await file.open();
  } on FileSystemException {
    throw CoreFormatException(CoreText(CoreCode.googleBundleMissing, [path]));
  }
  final Uint8List manifest;
  final int size;
  try {
    size = await raf.length();
    manifest = await _zipEntry(raf, size, kAabManifestPath) ??
        (throw CoreFormatException(
            CoreText(CoreCode.googleBundleUnreadable, [name])));
  } on FormatException catch (e) {
    if (e is CoreFormatException) rethrow;
    throw CoreFormatException(
        CoreText(CoreCode.googleBundleUnreadable, [name]));
  } finally {
    await raf.close();
  }
  final attrs = manifestAttributes(manifest);
  final pkg = attrs['package'];
  final code = attrs['versionCode'];
  if (pkg == null ||
      pkg.isEmpty ||
      code == null ||
      int.tryParse(code) == null) {
    throw CoreFormatException(
        CoreText(CoreCode.googleBundleUnreadable, [name]));
  }
  final digest = await sha256.bind(file.openRead()).first;
  return GoogleBundleFile(
    path: path,
    packageName: pkg,
    versionCode: code,
    versionName: attrs['versionName'],
    size: size,
    sha256: digest.toString(),
  );
}

/// Dónde está el manifiesto del módulo base dentro del .aab.
const kAabManifestPath = 'base/manifest/AndroidManifest.xml';

// ------------------------------------------------------------------ Zip

/// Contenido de [entryName] en el zip abierto en [raf]; null si no está.
Future<Uint8List?> _zipEntry(
    RandomAccessFile raf, int size, String entryName) async {
  // Fin del directorio central: en los últimos 22 bytes + comentario.
  final tailLen = size < 65557 ? size : 65557;
  await raf.setPosition(size - tailLen);
  final tail = await raf.read(tailLen);
  var eocd = -1;
  for (var i = tail.length - 22; i >= 0; i--) {
    if (_u32(tail, i) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('no es un zip');
  var entries = _u16(tail, eocd + 10);
  var cdSize = _u32(tail, eocd + 12);
  var cdOffset = _u32(tail, eocd + 16);
  if (cdOffset == 0xffffffff || entries == 0xffff) {
    // Zip64: el registro de fin de zip64 va justo antes de su localizador.
    final loc = eocd - 20;
    if (loc < 0 || _u32(tail, loc) != 0x07064b50) {
      throw const FormatException('zip64 sin localizador');
    }
    final recOffset = _u64(tail, loc + 8);
    await raf.setPosition(recOffset);
    final rec = await raf.read(56);
    if (rec.length < 56 || _u32(rec, 0) != 0x06064b50) {
      throw const FormatException('zip64 sin registro');
    }
    entries = _u64(rec, 32);
    cdSize = _u64(rec, 40);
    cdOffset = _u64(rec, 48);
  }
  if (cdOffset + cdSize > size) throw const FormatException('zip cortado');
  await raf.setPosition(cdOffset);
  final cd = await raf.read(cdSize);
  var p = 0;
  for (var n = 0; n < entries && p + 46 <= cd.length; n++) {
    if (_u32(cd, p) != 0x02014b50) throw const FormatException('zip roto');
    final method = _u16(cd, p + 10);
    var compSize = _u32(cd, p + 20);
    final nameLen = _u16(cd, p + 28);
    final extraLen = _u16(cd, p + 30);
    final commentLen = _u16(cd, p + 32);
    var localOffset = _u32(cd, p + 42);
    final entry =
        utf8.decode(cd.sublist(p + 46, p + 46 + nameLen), allowMalformed: true);
    if (entry == entryName) {
      if (compSize == 0xffffffff || localOffset == 0xffffffff) {
        // Tamaños de zip64 en el campo extra 0x0001, en este orden.
        var e = p + 46 + nameLen;
        final end = e + extraLen;
        while (e + 4 <= end) {
          final id = _u16(cd, e);
          final len = _u16(cd, e + 2);
          if (id == 1) {
            var q = e + 4;
            if (_u32(cd, p + 24) == 0xffffffff) q += 8; // sin comprimir
            if (compSize == 0xffffffff) {
              compSize = _u64(cd, q);
              q += 8;
            }
            if (localOffset == 0xffffffff) localOffset = _u64(cd, q);
          }
          e += 4 + len;
        }
      }
      await raf.setPosition(localOffset);
      final local = await raf.read(30);
      if (local.length < 30 || _u32(local, 0) != 0x04034b50) {
        throw const FormatException('cabecera local rota');
      }
      final skip = 30 + _u16(local, 26) + _u16(local, 28);
      await raf.setPosition(localOffset + skip);
      final data = await raf.read(compSize);
      return switch (method) {
        0 => data,
        8 => Uint8List.fromList(ZLibDecoder(raw: true).convert(data)),
        _ => throw const FormatException('compresión desconocida'),
      };
    }
    p += 46 + nameLen + extraLen + commentLen;
  }
  return null;
}

int _u16(List<int> b, int i) => b[i] | (b[i + 1] << 8);
int _u32(List<int> b, int i) =>
    b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24);
int _u64(List<int> b, int i) => _u32(b, i) + _u32(b, i + 4) * 0x100000000;

// ------------------------------------------------------------- Protobuf

/// Atributos de la etiqueta raíz (`<manifest>`) de un manifiesto en formato
/// protobuf de aapt2, por nombre sin espacio de nombres: `package`,
/// `versionCode`, `versionName`...
///
/// `XmlNode { XmlElement element = 1; }`,
/// `XmlElement { string name = 3; repeated XmlAttribute attribute = 4; }`,
/// `XmlAttribute { string name = 2; string value = 3; Item compiled_item = 6; }`,
/// `Item { Primitive prim = 7; }`,
/// `Primitive { int32 int_decimal_value = 6; uint32 int_hexadecimal_value = 7; }`.
Map<String, String> manifestAttributes(List<int> bytes) {
  final element = _fields(bytes).where((f) => f.$1 == 1).firstOrNull?.$2;
  if (element is! List<int>) throw const FormatException('sin elemento');
  final out = <String, String>{};
  for (final (field, value) in _fields(element)) {
    if (field != 4 || value is! List<int>) continue;
    String? name;
    String? text;
    int? number;
    for (final (af, av) in _fields(value)) {
      if (af == 2 && av is List<int>) name = utf8.decode(av);
      if (af == 3 && av is List<int>) text = utf8.decode(av);
      if (af == 6 && av is List<int>) number = _primitiveInt(av);
    }
    if (name == null) continue;
    final v = (text != null && text.isNotEmpty) ? text : number?.toString();
    if (v != null) out[name] = v;
  }
  return out;
}

int? _primitiveInt(List<int> item) {
  for (final (f, v) in _fields(item)) {
    if (f != 7 || v is! List<int>) continue;
    for (final (pf, pv) in _fields(v)) {
      if ((pf == 6 || pf == 7) && pv is int) return pv.toSigned(32);
    }
  }
  return null;
}

/// Campos de un mensaje protobuf: (número, valor). Los varint y los fijos
/// dan un int; los delimitados, sus bytes.
Iterable<(int, Object)> _fields(List<int> b) sync* {
  var i = 0;
  (int, int) varint() {
    var result = 0;
    var shift = 0;
    while (true) {
      if (i >= b.length || shift > 63) {
        throw const FormatException('varint cortado');
      }
      final byte = b[i++];
      result |= (byte & 0x7f) << shift;
      if (byte & 0x80 == 0) return (result, i);
      shift += 7;
    }
  }

  while (i < b.length) {
    final (key, _) = varint();
    final field = key >> 3;
    switch (key & 7) {
      case 0:
        yield (field, varint().$1);
      case 1:
        if (i + 8 > b.length) throw const FormatException('fijo cortado');
        yield (field, _u64(b, i));
        i += 8;
      case 2:
        final (len, _) = varint();
        if (len < 0 || i + len > b.length) {
          throw const FormatException('campo cortado');
        }
        yield (field, b.sublist(i, i + len));
        i += len;
      case 5:
        if (i + 4 > b.length) throw const FormatException('fijo cortado');
        yield (field, _u32(b, i));
        i += 4;
      default:
        throw const FormatException('tipo protobuf desconocido');
    }
  }
}
