// Lee el resumen que guarda Store Desk en el App Group (spec widgets-metricas)
// y suma el periodo elegido. Es el espejo de
// packages/store_desk_core/lib/src/domain/widget_snapshot.dart: si cambia el
// formato allí, cambia aquí. El widget nunca llama a las tiendas.

import Foundation

enum StoreDeskGroup {
  #if os(macOS)
    /// En macOS los App Groups llevan delante el Team ID.
    static let id = "MJ9P3QK34V.com.mainelstudio.store-desk"
  #else
    static let id = "group.com.mainelstudio.store-desk"
  #endif
  static let fileName = "widget-snapshot.json"

  static var fileURL: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: id)?
      .appendingPathComponent(fileName)
  }
}

struct WidgetSnapshot: Decodable {
  static let version = 1

  struct Span: Decodable {
    /// Días como «aaaa-mm-dd»: fechas de calendario, sin hora ni zona.
    let from: String
    let through: String
    let downloads: Int?
    /// Ingresos netos (ventas menos devoluciones) en US$.
    let revenue: Double?
    /// Anuncios de AdMob en US$; nil si AdMob no tiene dato en este tramo.
    let ads: Double?
  }

  let v: Int
  let generatedAt: Date
  let syncedAt: Date?
  let currency: String
  let revenueMissing: [String]
  let revenueUnconverted: Bool
  let failed: [String]
  let spans: [Span]
  /// AdMob conectado. Un resumen de la versión anterior no lo trae: nil.
  let ads: Bool?
  /// Algún importe de anuncios no tenía tipo de cambio y quedó fuera.
  let adsUnconverted: Bool?
  /// Borradores locales por aplicar en todas las apps. Solo viene si hay
  /// alguno; un resumen anterior no lo trae: nil.
  let pendingDrafts: Int?
  /// Descargas estimadas con Firebase por día, un mapa por ficha de tienda. Un
  /// resumen anterior no lo trae: nil.
  let estimates: [[String: Double]]?

  static func load(from url: URL? = StoreDeskGroup.fileURL) -> WidgetSnapshot? {
    guard let url, let data = try? Data(contentsOf: url) else { return nil }
    return decode(data)
  }

  static func decode(_ data: Data) -> WidgetSnapshot? {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let raw = try decoder.singleValueContainer().decode(String.self)
      let precise = ISO8601DateFormatter()
      precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      if let date = precise.date(from: raw) ?? ISO8601DateFormatter().date(from: raw) {
        return date
      }
      throw DecodingError.dataCorrupted(
        .init(codingPath: decoder.codingPath, debugDescription: "fecha: \(raw)"))
    }
    guard let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data),
      snapshot.v == version
    else { return nil }
    return snapshot
  }
}

/// Los periodos que se eligen en «Editar widget».
enum MetricsPeriod: String, CaseIterable {
  case today, week, month, quarter, thisMonth

  /// Primer y último día del periodo. Igual que el Resumen de la app: «7 días»
  /// va de hoy menos 7 días a hoy.
  func days(now: Date, calendar: Calendar = .current) -> (from: String, through: String) {
    let today = calendar.startOfDay(for: now)
    let start: Date
    switch self {
    case .today: start = today
    case .week: start = calendar.date(byAdding: .day, value: -7, to: today)!
    case .month: start = calendar.date(byAdding: .day, value: -30, to: today)!
    case .quarter: start = calendar.date(byAdding: .day, value: -90, to: today)!
    case .thisMonth:
      start = calendar.date(from: calendar.dateComponents([.year, .month], from: today))!
    }
    return (DayKey.of(start, calendar), DayKey.of(today, calendar))
  }
}

enum DayKey {
  static func of(_ date: Date, _ calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }

  static func date(_ key: String, _ calendar: Calendar) -> Date? {
    let parts = key.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }
}

/// Las cifras de un periodo.
struct PeriodFigures: Equatable {
  /// Nil: ningún día del periodo tiene dato. Nunca se enseña como 0.
  var downloads: Int?
  /// Descargas estimadas de los días sin publicar; nil si no hay. No entran en
  /// la comparación con el periodo anterior.
  var estimated: Int?
  var revenue: Double?
  /// Anuncios de AdMob en US$; nil si ningún día del periodo tiene dato.
  var ads: Double?
  /// Falta algún día, o un mes de Apple cae solo en parte en el periodo.
  var partial = false
  /// Último día con datos si no llega al final del periodo.
  var dataThrough: String?
  /// Tiendas que no dan ingresos (p. ej. Google sin permiso financiero).
  var revenueMissing: [String] = []

  /// Lo que se enseña: las publicadas más las estimadas, como en la app.
  var totalDownloads: Int? {
    guard let estimated else { return downloads }
    return (downloads ?? 0) + estimated
  }
}

/// Las cifras del widget, en el orden en que se enseñan.
enum Metric: CaseIterable { case downloads, revenue, ads }

/// Una cifra en cada día de un periodo.
struct DaySeries: Equatable {
  struct Day: Equatable {
    /// Nil: ese día no tiene dato. Nunca es negativo.
    var published: Double?
    var estimated = 0.0
    var total: Double { (published ?? 0) + estimated }
    var hasData: Bool { published != nil || estimated > 0 }
  }
  let metric: Metric
  let days: [Day]
}

/// Hacia dónde fue una cifra frente al periodo anterior. Espejo de
/// packages/store_desk_core/lib/src/core/period_change.dart.
struct PeriodChange: Equatable {
  enum Trend: Equatable { case up, down, stable }
  let trend: Trend
  /// Porcentaje redondeado, sin signo; nil si antes era 0 (vale [difference]).
  let percent: Int?
  /// Diferencia absoluta, sin signo.
  let difference: Double

  /// Estable si el porcentaje redondea a 0, o si los dos son 0.
  static func between(_ current: Double, _ previous: Double) -> PeriodChange? {
    guard current.isFinite, previous.isFinite, current >= 0, previous >= 0 else { return nil }
    let difference = current - previous
    if previous == 0 {
      return current == 0
        ? PeriodChange(trend: .stable, percent: 0, difference: 0)
        : PeriodChange(trend: .up, percent: nil, difference: difference)
    }
    // Igual que `round()` de Dart: la mitad se aleja del cero.
    let percent = Int((abs(difference) / previous * 100).rounded(.toNearestOrAwayFromZero))
    if percent == 0 { return PeriodChange(trend: .stable, percent: 0, difference: 0) }
    return PeriodChange(
      trend: difference > 0 ? .up : .down, percent: percent, difference: abs(difference))
  }
}

/// Las cifras de un periodo y su cambio frente al anterior.
struct ComparedFigures: Equatable {
  var current: PeriodFigures
  /// Nil cuando la comparación engañaría: faltan días en uno de los dos
  /// periodos o no hay dato.
  var downloadsChange: PeriodChange?
  var revenueChange: PeriodChange?
  var adsChange: PeriodChange?
}

extension WidgetSnapshot.Span {
  /// Lleva descargas o ventas (no solo anuncios).
  var hasStoreData: Bool { downloads != nil || revenue != nil }
}

extension WidgetSnapshot {
  /// Las cifras de [period] y su cambio frente a los mismos días justo antes
  /// (tantos como los que tienen dato ahora).
  func compared(for period: MetricsPeriod, now: Date, calendar: Calendar = .current)
    -> ComparedFigures
  {
    let (from, through) = period.days(now: now, calendar: calendar)
    let current = figures(from: from, through: through)
    var out = ComparedFigures(current: current)
    guard !current.partial,
      let start = DayKey.date(from, calendar),
      let end = DayKey.date(current.dataThrough ?? through, calendar),
      let days = calendar.dateComponents([.day], from: start, to: end).day,
      let last = calendar.date(byAdding: .day, value: -1, to: start),
      let first = calendar.date(byAdding: .day, value: -days, to: last)
    else { return out }
    let before = (from: DayKey.of(first, calendar), through: DayKey.of(last, calendar))
    let previous = figures(from: before.from, through: before.through)
    // Un día sin guardar no se lee como 0: sin todos, no se compara.
    guard !previous.partial, previous.dataThrough == nil,
      covers(from: first, through: last, calendar: calendar)
    else { return out }
    if let now = current.downloads, let then = previous.downloads {
      out.downloadsChange = PeriodChange.between(Double(now), Double(then))
    }
    if !revenueUnconverted, let now = current.revenue, let then = previous.revenue {
      out.revenueChange = PeriodChange.between(now, then)
    }
    if adsUnconverted != true, let now = current.ads, let then = previous.ads {
      out.adsChange = PeriodChange.between(now, then)
    }
    return out
  }

  /// Si cada día de [from]…[through] está en algún tramo.
  /// Solo cuentan los tramos con datos de las tiendas: un día con solo
  /// anuncios no hace comparable el periodo de descargas y ventas.
  func covers(from: Date, through: Date, calendar: Calendar) -> Bool {
    var day = from
    while day <= through {
      let key = DayKey.of(day, calendar)
      guard
        spans.contains(where: {
          $0.hasStoreData && $0.from <= key && key <= $0.through
        })
      else { return false }
      day = calendar.date(byAdding: .day, value: 1, to: day)!
    }
    return true
  }

  /// Las cifras de cada día de [period]. Vacío con un solo día o si ninguna
  /// tiene nada que dibujar.
  func daily(
    _ metrics: [Metric], for period: MetricsPeriod, now: Date, calendar: Calendar = .current
  ) -> [DaySeries] {
    let (from, through) = period.days(now: now, calendar: calendar)
    guard from < through, var date = DayKey.date(from, calendar) else { return [] }
    var keys: [String] = []
    while DayKey.of(date, calendar) <= through {
      keys.append(DayKey.of(date, calendar))
      guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
      date = next
    }
    let out = metrics.map { metric in
      var published: [String: Double] = [:]
      // Un mes entero de Apple no se puede repartir por días.
      for span in spans where span.from == span.through {
        let value: Double?
        switch metric {
        case .downloads: value = span.downloads.map(Double.init)
        case .revenue: value = span.revenue
        case .ads: value = span.ads
        }
        if let value { published[span.from, default: 0] += value }
      }
      var guessed: [String: Double] = [:]
      if metric == .downloads {
        for days in estimates ?? [] { guessed.merge(days, uniquingKeysWith: +) }
      }
      return DaySeries(
        metric: metric,
        days: keys.map { key in
          DaySeries.Day(published: published[key].map { max($0, 0) }, estimated: guessed[key] ?? 0)
        })
    }
    return out.contains { $0.days.contains { $0.total > 0 } } ? out : []
  }

  func figures(for period: MetricsPeriod, now: Date, calendar: Calendar = .current)
    -> PeriodFigures
  {
    let (from, through) = period.days(now: now, calendar: calendar)
    return figures(from: from, through: through)
  }

  func figures(from: String, through: String) -> PeriodFigures {
    var out = PeriodFigures(revenueMissing: revenueMissing)
    var last: String?
    // Las claves «aaaa-mm-dd» se ordenan igual que las fechas.
    for span in spans {
      if span.through < from || span.from > through { continue }
      if span.from < from || span.through > through {
        out.partial = true
        continue
      }
      if let d = span.downloads { out.downloads = (out.downloads ?? 0) + d }
      if let r = span.revenue { out.revenue = (out.revenue ?? 0) + r }
      if let a = span.ads { out.ads = (out.ads ?? 0) + a }
      // «Datos hasta el X» habla de las tiendas, no de AdMob.
      if span.hasStoreData, last == nil || span.through > last! { last = span.through }
    }
    if failed.contains(where: { $0 >= from && $0 <= through }) {
      out.partial = true
    }
    for days in estimates ?? [] {
      let inside = days.filter { $0.key >= from && $0.key <= through }
      if inside.isEmpty { continue }
      // Redondeada por ficha, igual que en la app.
      let own = inside.values.reduce(0, +).rounded()
      out.estimated = (out.estimated ?? 0) + Int(own)
    }
    if let last, last < through { out.dataThrough = last }
    return out
  }
}
