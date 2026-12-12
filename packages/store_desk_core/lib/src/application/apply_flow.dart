import '../core/models.dart';
import '../core/write_progress.dart';

// Capa de aplicación: el caso de uso «aplicar un borrador en las tiendas»,
// escrito una sola vez. Las pantallas aportan cómo se lee, cómo se envía y
// qué se guarda después; el orden y la regla de seguridad viven aquí.

/// Cómo acabó [ApplyFlow.run]. Un fallo de lectura o de envío no es un
/// resultado: sale como excepción, igual que lo lanzó la tienda.
sealed class ApplyOutcome<P, R> {
  const ApplyOutcome();
}

/// El plan no tiene nada que se pueda enviar (vacío o bloqueado). No se
/// preguntó ni se envió nada.
final class ApplyNothingToSend<P, R> extends ApplyOutcome<P, R> {
  const ApplyNothingToSend(this.plan);
  final P plan;
}

/// La persona no confirmó. No se envió nada.
final class ApplyDeclined<P, R> extends ApplyOutcome<P, R> {
  const ApplyDeclined(this.plan);
  final P plan;
}

/// Entre la confirmación y el envío la tienda o el borrador cambiaron: el
/// plan nuevo ya no es el confirmado. No se envió nada.
final class ApplyStoreChanged<P, R> extends ApplyOutcome<P, R> {
  const ApplyStoreChanged(this.confirmed, this.fresh);
  final P confirmed;
  final P fresh;
}

/// Se envió [plan] (el de la segunda lectura) y la tienda respondió
/// [result]. Lo que no se pudo guardar después va en los dos errores: las
/// tiendas ya respondieron, así que el resultado se enseña igualmente.
final class ApplySent<P, R> extends ApplyOutcome<P, R> {
  const ApplySent(this.plan, this.result, {this.historyError, this.draftError});
  final P plan;
  final R result;

  /// Primer fallo al guardar el historial, o null.
  final Object? historyError;

  /// Fallo al guardar el borrador que queda, o null.
  final Object? draftError;
}

/// Aplicar un borrador: leer y planificar, confirmar, volver a leer,
/// comprobar que el plan sigue siendo el confirmado, enviar y guardar.
///
/// La regla que protege este flujo: **nunca se envía nada que la persona no
/// haya confirmado**. Lo que se envía sale siempre de la segunda lectura, y
/// solo si [covers] dice que el plan confirmado lo cubre.
///
/// `P` es el plan (con lo que haga falta de la lectura) y `R` el resultado
/// del envío.
class ApplyFlow<P, R> {
  const ApplyFlow({
    required this.read,
    required this.canApply,
    required this.covers,
    required this.send,
    required this.history,
    required this.saveHistory,
    required this.saveDraft,
  });

  /// Lee las tiendas ahora y calcula el plan. Se llama dos veces.
  final Future<P> Function() read;

  /// Si el plan tiene algo que enviar y nada lo bloquea.
  final bool Function(P plan) canApply;

  /// Si el plan confirmado cubre el de la segunda lectura.
  final bool Function(P confirmed, P fresh) covers;

  /// Envía el plan de la segunda lectura.
  final Future<R> Function(P fresh, WriteProgressFn report) send;

  /// Lo que queda en el historial.
  final List<HistoryEntry> Function(P fresh, R result) history;
  final Future<void> Function(HistoryEntry entry) saveHistory;

  /// Deja en el borrador solo lo que no se aplicó.
  final Future<void> Function(P fresh, R result) saveDraft;

  /// [reading] envuelve la primera lectura (un indicador de espera),
  /// [confirm] enseña el plan y pregunta, y [sending] envuelve la segunda
  /// lectura y el envío (el diálogo de avance); recibe el plan confirmado.
  Future<ApplyOutcome<P, R>> run({
    required Future<P> Function(Future<P> Function() work) reading,
    required Future<bool> Function(P plan) confirm,
    required Future<void> Function(
            P confirmed, Future<void> Function(WriteProgressFn report) work)
        sending,
  }) async {
    final first = await reading(read);
    if (!canApply(first)) return ApplyNothingToSend(first);
    if (!await confirm(first)) return ApplyDeclined(first);

    ({P plan})? reread;
    ({R value})? sent;
    await sending(first, (report) async {
      final second = await read();
      reread = (plan: second);
      // Nunca se envía nada que no estuviera en lo confirmado.
      if (!covers(first, second)) return;
      sent = (value: await send(second, report));
    });
    final fresh = reread;
    final done = sent;
    if (fresh == null) {
      throw StateError('ApplyFlow: `sending` terminó sin ejecutar el envío.');
    }
    final second = fresh.plan;
    if (done == null) return ApplyStoreChanged(first, second);

    // Las tiendas ya respondieron: si algo no se guarda, se avisa y el
    // resultado se ve igualmente.
    Object? historyError;
    for (final entry in history(second, done.value)) {
      try {
        await saveHistory(entry);
      } catch (e) {
        historyError ??= e;
      }
    }
    Object? draftError;
    try {
      await saveDraft(second, done.value);
    } catch (e) {
      draftError = e;
    }
    return ApplySent(second, done.value,
        historyError: historyError, draftError: draftError);
  }
}
