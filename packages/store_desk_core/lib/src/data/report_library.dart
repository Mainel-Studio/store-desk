import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/desk_log.dart';
import '../core/overview.dart';
import '../core/api_exception.dart';
import '../ports/store_readers.dart';
import 'local/mac_paths.dart';

final _log = deskLogger('reports');

/// Where report copies live. One [space] per store account; a key never
/// contains the vendor number, the bucket or any credential.
abstract class ReportCacheStore {
  Future<String?> read(String space, String key);
  Future<void> write(String space, String key, String value);
  Future<void> clear(String space);
}

/// In-memory store, for tests.
class MemoryReportCacheStore implements ReportCacheStore {
  final entries = <String, Map<String, String>>{};

  @override
  Future<String?> read(String space, String key) async => entries[space]?[key];

  @override
  Future<void> write(String space, String key, String value) async =>
      (entries[space] ??= {})[key] = value;

  @override
  Future<void> clear(String space) async => entries.remove(space);
}

/// One JSON file per report under `root/<space>/`. Writes go to a temporary
/// file and are renamed into place; an unreadable file counts as absent.
class FileReportCacheStore implements ReportCacheStore {
  FileReportCacheStore(this.root);
  final Directory root;

  File _file(String space, String key) =>
      File('${root.path}/${_safe(space)}/${_safe(key)}.json');

  static String _safe(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');

  @override
  Future<String?> read(String space, String key) async {
    try {
      return await _file(space, key).readAsString();
    } on PathNotFoundException {
      return null;
    } catch (e) {
      // Sin permiso de macOS no es «no hay copia»: la CLI y el MCP lo dicen
      // (FTD admob-historico-cli). Cualquier otro fallo cuenta como ausente.
      if (isMacAppDataDenied(e)) rethrow;
      return null;
    }
  }

  @override
  Future<void> write(String space, String key, String value) async {
    try {
      final f = _file(space, key);
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(value, flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      if (isMacAppDataDenied(e)) rethrow;
      // A copy that cannot be written is only a missed saving.
    }
  }

  @override
  Future<void> clear(String space) async {
    try {
      final dir = Directory('${root.path}/${_safe(space)}');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}

/// FNV-1a 64-bit: a stable, non-reversible-at-a-glance account label. Not a
/// security measure; it only keeps vendor numbers and buckets out of paths.
String _fnv64(String value) {
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(value)) {
    hash ^= byte;
    hash *= 0x100000001b3;
  }
  return hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}

String appleReportSpace(String vendor) => 'apple-${_fnv64(vendor.trim())}';
String googleReportSpace(String bucket) => 'google-${_fnv64(bucket.trim())}';
String admobReportSpace(String publisher) =>
    'admob-${_fnv64(publisher.trim())}';

/// Format of a saved Apple copy. 2 keeps each row's country (the ratings
/// are asked for in every country with sales). A version 1 copy is still
/// read: only a daily one Apple still serves is asked for again, once, and
/// kept if Apple no longer has it. Any other version is fetched again.
const kAppleReportCopyVersion = 2;
const _appleCopyWithoutCountries = 1;

/// Format of a saved Google copy. 2 keeps late charges and their order
/// identity (8f8ec89); 3 reads the package column whatever its case
/// (Google writes «Package name»), so older copies, saved empty, are
/// fetched again; 4 keeps `Daily Device Installs` instead of `Daily User
/// Installs`; 5 keeps `Install events`. Only the installs copies changed in
/// 5: a version 4 sales or ratings copy is still read, so the switch does
/// not download every month's sales archive again.
const kGoogleReportCopyVersion = 5;
const _googleCopyBeforeInstallEvents = 4;

/// Each store keeps its own format version, so a change to one store's rows
/// does not throw away the other store's copies.
int _copyVersion(String space) => space.startsWith('google-')
    ? kGoogleReportCopyVersion
    : kAppleReportCopyVersion;

/// How long a provisional copy is reused before asking the store again.
const kProvisionalReportLife = Duration(minutes: 60);

/// How long a missing or failed report is remembered in memory, so one
/// opening does not ask the store again for the same day.
const kReportMissMemory = Duration(minutes: 2);

/// Apple daily reports of the last [kAppleProvisionalDays] days may still be
/// redone; older ones are kept for good.
const kAppleProvisionalDays = 3;

/// A daily Apple report missing this many days later means "no sales"...
const kAppleNoSalesAfterDays = 8;

/// ...unless the day is this old: Apple keeps daily reports for a year, so
/// a missing report near that edge may have existed and expired.
const kAppleDailyRetentionDays = 360;

/// A Google month is final from this day of the following month.
const kGoogleFinalDayOfNextMonth = 15;

const _keep = {'Date', 'Package Name', kGoogleInstallsColumn};

/// The value of column [name] in [row], matching the header without regard
/// to case: Google writes «Package name» in some reports and «Package Name»
/// in others.
String? _cell(Map<String, String> row, String name) {
  if (row[name] case final v?) return v;
  final lower = name.toLowerCase();
  for (final MapEntry(:key, :value) in row.entries) {
    if (key.toLowerCase() == lower) return value;
  }
  return null;
}

/// The column of each installs breakdown file (`installs_<pkg>_<month>_<x>`).
const _segments = {
  'country': 'Country',
  'device': 'Device',
  'app_version': 'App Version Code',
  'carrier': 'Carrier',
  'language': 'Language',
  'os_version': 'Android OS Version',
};

/// The overview has one row per day; a known breakdown one per day and
/// segment; an unknown breakdown keeps every row.
bool _firstOfSegment(Map<String, String> row, String dimension, String? column,
    Set<(String, String)> seen) {
  final day = row['Date'] ?? '';
  if (dimension == 'overview') return seen.add((day, ''));
  if (column == null) return true;
  final segment = row[column]?.trim();
  return segment == null || seen.add((day, segment));
}

const _salesKeep = {
  'Package ID',
  'Financial Status',
  'Order Charged Date',
  'Currency of Sale',
  'Charged Amount',
};

/// Kept when present: they tell one charge from another across archives.
const _salesIdentity = {'Order Number', 'SKU ID'};

/// Reads store reports through a local copy: a report that will not change is
/// asked for once per account; the rest are asked for again when stale. The
/// same report requested twice at once causes a single request.
class ReportLibrary {
  ReportLibrary(
      {this.store, DateTime Function()? clock, bool Function(String)? keeps})
      : _clock = clock ?? DateTime.now,
        _keeps = keeps ?? _always;

  /// Null keeps nothing on disk (demo mode, tests that do not care).
  final ReportCacheStore? store;
  final DateTime Function() _clock;

  /// Whether an account space ([appleReportSpace], [googleReportSpace]) may
  /// be kept: the app keeps only the accounts saved in Settings, so a late
  /// request of an account that was just replaced leaves nothing behind.
  final bool Function(String space) _keeps;
  final _inflight = <String, Future<Object?>>{};
  // Session copy in front of [store]: also what makes a library without a
  // store ask for a day once per session.
  final _memory = <String, _Entry>{};
  final _misses = <String, (DateTime, Object?)>{};
  // Bumped by a clear: a request that started before it must not bring the
  // cleared copy back.
  final _generations = <String, int>{};
  // The disk work of each account runs one operation at a time, in order:
  // a clear never overlaps a read or a write of the same account.
  final _queues = <String, Future<void>>{};

  DateTime get _today {
    final now = _clock();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// Rows of an Apple SALES/SUMMARY report. An empty list is a day known to
  /// have no sales; null means there is no report (yet). Store errors arrive
  /// as [ApiException]. [retry] ignores a recently remembered miss.
  Future<List<AppleSalesRow>?> appleRows(
      AppleReportsSource asc, String vendor, String frequency, DateTime date,
      {bool retry = false, bool refresh = false}) async {
    final space = appleReportSpace(vendor);
    final key = '$frequency-${_iso(date)}';
    // Taken before any wait: a request that began before a clear keeps
    // nothing.
    final generation = _generation(space);
    final cached = await _readEntry(space, key, generation, _appleRows);
    if (cached != null &&
        !_beforeCountries(cached, frequency, date) &&
        (cached.definitive || (!refresh && cached.fresh(_clock())))) {
      _log.finer('Apple $key: copia local');
      return _appleRows(cached);
    }
    final memo = '$space/$key';
    if (!retry) {
      final miss = _miss(memo);
      if (miss != null) {
        _log.finer('Apple $key: sin informe (recordado)');
        if (miss.$2 case final Object error) throw error;
        return null;
      }
    }
    final result = await _once(memo, () async {
      _log.fine('Apple $key: se pide a la tienda'
          '${cached == null ? '' : ' (copia caducada)'}');
      final String? text;
      try {
        text = await asc.portfolioSalesSummary(vendor, date, frequency);
      } on ApiException {
        if (cached != null) return cached;
        rethrow;
      }
      final daily = frequency == 'DAILY';
      if (text == null && cached != null && cached.outdated) return cached;
      if (text == null) {
        final ageDays = _today.difference(_utcDay(date)).inDays;
        if (daily &&
            ageDays >= kAppleNoSalesAfterDays &&
            ageDays < kAppleDailyRetentionDays) {
          return _write(space, key, generation, definitive: true, none: true);
        }
        return null;
      }
      final rows = parseAppleSummary(text);
      final recent = daily &&
          _today.difference(_utcDay(date)).inDays < kAppleProvisionalDays;
      return _write(space, key, generation,
          definitive: !recent, rows: rows.map(_appleJson).toList());
    }, memo);
    if (result == null) return null;
    return _appleRows(result as _Entry);
  }

  /// A version 1 daily copy of a day Apple still serves: its rows have no
  /// country.
  bool _beforeCountries(_Entry entry, String frequency, DateTime date) =>
      entry.outdated &&
      frequency == 'DAILY' &&
      _today.difference(_utcDay(date)).inDays < kAppleDailyRetentionDays - 10;

  /// Install rows of one package and month (`yyyyMM`): the `_overview`
  /// file, else one breakdown file, never several added up (8f8ec89). A
  /// breakdown keeps one row per day and segment. Null when Google has no
  /// such file. [refresh] asks again for a provisional month even if its
  /// copy is recent.
  Future<List<Map<String, String>>?> googleInstalls(
      GoogleReportsSource play, String bucket, String pkg, String month,
      {bool refresh = false}) {
    final prefix = 'stats/installs/installs_${pkg}_${month}_';
    final pattern = RegExp('^${RegExp.escape(prefix)}([^/]+)\\.csv\$');
    return _google(bucket, 'installs-$pkg-$month', month, refresh: refresh,
        () async {
      final names = (await play.listReports(bucket, prefix))
          .where(pattern.hasMatch)
          .toList()
        ..sort();
      final file = preferredGoogleOverviewReport(names);
      if (file == null) return null;
      final dimension = pattern.firstMatch(file)!.group(1)!;
      final column = dimension == 'overview' ? null : _segments[dimension];
      final seen = <(String, String)>{};
      final rows = decodeUtf16Csv(await play.downloadReport(bucket, file));
      return [
        for (final row in rows)
          if (_cell(row, 'Package Name')?.trim() == pkg &&
              _monthOf(row['Date']) == month &&
              _firstOfSegment(row, dimension, column, seen))
            {
              for (final k in _keep)
                if (_cell(row, k) case final v?) k: v,
            },
      ];
    });
  }

  /// Estimated sales rows of one month's archive (`yyyyMM`), every package,
  /// with only the columns the totals need. A late charge of an earlier
  /// month stays: the totals place it by its own date. Null when Google has
  /// no report.
  Future<List<Map<String, String>>?> googleSales(
      GoogleReportsSource play, String bucket, String month,
      {bool refresh = false}) {
    return _google(bucket, 'sales-$month', month, refresh: refresh, () async {
      final names = await play.listReports(bucket, 'sales/salesreport_$month');
      final pattern = RegExp('^sales/salesreport_$month[^/]*\\.zip\$');
      final zip = (names.where(pattern.hasMatch).toList()..sort()).firstOrNull;
      if (zip == null) return null;
      final entries = unzipEntries(await play.downloadReport(bucket, zip),
          include: (name) => name.endsWith('.csv'),
          maxDecodedBytes: 64 * 1024 * 1024);
      return [
        for (final e in entries.entries)
          for (final row in decodeUtf16Csv(e.value))
            if (_monthOf(row['Order Charged Date']) != null &&
                _salesKeep.every(row.containsKey))
              {
                for (final k in _salesKeep) k: row[k]!,
                for (final k in _salesIdentity)
                  if (row[k] case final v?) k: v,
              },
      ];
    });
  }

  /// Rating rows (`Date`, `Total Average Rating`) of one package and month
  /// (`yyyyMM`), from the `_overview` file of `stats/ratings`. Null when
  /// Google has no such file.
  Future<List<Map<String, String>>?> googleRatings(
      GoogleReportsSource play, String bucket, String pkg, String month,
      {bool refresh = false}) {
    final prefix = 'stats/ratings/ratings_${pkg}_${month}_';
    return _google(bucket, 'ratings-$pkg-$month', month, refresh: refresh,
        () async {
      final names = (await play.listReports(bucket, prefix))
          .where((n) => n.startsWith(prefix))
          .toList()
        ..sort();
      final file = preferredGoogleOverviewReport(names);
      if (file == null) return null;
      final seen = <String>{};
      return [
        for (final row
            in decodeUtf16Csv(await play.downloadReport(bucket, file)))
          if (_cell(row, 'Package Name')?.trim() == pkg &&
              _monthOf(row['Date']) == month &&
              (row['Total Average Rating'] ?? '').trim().isNotEmpty &&
              seen.add(row['Date']!.trim()))
            {
              'Date': row['Date']!.trim(),
              'Total Average Rating': row['Total Average Rating']!.trim(),
            },
      ];
    });
  }

  /// The saved metrics history of an account ([appleReportSpace],
  /// [googleReportSpace]), as JSON text, or null.
  Future<String?> readHistory(String space) async {
    final store = this.store;
    if (store == null) return null;
    final generation = _generation(space);
    final raw = await _queued(space, () => store.read(space, _historyKey));
    return generation == _generation(space) ? raw : null;
  }

  /// Saves the metrics history of an account, unless it was cleared since
  /// [since] (the [historyGeneration] taken before the refresh started) or is
  /// not one the app keeps.
  Future<void> writeHistory(String space, String json, int since) async {
    final store = this.store;
    bool kept() => since == _generation(space) && _keeps(space);
    if (store == null || !kept()) return;
    await _queued(space, () async {
      if (kept()) await store.write(space, _historyKey, json);
    });
  }

  /// Changes when the account is cleared: a refresh that started before the
  /// clear must not save its history.
  int historyGeneration(String space) => _generation(space);

  static const _historyKey = 'metrics-history';

  /// Forgets every copy of an account, on disk and in memory.
  Future<void> clearApple(String vendor) => _clear(appleReportSpace(vendor));
  Future<void> clearGoogle(String bucket) => _clear(googleReportSpace(bucket));

  Future<void> _clear(String space) {
    _generations[space] = _generation(space) + 1;
    _inflight.removeWhere((k, _) => k.startsWith('$space/'));
    _misses.removeWhere((k, _) => k.startsWith('$space/'));
    _memory.removeWhere((k, _) => k.startsWith('$space/'));
    // Queued after every read and write already asked for: those run first,
    // then this deletes what they wrote.
    return _queued(space, () async => store?.clear(space));
  }

  int _generation(String space) => _generations[space] ?? 0;

  /// Runs [op] after every earlier disk operation of [space], even failed.
  Future<T> _queued<T>(String space, Future<T> Function() op) {
    final previous = _queues[space] ?? Future<void>.value();
    final run = previous.then((_) => op());
    final tail = run.then<void>((_) {}, onError: (_) {});
    _queues[space] = tail;
    tail.whenComplete(() {
      if (identical(_queues[space], tail)) _queues.remove(space);
    }).ignore();
    return run;
  }

  Future<List<Map<String, String>>?> _google(String bucket, String key,
      String month, Future<List<Map<String, String>>?> Function() load,
      {bool refresh = false}) async {
    final space = googleReportSpace(bucket);
    final generation = _generation(space);
    final cached = await _readEntry(space, key, generation, _googleRows);
    if (cached != null &&
        (cached.definitive || (!refresh && cached.fresh(_clock())))) {
      _log.finer('Google $key: copia local');
      return _googleRows(cached);
    }
    final memo = '$space/$key';
    final miss = refresh ? null : _miss(memo);
    if (miss != null) {
      _log.finer('Google $key: sin informe (recordado)');
      if (miss.$2 case final Object error) throw error;
      return null;
    }
    final result = await _once(memo, () async {
      _log.fine('Google $key: se pide a la tienda'
          '${cached == null ? '' : ' (copia caducada)'}');
      final List<Map<String, String>>? rows;
      try {
        rows = await load();
      } catch (_) {
        if (cached != null) return cached;
        rethrow;
      }
      final y = int.parse(month.substring(0, 4));
      final m = int.parse(month.substring(4));
      final definitive =
          !_today.isBefore(DateTime.utc(y, m + 1, kGoogleFinalDayOfNextMonth));
      if (rows == null) {
        return definitive
            ? _write(space, key, generation, definitive: true, none: true)
            : null;
      }
      return _write(space, key, generation, definitive: definitive, rows: rows);
    }, memo);
    if (result == null) return null;
    return _googleRows(result as _Entry);
  }

  (DateTime, Object?)? _miss(String memo) {
    final miss = _misses[memo];
    if (miss == null) return null;
    if (_clock().difference(miss.$1) < kReportMissMemory) return miss;
    _misses.remove(memo);
    return null;
  }

  /// Runs [load] once per [key] at a time. A null result or an error is
  /// remembered under [memo] for [kReportMissMemory].
  Future<Object?> _once(
      String key, Future<Object?> Function() load, String memo) {
    final running = _inflight[key];
    if (running != null) return running;
    final space = memo.substring(0, memo.indexOf('/'));
    final generation = _generation(space);
    // A clear while [load] runs: its outcome is not remembered.
    bool current() => generation == _generation(space);
    final future = () async {
      try {
        final value = await load();
        if (!current()) return value;
        if (value == null) {
          _misses[memo] = (_clock(), null);
        } else {
          _misses.remove(memo);
        }
        return value;
      } catch (e) {
        if (current()) _misses[memo] = (_clock(), e);
        rethrow;
      }
    }();
    _inflight[key] = future;
    future.whenComplete(() {
      if (identical(_inflight[key], future)) _inflight.remove(key);
    }).ignore();
    return future;
  }

  /// The copy of [key], or null. [decode] must read its rows: a copy whose
  /// rows do not decode is damaged, counts as absent and is fetched again.
  /// A read that a clear overtakes ([generation] is stale) finds nothing.
  Future<_Entry?> _readEntry(String space, String key, int generation,
      Object? Function(_Entry) decode) async {
    final remembered = _memory['$space/$key'];
    if (remembered != null) return remembered;
    final store = this.store;
    if (store == null) return null;
    final raw = await _queued(space, () => store.read(space, key));
    if (raw == null || generation != _generation(space)) return null;
    try {
      final entry = _Entry.fromJson(jsonDecode(raw), _copyVersion(space),
          older: space.startsWith('apple-')
              ? _appleCopyWithoutCountries
              : key.startsWith('installs-')
                  ? null
                  : _googleCopyBeforeInstallEvents);
      decode(entry);
      return _memory['$space/$key'] = entry;
    } catch (_) {
      return null;
    }
  }

  /// Keeps [key] unless the account was cleared after the request started
  /// or is not one the app keeps.
  Future<_Entry> _write(String space, String key, int generation,
      {required bool definitive,
      bool none = false,
      List<Object?> rows = const []}) async {
    final entry =
        _Entry(definitive: definitive, none: none, at: _clock(), rows: rows);
    bool kept() => generation == _generation(space) && _keeps(space);
    if (!kept()) return entry;
    _memory['$space/$key'] = entry;
    final store = this.store;
    if (store == null) return entry;
    // Checked again in turn: a clear queued in between wins.
    await _queued(space, () async {
      if (!kept()) return;
      final json = jsonEncode(entry.toJson(_copyVersion(space)));
      await store.write(space, key, json);
    });
    return entry;
  }
}

class _Entry {
  _Entry(
      {required this.definitive,
      required this.none,
      required this.at,
      required this.rows,
      this.outdated = false});
  final bool definitive;

  /// Read from an older format that is still usable.
  final bool outdated;
  final bool none;
  final DateTime at;
  final List<Object?> rows;

  bool fresh(DateTime now) => now.difference(at) < kProvisionalReportLife;

  Map<String, Object?> toJson(int version) => {
        'v': version,
        'state': definitive ? 'definitive' : 'provisional',
        'at': at.toUtc().toIso8601String(),
        if (none) 'none': true,
        'rows': rows,
      };

  static _Entry fromJson(Object? json, int version, {int? older}) {
    final m = json! as Map;
    final outdated = older != null && m['v'] == older;
    if (m['v'] != version && !outdated) {
      throw const FormatException('report copy version');
    }
    final state = m['state'];
    if (state != 'definitive' && state != 'provisional') {
      throw const FormatException('report copy state');
    }
    return _Entry(
      definitive: state == 'definitive',
      none: m['none'] == true,
      at: DateTime.parse(m['at']! as String),
      rows: (m['rows']! as List).toList(),
      outdated: outdated,
    );
  }
}

Map<String, Object?> _appleJson(AppleSalesRow r) => {
      'id': r.appleId,
      'parent': r.parentId,
      'type': r.productType,
      'units': r.units,
      'price': r.customerPrice,
      'currency': r.currency,
      'date': _iso(r.date),
      if (r.country.isNotEmpty) 'country': r.country,
    };

List<AppleSalesRow> _appleRows(_Entry entry) =>
    entry.none ? const [] : entry.rows.map(_appleRow).toList();

List<Map<String, String>>? _googleRows(_Entry entry) => entry.none
    ? null
    : [
        for (final r in entry.rows)
          {
            for (final MapEntry(:key, :value) in (r! as Map).entries)
              key as String: value as String,
          },
      ];

AppleSalesRow _appleRow(Object? json) {
  final m = json! as Map;
  final d = DateTime.parse(m['date']! as String);
  return AppleSalesRow(
    appleId: m['id']! as String,
    parentId: m['parent']! as String,
    productType: m['type']! as String,
    units: m['units']! as int,
    customerPrice: (m['price']! as num).toDouble(),
    currency: m['currency']! as String,
    date: DateTime.utc(d.year, d.month, d.day),
    country: (m['country'] as String?) ?? '',
  );
}

bool _always(String _) => true;

DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

String? _monthOf(String? isoDay) {
  final s = isoDay?.trim() ?? '';
  final m = RegExp(r'^(\d{4})-(\d{2})-\d{2}$').firstMatch(s);
  return m == null ? null : '${m.group(1)}${m.group(2)}';
}
