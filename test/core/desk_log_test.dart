import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

void main() {
  group('parseDeskLogSpec', () {
    test('sin valor usa el nivel por defecto', () {
      final c = parseDeskLogSpec('', fallback: Level.WARNING);
      expect(c.root, Level.WARNING);
      expect(c.areas, isEmpty);
    });

    test('nivel general y niveles por área', () {
      final c = parseDeskLogSpec(' INFO , http=fine,sync = finest');
      expect(c.root, Level.INFO);
      expect(c.areas, {'http': Level.FINE, 'sync': Level.FINEST});
    });

    test('debug equivale a fine y lo desconocido se ignora', () {
      final c =
          parseDeskLogSpec('debug,nada,x=raro,=fine', fallback: Level.OFF);
      expect(c.root, Level.FINE);
      expect(c.areas, isEmpty);
    });
  });

  group('configureDeskLogging', () {
    tearDown(() => configureDeskLogging(spec: 'off', sink: (_) {}));

    test('filtra por nivel general y por área', () {
      final lines = <String>[];
      configureDeskLogging(spec: 'warning,http=fine', sink: lines.add);
      deskLogger('sync').info('oculto');
      deskLogger('sync').warning('visible');
      deskLogger('http').fine('GET algo -> 200');
      deskLogger('http').finer('oculto');
      expect(lines, hasLength(2));
      expect(lines[0], contains('WARNING [sync] visible'));
      expect(lines[1], contains('FINE    [http] GET algo -> 200'));
    });

    test('incluye el error', () {
      final lines = <String>[];
      configureDeskLogging(spec: 'info', sink: lines.add);
      deskLogger('app').warning('falló', StateError('x'));
      expect(lines.single, contains('error: Bad state: x'));
    });

    test('sin configurar no se escribe nada fuera de Store Desk', () {
      final lines = <String>[];
      configureDeskLogging(spec: 'all', sink: lines.add);
      Logger('otro').severe('ajeno');
      expect(lines, isEmpty);
    });
  });

  test('logUri tapa los parámetros sensibles y quita el usuario', () {
    final uri = Uri.parse('https://user:pw@storage.googleapis.com/storage/v1/b/'
        'pubsite_prod_1/o?prefix=stats/&pageToken=abc&access_token=s3cr3t'
        '#frag');
    final text = logUri(uri);
    expect(
        text,
        'storage.googleapis.com/storage/v1/b/pubsite_prod_1/o?prefix=stats/'
        '&pageToken=***&access_token=***');
    expect(text, isNot(contains('s3cr3t')));
    expect(text, isNot(contains('pw')));
  });
}
