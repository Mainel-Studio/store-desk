// Refresco del histórico local de cifras (spec historico-local-metricas):
// lee de las tiendas, a través de la copia local de informes, todo el
// histórico de cada app enlazada y lo deja por día en un [MetricsHistory].
// Es la única parte del Overview que pide cosas a la red; los filtros de
// fechas solo filtran el resultado.

import '../core/desk_log.dart';
import '../core/metrics_history.dart';
import '../core/microsoft_reports.dart';
import '../core/models.dart';
import '../core/overview.dart';
import '../core/api_exception.dart';
import 'report_library.dart';
import '../ports/store_readers.dart';
import 'portfolio_overview.dart';

final _log = deskLogger('sync');

/// Lo que dejó un refresco de una cuenta: el histórico, ya combinado con el
/// guardado, y el primer fallo de la tienda si lo hubo (los días que faltan
/// por él quedan marcados como fallidos dentro del histórico).
typedef MetricsSync = ({MetricsHistory history, Object? error});

/// Apple conserva los informes diarios unos 365 días: los días de este
/// margen se guardan uno a uno. Se dejan unos días de holgura porque cerca del
/// límite un informe que falta puede haber caducado (ver
/// [kAppleDailyRetentionDays]); esos días salen del informe mensual, y los ya
/// guardados en días anteriores se conservan día a día.
const kAppleDailyHistoryDays = kAppleDailyRetentionDays;

/// Apple publica el informe de un día al día siguiente (hacia las 8:00 PT) y
/// responde 404 o 5xx hasta entonces: hoy y los dos días anteriores pueden
/// estar aún sin publicar.
const kAppleUnpublishedDays = 2;

/// Peticiones simultáneas de informes a Apple.
const _appleConcurrency = 4;

DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

List<DateTime> _dates(DateTime from, DateTime through) => [
      for (var day = from;
          !day.isAfter(through);
          day = DateTime.utc(day.year, day.month, day.day + 1))
        day,
    ];

/// Los informes de Apple que cubren [range] sin solaparse. Apple guarda los
/// diarios 365 días, los mensuales 12 meses y los anuales siempre (respuesta
/// 410 de App Store Connect): un informe diario por día de los últimos
/// [kAppleDailyHistoryDays] días y, antes, años enteros. El año en el que
/// empiezan los diarios se pide entero: su parte sin informe diario es el año
/// menos sus días ([appleBoundary]).
List<ApplePortfolioSlice> appleHistoryPlan(DayWindow range,
    {required bool history}) {
  final today = range.through;
  final dailyFrom = appleDailyFrom(today);
  final out = <ApplePortfolioSlice>[];
  for (var y = range.from.year; y < dailyFrom.year; y++) {
    final from = DateTime.utc(y);
    // Un periodo que empieza a mitad de año no pide el año entero.
    if (from.isBefore(range.from)) continue;
    out.add(
        (from: from, through: DateTime.utc(y, 12, 31), frequency: 'YEARLY'));
  }
  final boundary = appleBoundary(range);
  if (boundary != null) out.add(boundary);
  final start = range.from.isAfter(dailyFrom) ? range.from : dailyFrom;
  for (final day in _dates(start, today)) {
    out.add((from: day, through: day, frequency: 'DAILY'));
  }
  return out;
}

/// El primer día que aún tiene informe diario de Apple.
DateTime appleDailyFrom(DateTime today) =>
    DateTime.utc(today.year, today.month, today.day - kAppleDailyHistoryDays);

/// El informe que cubre los días anteriores a los diarios dentro del año en
/// el que empiezan: el anual si ya está publicado (el 5 de enero siguiente) y,
/// si no, el mensual de ese enero (los diarios empiezan entonces en enero).
/// Null si [range] no llega a esos días.
ApplePortfolioSlice? appleBoundary(DayWindow range) {
  final today = range.through;
  final dailyFrom = appleDailyFrom(today);
  if (!range.from.isBefore(dailyFrom)) return null;
  final yearStart = DateTime.utc(dailyFrom.year);
  if (dailyFrom == yearStart) return null;
  if (!today.isBefore(DateTime.utc(dailyFrom.year + 1, 1, 6))) {
    return (
      from: yearStart,
      through: DateTime.utc(dailyFrom.year, 12, 31),
      frequency: 'YEARLY'
    );
  }
  if (dailyFrom.day == 1) return null;
  final next = DateTime.utc(dailyFrom.year, dailyFrom.month + 1);
  return (
    from: DateTime.utc(dailyFrom.year, dailyFrom.month),
    through: next.subtract(const Duration(days: 1)),
    frequency: 'MONTHLY'
  );
}

// ---------------------------------------------------------------- App Store

class _AppleFetch {
  final loaded = <ApplePortfolioSlice, List<AppleSalesRow>>{};
  final unpublished = <DateTime>{};

  /// Días de informes que Apple ya no da (410): no se pueden leer, así que
  /// ni son un fallo ni hacen parcial el periodo.
  final expired = <DateTime>{};
  Object? error;
  bool blocked = false;
}

/// Lee los informes de [plan]. Un día que falla se reintenta una vez; uno
/// reciente sin publicar no es un fallo; un día antiguo sin informe es un día
/// sin ventas; un mes o un año sin informe se lee por días si aún los hay.
Future<_AppleFetch> _fetchApple(
    ReportLibrary library,
    AppleReportsSource client,
    String vendor,
    List<ApplePortfolioSlice> plan,
    DateTime today,
    {required bool force,
    required bool Function() obsolete}) async {
  final out = _AppleFetch();
  final dailyFloor = appleDailyFrom(today);
  final unpublishedFrom =
      today.subtract(const Duration(days: kAppleUnpublishedDays));
  final fallbacks = <ApplePortfolioSlice>[];
  final retries = <ApplePortfolioSlice>[];

  // [holes]: días recientes que se releen porque un día posterior ya tiene
  // datos, así que no pueden estar esperando a publicarse.
  Future<void> read(List<ApplePortfolioSlice> slices,
      {required bool canFallback,
      bool retry = false,
      bool holes = false}) async {
    for (var i = 0;
        i < slices.length && !obsolete() && !out.blocked;
        i += _appleConcurrency) {
      await Future.wait(
          slices.skip(i).take(_appleConcurrency).map((slice) async {
        final daily = slice.frequency == 'DAILY';
        final recent = daily && !slice.from.isBefore(unpublishedFrom);
        List<AppleSalesRow>? rows;
        ApiException? failure;
        var other = false;
        try {
          rows = await library.appleRows(
              client, vendor, slice.frequency, slice.from,
              retry: retry || force, refresh: force);
        } on ApiException catch (e) {
          if (e.status == 410) {
            // Apple ya no guarda este informe: no hay nada más que pedir.
            out.expired.addAll(_dates(slice.from, slice.through));
            return;
          }
          failure = e;
          out.error ??= e;
          // Permiso, autenticación o límite de peticiones: no se sigue
          // preguntando (8f8ec89).
          if (const {401, 403, 429}.contains(e.status)) out.blocked = true;
        } catch (e) {
          out.error ??= e;
          other = true;
        }
        if (rows != null) {
          final inSlice = rows.every((r) =>
              !r.date.isBefore(slice.from) && !r.date.isAfter(slice.through));
          if (inSlice && (daily || rows.isNotEmpty)) {
            out.loaded[slice] = rows;
            return;
          }
          // Un día con filas de otras fechas: fallido.
          if (daily) return;
          // Un mes o un año vacío o con otras fechas: se leen sus días.
          rows = null;
        }
        final notYet = failure == null || failure.status >= 500;
        if (recent && !holes && !other && notYet) {
          out.unpublished.add(slice.from);
          return;
        }
        final age = today.difference(slice.from).inDays;
        if (daily &&
            !other &&
            failure == null &&
            age >= kAppleNoSalesAfterDays &&
            age < kAppleDailyRetentionDays) {
          // Un día publicado sin informe: ese día no hubo ventas.
          out.loaded[slice] = const [];
          return;
        }
        final mayRetry =
            failure == null || (failure.status != 401 && failure.status != 403);
        if (!daily &&
            canFallback &&
            mayRetry &&
            failure?.status != 429 &&
            !slice.through.isBefore(dailyFloor)) {
          final start =
              slice.from.isBefore(dailyFloor) ? dailyFloor : slice.from;
          fallbacks.addAll(_dates(start, slice.through)
              .map((day) => (from: day, through: day, frequency: 'DAILY')));
        } else if (!daily && failure == null && !other) {
          // Un mes o un año antiguo sin informe: la cuenta no vendió nada.
          out.loaded[slice] = const [];
        } else if (daily && !retry && mayRetry && !other) {
          retries.add(slice);
        }
      }));
    }
  }

  await read(plan, canFallback: true);
  await read(fallbacks, canFallback: false);
  // Un día que falló tiene un intento más antes de quedar como fallido.
  await read(retries, canFallback: false, retry: true);
  // Solo una cola de días recientes puede estar sin publicar: un hueco antes
  // de un día con datos es un fallo, y tiene el mismo intento más.
  final lastCovered = out.loaded.keys
      .map((s) => s.through)
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  final gaps = [
    for (final day in out.unpublished)
      if (lastCovered != null && day.isBefore(lastCovered)) day,
  ];
  if (gaps.isNotEmpty) {
    out.unpublished.removeAll(gaps);
    await read(
        [for (final d in gaps) (from: d, through: d, frequency: 'DAILY')],
        canFallback: false, retry: true, holes: true);
  }
  return out;
}

/// Refresca el histórico de una cuenta de Apple para las apps [appIds].
/// [range] por defecto es todo el histórico hasta hoy. Nunca lanza: un fallo
/// deja sus días como fallidos y llega en `error`.
Future<MetricsSync> syncAppleHistory({
  required ReportLibrary library,
  required AppleReportsSource asc,
  required String vendor,
  required Iterable<String> appIds,
  required DateTime now,
  MetricsHistory? previous,
  DayWindow? range,
  bool force = false,
  bool Function()? isObsolete,
}) async {
  bool obsolete() => isObsolete?.call() ?? false;
  final today = _utcDay(now);
  final history = range == null;
  final window = range ?? (from: DateTime.utc(2008), through: today);
  final ids = appIds.toSet();
  final boundary = appleBoundary(window);
  // Los meses y años antiguos no cambian: si todas las apps ya los tienen
  // guardados, no se vuelven a leer.
  bool kept(ApplePortfolioSlice s) =>
      s.frequency != 'DAILY' &&
      s != boundary &&
      ids.every((id) =>
          previous?.products[id]?.downloads.covers(s.from, s.through) ?? false);
  final plan = [
    for (final s in appleHistoryPlan(window, history: history))
      if (!kept(s)) s,
  ];
  final watch = Stopwatch()..start();
  _log.info('Apple: refresco de ${ids.length} app(s), '
      '${plan.length} informe(s) por leer'
      '${force ? ' (forzado)' : ''}${range == null ? '' : ', periodo $range'}');
  final fetch = await _fetchApple(library, asc, vendor, plan, today,
      force: force, obsolete: obsolete);
  _log.fine('Apple: informes leídos en ${watch.elapsedMilliseconds} ms: '
      '${fetch.loaded.length} con datos, ${fetch.unpublished.length} día(s) '
      'sin publicar, ${fetch.expired.length} caducado(s)'
      '${fetch.blocked ? ', cortado por permiso o límite' : ''}');
  if (fetch.error case final e?) _log.warning('Apple: fallo al leer', e);

  // Días que se pidieron: los que no llegaron ni esperan publicarse fallaron.
  final planned = <DateTime>{
    for (final s in plan)
      if (s != boundary) ..._dates(s.from, s.through),
  };
  if (boundary != null) {
    planned.addAll(_dates(boundary.from,
        appleDailyFrom(today).subtract(const Duration(days: 1))));
  }

  final products = <String, ProductHistory>{};
  for (final id in ids) {
    if (obsolete()) break;
    final before = previous?.products[id];
    String? sku;
    if (fetch.loaded.isNotEmpty && !fetch.blocked) {
      try {
        sku = await asc.appSku(id);
      } catch (_) {
        // Sin SKU se usa el del refresco anterior, si lo hay.
      }
    }
    sku = (sku == null || sku.isEmpty) ? before?.sku : sku;
    final downloads = <Span<int>>[];
    final revenue = <Span<Map<String, double>>>[];
    for (final MapEntry(key: slice, value: rows) in fetch.loaded.entries) {
      if (slice == boundary) continue;
      final days = _dates(slice.from, slice.through);
      downloads
          .add(Span(slice.from, slice.through, appleDownloads(rows, id, days)));
      revenue.add(
          Span(slice.from, slice.through, appleRevenue(rows, id, sku, days)));
    }
    // El año (o mes) en el que empiezan los diarios: lo que no tiene dato
    // diario es el informe entero menos los días que sí lo tienen.
    final boundaryRows = boundary == null ? null : fetch.loaded[boundary];
    if (boundary != null && boundaryRows != null) {
      bool inBoundary(DateTime d) =>
          !d.isBefore(boundary.from) && !d.isAfter(boundary.through);
      final freshDays = {
        for (final s in fetch.loaded.keys)
          if (s.frequency == 'DAILY' && inBoundary(s.from)) s.from,
      };
      final dailyRows = [
        for (final MapEntry(key: s, value: rows) in fetch.loaded.entries)
          if (freshDays.contains(s.from) && s.frequency == 'DAILY') ...rows,
      ];
      final oldDownloads = {
        for (final s in before?.downloads.spans ?? const <Span<int>>[])
          if (s.singleDay && inBoundary(s.from) && !freshDays.contains(s.from))
            s.from: s.value,
      };
      final oldRevenue = {
        for (final s
            in before?.revenue.spans ?? const <Span<Map<String, double>>>[])
          if (s.singleDay && oldDownloads.containsKey(s.from)) s.from: s.value,
      };
      final days = _dates(boundary.from, boundary.through);
      final unknown = [
        for (final d in days)
          if (!freshDays.contains(d) && !oldDownloads.containsKey(d)) d
      ];
      // El resto es un solo tramo, del primer al último día sin dato. Los
      // días guardados que caen dentro quedan sustituidos por él; si cae
      // dentro un día diario de este refresco (falló otro), no se calcula.
      bool inside(DateTime d) =>
          unknown.isNotEmpty &&
          !d.isBefore(unknown.first) &&
          !d.isAfter(unknown.last);
      final ok = unknown.isNotEmpty &&
          !freshDays.any(inside) &&
          oldRevenue.length == oldDownloads.length;
      if (ok) {
        var count = appleDownloads(boundaryRows, id, days) -
            appleDownloads(dailyRows, id, days);
        final amounts = appleRevenue(boundaryRows, id, sku, days);
        appleRevenue(dailyRows, id, sku, days).forEach((cur, v) {
          amounts.update(cur, (x) => x - v, ifAbsent: () => -v);
        });
        for (final MapEntry(key: day, value: v) in oldDownloads.entries) {
          if (inside(day)) continue;
          count -= v;
          oldRevenue[day]!.forEach((cur, v) {
            amounts.update(cur, (x) => x - v, ifAbsent: () => -v);
          });
        }
        downloads.add(Span(unknown.first, unknown.last, count < 0 ? 0 : count));
        revenue.add(Span(unknown.first, unknown.last, {
          for (final MapEntry(:key, :value) in amounts.entries)
            // Con devoluciones, el resto puede ser negativo.
            if (value.abs() > 0.004) key: value,
        }));
      }
    }
    final covered = {
      for (final s in downloads) ..._dates(s.from, s.through),
    };
    final failed = planned
        .difference(covered)
        .difference(fetch.unpublished)
        .difference(fetch.expired);
    final pending = fetch.unpublished.difference(covered);
    // Una vez al día, o al pulsar Actualizar: son muchas consultas.
    final ratedToday =
        before?.ratings.any((p) => p.day == today && p.rating.count != null) ??
            false;
    final rating = ratedToday && !force
        ? null
        : await appleRatingAcross(
            asc,
            id,
            appleSalesCountries(
                [for (final rows in fetch.loaded.values) ...rows], id));
    downloads.sort((a, b) => a.from.compareTo(b.from));
    revenue.sort((a, b) => a.from.compareTo(b.from));
    final fresh = ProductHistory(
      downloads:
          MetricSeries(spans: downloads, failed: failed, pending: pending),
      revenue: MetricSeries(spans: revenue, failed: failed, pending: pending),
      ratings: [if (rating != null) RatingPoint(today, rating)],
      sku: sku,
      revenueUnattributed: sku == null || sku.isEmpty,
    );
    products[id] = before == null ? fresh : before.merge(fresh);
  }
  _log.info('Apple: refresco terminado en ${watch.elapsedMilliseconds} ms'
      '${obsolete() ? ' (descartado: obsoleto)' : ''}'
      '${fetch.error == null ? '' : ' con fallos'}');
  return (
    history: MetricsHistory(
        store: Store.apple,
        products: products,
        syncedAt: obsolete() ? previous?.syncedAt : now),
    error: fetch.error,
  );
}

/// Las tiendas (ISO2, minúsculas) donde [appId] tuvo descargas en [rows],
/// de más a menos, siempre con EE. UU.
List<String> appleSalesCountries(Iterable<AppleSalesRow> rows, String appId) {
  final units = <String, int>{};
  for (final r in rows) {
    if (r.appleId != appId || r.units <= 0 || r.country.length != 2) continue;
    final c = r.country.toLowerCase();
    units.update(c, (v) => v + r.units, ifAbsent: () => r.units);
  }
  final out = units.keys.toList()
    ..sort((a, b) => units[b]!.compareTo(units[a]!));
  if (!out.contains('us')) out.add('us');
  return out;
}

/// La puntuación de [appId] sumando las valoraciones con estrellas (con o
/// sin reseña) de cada tienda de [countries]: Apple solo las da por país.
/// La media se pondera por el número de valoraciones de cada país. Null si
/// alguna consulta falla (una suma a medias se quedaría corta y sustituiría
/// a la guardada) o si no hay ninguna valoración.
Future<Rating?> appleRatingAcross(
    AppleReportsSource asc, String appId, List<String> countries) async {
  var count = 0;
  var weighted = 0.0;
  for (final country in countries) {
    try {
      final r = await asc.lookupRating(appId, country: country);
      if (r == null || r.count <= 0) continue;
      count += r.count;
      weighted += r.average * r.count;
    } catch (_) {
      return null;
    }
  }
  if (count == 0) return null;
  return Rating(average: weighted / count, count: count);
}

// -------------------------------------------------------------- Google Play

String _month(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}';

String _isoDay(DateTime d) => d.toIso8601String().substring(0, 10);

DateTime? _validDay(String? raw) {
  final s = raw?.trim() ?? '';
  if (s.length != 10) return null;
  final date = DateTime.tryParse(s);
  return date != null && _isoDay(date) == s
      ? DateTime.utc(date.year, date.month, date.day)
      : null;
}

DateTime _monthStart(String m) =>
    DateTime.utc(int.parse(m.substring(0, 4)), int.parse(m.substring(4)));

DateTime _monthEnd(String m) => DateTime.utc(
    int.parse(m.substring(0, 4)), int.parse(m.substring(4)) + 1, 0);

/// Los días de [month] dentro de [range].
List<DateTime> _monthDays(String month, DayWindow range) {
  final from = _monthStart(month);
  final through = _monthEnd(month);
  return _dates(from.isBefore(range.from) ? range.from : from,
      through.isAfter(range.through) ? range.through : through);
}

/// Los meses (`yyyyMM`) de [range].
List<String> _rangeMonths(DayWindow range) {
  final out = <String>[];
  var m = DateTime.utc(range.from.year, range.from.month);
  while (!m.isAfter(range.through)) {
    out.add(_month(m));
    m = DateTime.utc(m.year, m.month + 1);
  }
  return out;
}

/// Las instalaciones leídas de un paquete de Google: por día del periodo, los
/// meses con informe, los días fallidos y si se pudo listar el bucket.
typedef _GoogleInstalls = ({
  Map<DateTime, int> perDay,
  Set<String> months,
  Set<DateTime> failed,
  bool listed,
});

/// Refresca el histórico de un bucket de Google para los paquetes
/// [packages]. [range] por defecto es todo lo que haya en el bucket. Nunca
/// lanza: un fallo deja sus días como fallidos y llega en `error`.
Future<MetricsSync> syncGoogleHistory({
  required ReportLibrary library,
  required GoogleReportsSource play,
  required String bucket,
  required Iterable<String> packages,
  required DateTime now,
  MetricsHistory? previous,
  DayWindow? range,
  bool force = false,
  bool Function()? isObsolete,
}) async {
  bool obsolete() => isObsolete?.call() ?? false;
  final today = _utcDay(now);
  final window = range ?? (from: DateTime.utc(2008), through: today);
  final ids = packages.toSet();
  Object? error;
  final watch = Stopwatch()..start();
  _log.info('Google: refresco de ${ids.length} paquete(s)'
      '${force ? ' (forzado)' : ''}${range == null ? '' : ', periodo $range'}');
  void fail(String what, Object e) {
    error ??= e;
    _log.warning('Google: fallo en $what', e);
  }

  /// Los meses con informe bajo [prefix], o los del periodo si [range] lo
  /// fija. Null si no se pudo listar.
  Future<List<String>?> monthsFor(String prefix, RegExp pattern) async {
    if (range != null) return _rangeMonths(window);
    try {
      final names = await play.listReports(bucket, prefix);
      return {
        for (final n in names)
          if (pattern.firstMatch(n)?.group(1) case final m?)
            if (m.compareTo(_month(window.through)) <= 0) m,
      }.toList()
        ..sort();
    } catch (e) {
      fail('lista $prefix', e);
      return null;
    }
  }

  // Ingresos: los archivos de ventas son de toda la cuenta.
  final amounts = {for (final id in ids) id: <DateTime, Map<String, double>>{}};
  final salesCovered = <DateTime>{};
  final salesFailed = <DateTime>{};
  final salesMonths = await monthsFor(
      'sales/salesreport_', RegExp(r'^sales/salesreport_(\d{6})[^/]*\.zip$'));
  // Un cargo tardío puede estar también en el archivo del mes siguiente: un
  // mismo cargo identificado no se cuenta dos veces.
  final charged = <GoogleChargeKey, String>{};
  final sales = salesMonths ?? const <String>[];
  for (final (i, month) in sales.indexed) {
    if (obsolete()) break;
    final List<Map<String, String>>? rows;
    try {
      rows = await library.googleSales(play, bucket, month, refresh: force);
    } catch (e) {
      fail('ventas $month', e);
      // Sin permiso para ver datos financieros, ningún mes se puede leer:
      // no se sigue preguntando.
      final denied = e is ApiException && e.status == 403;
      for (final m in denied ? sales.skip(i) : [month]) {
        salesFailed.addAll(_monthDays(m, window));
      }
      if (denied) break;
      continue;
    }
    if (rows == null) continue;
    final days = [
      for (final r in rows)
        if (_validDay(r['Order Charged Date']) case final d?) d,
    ];
    // El último mes llega hasta la última fecha de su archivo, no a fin de
    // mes.
    final newest = month == _month(today);
    final last =
        days.isEmpty ? null : days.reduce((a, b) => a.isAfter(b) ? a : b);
    for (final day in _monthDays(month, window)) {
      if (!newest || (last != null && !day.isAfter(last))) {
        salesCovered.add(day);
      }
    }
    for (final r in rows) {
      final day = _validDay(r['Order Charged Date']);
      final pkg = r['Package ID'];
      if (day == null ||
          !ids.contains(pkg) ||
          day.isBefore(window.from) ||
          day.isAfter(window.through) ||
          googleSignedAmount(r) == null ||
          !isFirstGoogleCharge(r, month, charged)) {
        continue;
      }
      googleRevenue([r], pkg!, [day]).forEach((cur, v) {
        amounts[pkg]!
            .putIfAbsent(day, () => {})
            .update(cur, (x) => x + v, ifAbsent: () => v);
      });
    }
  }
  final salesLast = salesCovered.isEmpty
      ? null
      : salesCovered.reduce((a, b) => a.isAfter(b) ? a : b);
  _log.fine('Google: ventas de ${sales.length} mes(es) en '
      '${watch.elapsedMilliseconds} ms, ${salesFailed.length} día(s) fallidos');

  // Instalaciones de cada paquete. Primero las de todos: los días que Google
  // ya publicó para la cuenta valen también para un paquete sin informe.
  final installsOf = <String, _GoogleInstalls>{};
  for (final id in ids) {
    if (obsolete()) break;
    final installsFailed = <DateTime>{};
    final months = await monthsFor('stats/installs/installs_${id}_',
        RegExp('^stats/installs/installs_${RegExp.escape(id)}_(\\d{6})_'));
    if (months == null && range != null) {
      installsFailed.addAll(_dates(window.from, window.through));
    }
    final perDay = <DateTime, int>{};
    // Todos los días que trae el informe, también fuera del periodo.
    final reported = <DateTime>{};
    for (final month in months ?? const <String>[]) {
      if (obsolete()) break;
      final List<Map<String, String>>? rows;
      try {
        rows = await library.googleInstalls(play, bucket, id, month,
            refresh: force);
      } catch (e) {
        fail('instalaciones $id $month', e);
        installsFailed.addAll(_monthDays(month, window));
        continue;
      }
      for (final r in rows ?? const <Map<String, String>>[]) {
        final day = _validDay(r['Date']);
        final count = int.tryParse(r[kGoogleInstallsColumn]?.trim() ?? '');
        if (day == null ||
            count == null ||
            r['Package Name'] != id ||
            _month(day) != month) {
          continue;
        }
        reported.add(day);
        if (day.isBefore(window.from) || day.isAfter(window.through)) continue;
        // Un desglose trae una fila por día y segmento: se suman.
        perDay.update(day, (v) => v + count, ifAbsent: () => count);
      }
    }
    // Google da una fila por día, también con 0: un día que falta entre el
    // primero y el último con datos es un hueco del informe.
    if (reported.isNotEmpty) {
      final first = reported.reduce((a, b) => a.isBefore(b) ? a : b);
      final last = reported.reduce((a, b) => a.isAfter(b) ? a : b);
      for (final day in _dates(first, last)) {
        if (!reported.contains(day) &&
            !day.isBefore(window.from) &&
            !day.isAfter(window.through)) {
          installsFailed.add(day);
        }
      }
    }
    installsOf[id] = (
      perDay: perDay,
      months: {for (final d in reported) _month(d)},
      failed: installsFailed,
      listed: months != null,
    );
  }
  // Los días del periodo que Google ya publicó para la cuenta: los de los
  // informes de instalaciones de algún paquete o, sin ninguno, los de ventas.
  final accountDays = {
    for (final i in installsOf.values) ...i.perDay.keys,
  };
  final published = accountDays.isNotEmpty ? accountDays : salesCovered;

  final products = <String, ProductHistory>{};
  for (final id in ids) {
    if (obsolete()) break;
    final got = installsOf[id];
    if (got == null) break;
    final installsFailed = got.failed;
    final installs = [
      for (final MapEntry(key: day, value: count) in got.perDay.entries)
        Span(day, day, count),
    ];
    // Un día que Google ya publicó para la cuenta, en un mes sin informe de
    // este paquete, es un día sin instalaciones: cero, como en Apple.
    if (got.listed) {
      for (final day in published) {
        if (got.months.contains(_month(day)) ||
            installsFailed.contains(day) ||
            day.isBefore(window.from) ||
            day.isAfter(window.through)) {
          continue;
        }
        installs.add(Span(day, day, 0));
      }
    }
    installs.sort((a, b) => a.from.compareTo(b.from));
    final installsLast = installs.isEmpty ? null : installs.last.through;

    // Ingresos de este paquete: un día por cada día con archivo de ventas,
    // con 0 si no hubo cargos. Sin archivo de ventas (una cuenta sin ventas
    // no lo tiene), un día ya publicado de instalaciones también es 0, salvo
    // que no se pudieran leer las ventas.
    final revenueDays = {
      ...salesCovered,
      ...amounts[id]!.keys,
      if (salesMonths != null)
        for (final day in accountDays)
          if (!salesFailed.contains(day) &&
              (salesLast == null || !day.isAfter(salesLast)))
            day,
    };
    final revenue = [
      for (final day in revenueDays.toList()..sort())
        Span(day, day, amounts[id]![day] ?? const <String, double>{}),
    ];

    // Valoraciones: la media total de cada día.
    final ratings = <RatingPoint>[];
    final ratingMonths = await monthsFor('stats/ratings/ratings_${id}_',
        RegExp('^stats/ratings/ratings_${RegExp.escape(id)}_(\\d{6})_'));
    for (final month in ratingMonths ?? const <String>[]) {
      if (obsolete()) break;
      try {
        final rows = await library.googleRatings(play, bucket, id, month,
            refresh: force);
        for (final r in rows ?? const <Map<String, String>>[]) {
          final day = _validDay(r['Date']);
          final value = double.tryParse(
              (r['Total Average Rating'] ?? '').replaceAll(',', '.'));
          if (day == null || value == null || !value.isFinite || value <= 0) {
            continue;
          }
          ratings.add(RatingPoint(day, Rating(average: value)));
        }
      } catch (e) {
        fail('valoraciones $id $month', e);
      }
    }
    _log.fine('Google $id: ${got.months.length} mes(es) de instalaciones, '
        '${installs.length} día(s) con datos, ${installsFailed.length} '
        'fallido(s); ${ratings.length} valoración(es)');

    // Google publica con días de retraso: lo que falta tras el último día con
    // datos está pendiente, no fallido.
    Set<DateTime> after(DateTime? last) => last == null
        ? const {}
        : _dates(DateTime.utc(last.year, last.month, last.day + 1), today)
            .toSet();
    final fresh = ProductHistory(
      downloads: MetricSeries(
          spans: installs,
          failed: installsFailed,
          pending: after(installsLast)),
      revenue: MetricSeries(
          spans: revenue, failed: salesFailed, pending: after(salesLast)),
      ratings: ratings..sort((a, b) => a.day.compareTo(b.day)),
    );
    final before = previous?.products[id];
    products[id] = before == null ? fresh : before.merge(fresh);
  }
  _log.info('Google: refresco terminado en ${watch.elapsedMilliseconds} ms'
      '${obsolete() ? ' (descartado: obsoleto)' : ''}'
      '${error == null ? '' : ' con fallos'}');
  return (
    history: MetricsHistory(
        store: Store.google,
        products: products,
        syncedAt: obsolete() ? previous?.syncedAt : now),
    error: error,
  );
}

/// Refresca el histórico local de Microsoft Store de [storeIds]: descargas e
/// ingresos por día (app y complementos) y la puntuación acumulada al final
/// de cada día. La API de análisis responde al momento, así que no pasa por
/// la copia local de informes. [range] por defecto es todo. Nunca lanza: un
/// fallo deja sus días como fallidos y llega en `error`.
Future<MetricsSync> syncMicrosoftHistory({
  required MicrosoftReportsSource source,
  required Iterable<String> storeIds,
  required DateTime now,
  MetricsHistory? previous,
  DayWindow? range,
  bool Function()? isObsolete,
}) async {
  bool obsolete() => isObsolete?.call() ?? false;
  final today = _utcDay(now);
  final from = range?.from ?? DateTime.utc(2012);
  final through = range?.through ?? today;
  Object? error;
  final products = <String, ProductHistory>{...?previous?.products};
  for (final id in storeIds.toSet()) {
    if (obsolete()) break;
    ProductHistory fresh;
    try {
      final figures = await source.acquisitions(id, from, through);
      // La API respondió: sin filas ni fecha de actualización, los datos
      // llegan hasta ayer y son cero (como en el Resumen de una app).
      final last = figures.lastDay ?? today.subtract(const Duration(days: 1));
      // Sin periodo, desde el primer día con datos; sin ninguno, el último
      // año, que cubre todos los periodos del Resumen salvo «Todo».
      final start = range?.from ??
          (figures.days.isEmpty
              ? DateTime.utc(last.year - 1, last.month, last.day + 1)
              : figures.days.first.day);
      final byDay = {for (final d in figures.days) d.day: d};
      final downloads = <Span<int>>[];
      final revenue = <Span<Map<String, double>>>[];
      if (!last.isBefore(start)) {
        // Un día sin filas es un día sin adquisiciones: cero, no un hueco.
        for (final day
            in _dates(start, last.isAfter(through) ? through : last)) {
          final d = byDay[day];
          downloads.add(Span(day, day, d?.downloads ?? 0));
          revenue.add(Span(day, day, {'USD': d?.usd ?? 0}));
        }
      }
      final pending = !last.isBefore(through)
          ? const <DateTime>{}
          : _dates(DateTime.utc(last.year, last.month, last.day + 1), through)
              .toSet();
      List<RatingPoint> ratings = const [];
      try {
        // La media es de todas las valoraciones: se piden desde el principio.
        ratings = microsoftRatingPoints(
            await source.ratings(id, DateTime.utc(2012), today));
      } catch (e) {
        error ??= e;
        _log.warning('Microsoft: fallo en valoraciones $id', e);
      }
      fresh = ProductHistory(
        downloads: MetricSeries(spans: downloads, pending: pending),
        revenue: MetricSeries(spans: revenue, pending: pending),
        ratings: ratings,
      );
    } catch (e) {
      error ??= e;
      _log.warning('Microsoft: fallo en adquisiciones $id', e);
      final failed =
          range == null ? const <DateTime>{} : _dates(from, through).toSet();
      fresh = ProductHistory(
        downloads: MetricSeries(failed: failed),
        revenue: MetricSeries(failed: failed),
      );
    }
    final before = previous?.products[id];
    products[id] = before == null ? fresh : before.merge(fresh);
  }
  return (
    history: MetricsHistory(
        store: Store.microsoft,
        products: products,
        syncedAt: obsolete() ? previous?.syncedAt : now),
    error: error,
  );
}
