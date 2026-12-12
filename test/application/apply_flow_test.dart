import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// El caso de uso «aplicar un borrador»: orden de los pasos y la regla de
// que nunca se envía nada que no se haya confirmado.

HistoryEntry _entry(String name) => HistoryEntry(
      date: DateTime(2026, 12, 12),
      appId: 'a',
      productKey: 'k',
      productName: name,
      store: Store.apple,
      changed: 1,
      failed: 0,
      details: const [],
    );

class _Run {
  _Run({
    required this.plans,
    this.confirmed = true,
    this.failHistory = false,
    this.failDraft = false,
    this.sendError,
  });

  /// Lo que devuelve cada lectura, en orden.
  final List<List<String>> plans;
  final bool confirmed;
  final bool failHistory;
  final bool failDraft;
  final Object? sendError;

  final log = <String>[];
  int _reads = 0;

  late final flow = ApplyFlow<List<String>, String>(
    read: () async {
      log.add('read');
      return plans[_reads++];
    },
    canApply: (p) => p.isNotEmpty,
    // Cubre si no hay nada nuevo respecto a lo confirmado.
    covers: (a, b) => b.every(a.contains),
    send: (p, report) async {
      log.add('send ${p.join(',')}');
      report(WriteProgress(done: p.length, total: p.length));
      if (sendError != null) throw sendError!;
      return 'ok';
    },
    history: (p, r) => [_entry('uno'), _entry('dos')],
    saveHistory: (e) async {
      log.add('history ${e.productName}');
      if (failHistory) throw StateError('disco lleno');
    },
    saveDraft: (p, r) async {
      log.add('draft');
      if (failDraft) throw StateError('sin permiso');
    },
  );

  Future<ApplyOutcome<List<String>, String>> run() => flow.run(
        reading: (work) {
          log.add('reading');
          return work();
        },
        confirm: (p) async {
          log.add('confirm ${p.join(',')}');
          return confirmed;
        },
        sending: (p, work) async {
          log.add('sending');
          await work((_) => log.add('progress'));
        },
      );
}

void main() {
  test('lee, confirma, relee, envía lo de la segunda lectura y guarda',
      () async {
    final r = _Run(plans: [
      ['a', 'b'],
      ['a'],
    ]);
    final out = await r.run();
    expect(out, isA<ApplySent<List<String>, String>>());
    final sent = out as ApplySent<List<String>, String>;
    expect(sent.plan, ['a'], reason: 'el plan de la segunda lectura');
    expect(sent.result, 'ok');
    expect(sent.historyError, isNull);
    expect(sent.draftError, isNull);
    expect(r.log, [
      'reading',
      'read',
      'confirm a,b',
      'sending',
      'read',
      'send a',
      'progress',
      'history uno',
      'history dos',
      'draft',
    ]);
  });

  test('sin nada que enviar no pregunta ni envía', () async {
    final r = _Run(plans: [[]]);
    final out = await r.run();
    expect(out, isA<ApplyNothingToSend<List<String>, String>>());
    expect(r.log, ['reading', 'read']);
  });

  test('si no se confirma, no se relee ni se envía', () async {
    final r = _Run(plans: [
      ['a'],
    ], confirmed: false);
    final out = await r.run();
    expect(out, isA<ApplyDeclined<List<String>, String>>());
    expect(r.log, ['reading', 'read', 'confirm a']);
  });

  test('si la segunda lectura trae algo no confirmado, no se envía nada',
      () async {
    final r = _Run(plans: [
      ['a'],
      ['a', 'nuevo'],
    ]);
    final out = await r.run();
    expect(out, isA<ApplyStoreChanged<List<String>, String>>());
    final changed = out as ApplyStoreChanged<List<String>, String>;
    expect(changed.confirmed, ['a']);
    expect(changed.fresh, ['a', 'nuevo']);
    expect(r.log.where((e) => e.startsWith('send ')), isEmpty);
    expect(r.log, isNot(contains('draft')));
    expect(r.log.where((e) => e.startsWith('history')), isEmpty);
  });

  test('un fallo al guardar el historial no impide guardar el borrador',
      () async {
    final r = _Run(plans: [
      ['a'],
      ['a'],
    ], failHistory: true, failDraft: true);
    final out = await r.run() as ApplySent<List<String>, String>;
    expect(out.result, 'ok', reason: 'la tienda ya respondió');
    expect('${out.historyError}', contains('disco lleno'));
    expect('${out.draftError}', contains('sin permiso'));
    // Se intentan todas las entradas y después el borrador.
    expect(r.log.sublist(r.log.length - 3),
        ['history uno', 'history dos', 'draft']);
  });

  test('un fallo de lectura o de envío sale tal cual y no guarda nada',
      () async {
    final failing = _Run(plans: [
      ['a'],
      ['a'],
    ], sendError: const FormatException('503'));
    await expectLater(failing.run(), throwsA(isA<FormatException>()));
    expect(failing.log, isNot(contains('draft')));

    final unread = _Run(plans: const []);
    await expectLater(unread.run(), throwsA(isA<RangeError>()));
  });

  test('si el envoltorio de envío no ejecuta el trabajo, es un error',
      () async {
    final r = _Run(plans: [
      ['a'],
    ]);
    await expectLater(
        r.flow.run(
          reading: (work) => work(),
          confirm: (_) async => true,
          sending: (_, work) async {},
        ),
        throwsStateError);
  });
}
