import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk/src/data/local/shot_library.dart';

import '../support/test_images.dart';

// Biblioteca propia de imágenes de capturas (gestion-de-versiones, fase 5).

void main() {
  late Directory dir;
  late ShotLibrary lib;
  final now = DateTime.utc(2026, 12, 10);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('shots');
    lib = ShotLibrary(baseDir: () async => dir);
  });
  tearDown(() => dir.delete(recursive: true));

  test('copia la imagen con su sha256 y la vuelve a leer', () async {
    final png = testPng(1290, 2796, pad: 50);
    final img = await lib.add('app/1', 'uno.png', png, now);
    expect(img.id, hasLength(64));
    expect((img.format, img.width, img.height, img.fileSize),
        ('png', 1290, 2796, png.length));
    final f = await lib.file('app/1', img);
    expect(f.path, endsWith('/library/app_1/${img.id}.png'));
    expect(await lib.bytes('app/1', img), png);

    // La misma imagen otra vez: mismo id, sin duplicar el archivo.
    final again = await lib.add('app/1', 'otra.png', png, now);
    expect(again.id, img.id);
    expect(Directory('${dir.path}/library/app_1').listSync(), hasLength(1));

    await lib.remove('app/1', img);
    expect(await f.exists(), isFalse);
  });

  test('rechaza lo que no es PNG ni JPEG', () async {
    expect(
        () =>
            lib.add('a', 'x.gif', Uint8List.fromList('GIF89a'.codeUnits), now),
        throwsA(isA<NotAnImage>()));
  });

  test('si la copia cambia, no se usa', () async {
    final img = await lib.add('a', 'j.jpg', testJpeg(1080, 1920), now);
    expect(img.format, 'jpeg');
    await (await lib.file('a', img)).writeAsBytes([1, 2, 3]);
    expect(() => lib.bytes('a', img), throwsStateError);
  });
}
