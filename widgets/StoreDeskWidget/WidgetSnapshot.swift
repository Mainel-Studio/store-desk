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
  }

  let v: Int
  let generatedAt: Date
  let syncedAt: Date?
  let currency: String
  let revenueMissing: [String]
  let revenueUnconverted: Bool
  let failed: [String]
  let spans: [Span]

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
  var revenue: Double?
  /// Falta algún día, o un mes de Apple cae solo en parte en el periodo.
  var partial = false
  /// Último día con datos si no llega al final del periodo.
  var dataThrough: String?
  /// Tiendas que no dan ingresos (p. ej. Google sin permiso financiero).
  var revenueMissing: [String] = []
}

extension WidgetSnapshot {
  func figures(for period: MetricsPeriod, now: Date, calendar: Calendar = .current)
    -> PeriodFigures
  {
    let (from, through) = period.days(now: now, calendar: calendar)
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
      if last == nil || span.through > last! { last = span.through }
    }
    if failed.contains(where: { $0 >= from && $0 <= through }) {
      out.partial = true
    }
    if let last, last < through { out.dataThrough = last }
    return out
  }
}
