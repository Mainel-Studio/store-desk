import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

/// Un archivo con dos apps, historial y un borrador; [badDraft] estropea el
/// borrador de `a2` (un número donde va un objeto).
Map<String, dynamic> _file({bool badDraft = false}) {
  final good = LocalData(
    apps: const [
      LinkedApp(id: 'a1', name: 'Uno'),
      LinkedApp(id: 'a2', name: 'Dos'),
    ],
    history: [
      HistoryEntry(
        date: DateTime.utc(2026, 12, 1),
        appId: 'a1',
        productKey: 'k',
        productName: 'P',
        store: Store.apple,
        changed: 1,
        failed: 0,
        details: const [],
      ),
    ],
    listingDrafts: {
      'a1': ListingDraft(
        edits: {
          const DraftKey(
            store: Store.apple,
            platform: 'IOS',
            locale: 'en-US',
            field: ListingField.appleName,
          ): const DraftValue(
            base: 'A',
            value: 'B',
          ),
        },
      ),
    },
  );
  final json = jsonDecode(jsonEncode(good.toJson())) as Map<String, dynamic>;
  if (badDraft) (json['listingDrafts'] as Map)['a2'] = 42;
  return json;
}

void main() {
  late Directory dir;
  late File file;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('store-desk-local');
    file = File('${dir.path}/store_desk.json');
  });
  tearDown(() => dir.delete(recursive: true));

  test(
    'una entrada dañada no borra las apps ni el historial al guardar',
    () async {
      await file.writeAsString(jsonEncode(_file(badDraft: true)));
      final store = LocalDataFile(file);

      final data = await store.load();
      await store.save(data);

      final saved = LocalData.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
      expect(saved.apps.map((a) => a.id), ['a1', 'a2']);
      expect(saved.history, hasLength(1));
      expect(saved.listingDrafts.keys, ['a1']);
    },
  );

  test(
    'un archivo ilegible se conserva en una copia antes de guardar',
    () async {
      const broken = '{"apps": [{"id": "a1", "name": "Uno"}';
      await file.writeAsString(broken);
      final store = LocalDataFile(file);

      await store.load();
      await store.save(const LocalData());

      final copies = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('store_desk.json.bak-'))
          .toList();
      expect(copies, hasLength(1));
      expect(await copies.single.readAsString(), broken);
    },
  );

  test(
    'el aviso dice qué entradas se saltaron y la copia guarda el original',
    () async {
      final json = _file(badDraft: true);
      (json['apps'] as List).add('no soy una app');
      (json['history'] as List).insert(0, {'changed': 'muchos'});
      json['googleListingCache'] = {'a1': 'roto'};
      json['useStoreFx'] = 'sí';
      final original = jsonEncode(json);
      await file.writeAsString(original);
      final store = LocalDataFile(
        file,
        now: () => DateTime(2026, 12, 2, 9, 5, 7, 123),
      );

      final data = await store.load();

      expect(data.apps.map((a) => a.id), ['a1', 'a2']);
      expect(data.history, hasLength(1));
      expect(data.listingDrafts.keys, ['a1']);
      expect(data.googleListingCache, isEmpty);
      expect(data.useStoreFx, isTrue);
      final issue = store.issue!;
      expect(issue.problem, LocalLoadProblem.skippedEntries);
      expect(issue.skipped, [
        'apps[2]',
        'useStoreFx',
        'history[0]',
        'listingDrafts.a2',
        'googleListingCache.a1',
      ]);
      expect(issue.backupPath, '${file.path}.bak-20261202T090507');
      expect(await File(issue.backupPath).readAsString(), original);
    },
  );

  test('un archivo limpio no deja aviso ni copia', () async {
    await file.writeAsString(jsonEncode(_file()));
    final store = LocalDataFile(file);

    expect((await store.load()).apps, hasLength(2));
    expect(store.issue, isNull);
    expect(dir.listSync(), hasLength(1));
  });

  test('sin archivo empieza vacío y guarda', () async {
    final store = LocalDataFile(file);

    expect((await store.load()).apps, isEmpty);
    expect(store.issue, isNull);
    await store.save(
      const LocalData(
        apps: [LinkedApp(id: 'a', name: 'A')],
      ),
    );
    expect(await file.exists(), isTrue);
  });

  test('un archivo ilegible deja un aviso con la copia y el motivo', () async {
    await file.writeAsString('{"apps": "no es una lista"}');
    final store = LocalDataFile(file, now: () => DateTime(2026, 12, 2));

    final data = await store.load();

    expect(data.apps, isEmpty);
    final issue = store.issue!;
    expect(issue.problem, LocalLoadProblem.unreadable);
    expect(issue.detail, 'Formato de catálogo no reconocido.');
    expect(issue.backupPath, '${file.path}.bak-20261202T000000');
  });

  test('dos lecturas dañadas en el mismo segundo no pisan la copia', () async {
    await file.writeAsString('{');
    final store = LocalDataFile(file, now: () => DateTime(2026, 12, 2));

    await store.load();
    await file.writeAsString('[');
    await store.load();

    expect(await File('${file.path}.bak-20261202T000000').readAsString(), '{');
    expect(
      await File('${file.path}.bak-20261202T000000-2').readAsString(),
      '[',
    );
  });

  test('si no se puede leer el archivo, no se carga ni se guarda', () async {
    // Un directorio en lugar del archivo: leerlo falla, pero existe.
    await Directory(file.path).create();
    final store = LocalDataFile(file);

    await expectLater(store.load(), throwsA(isA<FileSystemException>()));
    await expectLater(store.save(const LocalData()), throwsStateError);
    expect(await Directory(file.path).exists(), isTrue);
  });

  test('si no se puede copiar el archivo dañado, no se guarda', () async {
    await file.writeAsString('{');
    final store = LocalDataFile(file, now: () => DateTime(2026, 12, 4, 12));
    // Un directorio ocupa la ruta de destino. File.copy falla también
    // en Windows, sin depender de permisos POSIX ni del usuario del runner.
    final occupiedBackup = await Directory('${file.path}.bak-20261204T120000')
        .create();

    await expectLater(store.load(), throwsA(isA<FileSystemException>()));
    await expectLater(store.save(const LocalData()), throwsStateError);
    expect(await file.readAsString(), '{');
    expect(await occupiedBackup.exists(), isTrue);
  });

  test('guardar antes de cargar se niega', () async {
    await file.writeAsString(jsonEncode(_file()));

    await expectLater(
      LocalDataFile(file).save(const LocalData()),
      throwsStateError,
    );
    expect(
      LocalData.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      ).apps,
      hasLength(2),
    );
  });

  test('un archivo antiguo dañado se copia junto a él', () async {
    final legacy = File('${dir.path}/legacy/store_desk.json');
    await legacy.parent.create();
    await legacy.writeAsString('no json');
    final store = LocalDataFile(
      file,
      legacyFile: legacy,
      now: () => DateTime(2026, 12, 2),
    );

    await store.load();

    expect(store.issue!.backupPath, '${legacy.path}.bak-20261202T000000');
  });
}
