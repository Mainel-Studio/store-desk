// Widget de descargas e ingresos recientes (spec widgets-metricas), el mismo
// código para macOS y iOS. El periodo se elige en «Editar widget».

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Configuración

enum PeriodOption: String, AppEnum {
  case today, week, month, quarter, thisMonth

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
  static var caseDisplayRepresentations: [PeriodOption: DisplayRepresentation] = [
    .today: "Today",
    .week: "Last 7 days",
    .month: "Last 30 days",
    .quarter: "Last 90 days",
    .thisMonth: "This month",
  ]

  var period: MetricsPeriod { MetricsPeriod(rawValue: rawValue)! }

  var shortTitle: LocalizedStringResource {
    switch self {
    case .today: "Today"
    case .week: "7 days"
    case .month: "30 days"
    case .quarter: "90 days"
    case .thisMonth: "This month"
    }
  }
}

struct PeriodIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Period"
  static var description = IntentDescription("Downloads and revenue of every app.")

  @Parameter(title: "Period", default: .week)
  var period: PeriodOption
}

// MARK: - Línea de tiempo

struct MetricsEntry: TimelineEntry {
  let date: Date
  let period: PeriodOption
  let figures: PeriodFigures?
  var downloadsChange: PeriodChange? = nil
  var revenueChange: PeriodChange? = nil
  var adsChange: PeriodChange? = nil
  /// AdMob conectado: se enseña la columna Anuncios («—» sin dato).
  var adsShown = false
  let syncedAt: Date?
  /// Borradores por aplicar en todas las apps; el mediano los enseña.
  var pendingDrafts = 0
  /// Descargas de cada día del periodo, para el gráfico del mediano. Vacío si
  /// no hay nada que dibujar.
  var days: [DayDownloads] = []
}

struct MetricsProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> MetricsEntry {
    MetricsEntry(
      date: .now, period: .week,
      figures: PeriodFigures(downloads: 1234, revenue: 567.89), syncedAt: .now)
  }

  func snapshot(for configuration: PeriodIntent, in context: Context) async -> MetricsEntry {
    context.isPreview && WidgetSnapshot.load() == nil
      ? placeholder(in: context) : entry(configuration.period, now: .now)
  }

  func timeline(for configuration: PeriodIntent, in context: Context) async -> Timeline<
    MetricsEntry
  > {
    // La app pide recargar cada vez que guarda cifras nuevas; esto solo
    // cambia de día a medianoche y refresca el «hace X horas».
    let now = Date.now
    let next = min(
      Calendar.current.date(byAdding: .hour, value: 1, to: now)!,
      Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 60))
    return Timeline(entries: [entry(configuration.period, now: now)], policy: .after(next))
  }

  private func entry(_ period: PeriodOption, now: Date) -> MetricsEntry {
    let snapshot = WidgetSnapshot.load()
    let compared = snapshot?.compared(for: period.period, now: now)
    return MetricsEntry(
      date: now, period: period,
      figures: compared?.current,
      downloadsChange: compared?.downloadsChange,
      revenueChange: compared?.revenueChange,
      adsChange: compared?.adsChange,
      adsShown: snapshot?.ads == true,
      syncedAt: snapshot?.syncedAt ?? snapshot?.generatedAt,
      pendingDrafts: snapshot?.pendingDrafts ?? 0,
      days: snapshot?.dailyDownloads(for: period.period, now: now) ?? [])
  }
}

// MARK: - Vistas

struct MetricsWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: MetricsEntry

  var body: some View {
    Group {
      if let figures = entry.figures {
        content(figures)
      } else {
        VStack(alignment: .leading, spacing: 6) {
          header
          Spacer()
          Text("Open Store Desk to load your figures.")
            .font(.callout)
            .foregroundStyle(.secondary)
        }
      }
    }
    .containerBackground(.fill.tertiary, for: .widget)
  }

  private var header: some View {
    HStack {
      // En el pequeño sobra: así las cifras respiran.
      if family != .systemSmall {
        Text("Store Desk").font(.caption.bold())
        if entry.pendingDrafts > 0 { DraftsPill(count: entry.pendingDrafts) }
        Spacer()
      }
      Text(entry.period.shortTitle).font(.caption).foregroundStyle(.secondary)
    }
  }

  private func content(_ f: PeriodFigures) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      header
      Spacer(minLength: 0)
      if family == .systemSmall || entry.days.isEmpty {
        rows(f)
      } else {
        HStack(spacing: 16) {
          rows(f).frame(maxWidth: .infinity)
          VStack(alignment: .leading, spacing: 4) {
            Text("Downloads per day").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            DownloadsChart(days: entry.days)
          }
          .frame(maxWidth: .infinity)
        }
      }
      Spacer(minLength: 0)
      footer(f)
    }
  }

  private func rows(_ f: PeriodFigures) -> some View {
    VStack(spacing: 6) {
      figure("Downloads", downloads(f), change: entry.downloadsChange, money: false)
      figure("Revenue", revenue(f), change: entry.revenueChange, money: true)
      if entry.adsShown {
        figure("Ads", ads(f), change: entry.adsChange, money: true)
      }
    }
  }

  /// Una cifra en una sola línea: el nombre a la izquierda y el valor a la
  /// derecha. En el pequeño, el cambio se queda en su flecha.
  private func figure(
    _ label: LocalizedStringResource, _ value: Text, change: PeriodChange?, money: Bool
  ) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
      Spacer(minLength: 0)
      if let change {
        ChangeBadge(change: change, money: money, arrowOnly: family == .systemSmall)
      }
      value.font(valueFont).lineLimit(1).minimumScaleFactor(0.5)
    }
  }

  /// Con tres cifras, un poco más pequeñas para que quepan.
  private var valueFont: Font {
    entry.adsShown && family == .systemSmall ? .body.bold() : .title3.bold()
  }

  private func downloads(_ f: PeriodFigures) -> Text {
    guard let d = f.totalDownloads else { return Text(verbatim: "—") }
    return Text(d, format: .number)
  }

  private func revenue(_ f: PeriodFigures) -> Text { money(f.revenue) }

  private func ads(_ f: PeriodFigures) -> Text { money(f.ads) }

  private func money(_ value: Double?) -> Text {
    guard let v = value else { return Text(verbatim: "—") }
    return Text(v, format: .currency(code: "USD").precision(.fractionLength(abs(v) >= 100 ? 0 : 2)))
  }

  /// Falta algo: una tienda sin ingresos o días sin datos. El punto del pie
  /// sale naranja; si no, verde.
  private func warning(_ f: PeriodFigures) -> Bool {
    !f.revenueMissing.isEmpty || f.partial
  }

  private func footer(_ f: PeriodFigures) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Circle()
        .fill(warning(f) ? Color.orange : Color.green)
        .frame(width: 6, height: 6)
        .accessibilityHidden(true)
      footerLines(f)
    }
  }

  /// En el mediano caben en una línea; en el pequeño, una debajo de otra.
  @ViewBuilder
  private func footerLines(_ f: PeriodFigures) -> some View {
    let lines = notes(f)
    Group {
      if family == .systemSmall {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(lines.indices, id: \.self) { i in lines[i].lineLimit(1) }
        }
      } else if let first = lines.first {
        lines.dropFirst().reduce(first) { $0 + Text(verbatim: " · ") + $1 }
          .lineLimit(1)
          .minimumScaleFactor(0.7)
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }

  private func notes(_ f: PeriodFigures) -> [Text] {
    var out: [Text] = []
    if f.revenueMissing.contains("google") {
      out.append(Text("No revenue from Google Play"))
    } else if f.revenueMissing.contains("apple") {
      out.append(Text("No revenue from the App Store"))
    }
    // Con estimadas, los días que faltan ya están en la cifra: basta con decir
    // cuántas son.
    if let estimated = f.estimated {
      out.append(Text("~\(estimated) estimated"))
    } else if let through = f.dataThrough, let day = DayKey.date(through, .current) {
      out.append(Text("Data until \(day.formatted(.dateTime.day().month()))"))
    } else if f.partial {
      out.append(Text("Some days are missing"))
    }
    if let synced = entry.syncedAt {
      out.append(Text("Updated \(synced, style: .relative) ago"))
    }
    return out
  }
}

/// Las descargas de cada día en barras; las estimadas, más claras.
struct DownloadsChart: View {
  let days: [DayDownloads]

  var body: some View {
    let top = max(days.map(\.total).max() ?? 0, 1)
    GeometryReader { area in
      HStack(alignment: .bottom, spacing: days.count > 40 ? 0.5 : 2) {
        ForEach(days, id: \.day) { day in
          VStack(spacing: 0) {
            Rectangle().fill(Color.blue.opacity(0.35))
              .frame(height: area.size.height * day.estimated / top)
            Rectangle().fill(Color.blue)
              .frame(height: area.size.height * day.published / top)
          }
          .frame(maxWidth: .infinity)
        }
      }
      .frame(maxHeight: .infinity, alignment: .bottom)
    }
    .accessibilityHidden(true)
  }
}

/// El cambio frente al periodo anterior, en pequeño: píldora verde con flecha
/// hacia arriba con la mejora, roja hacia abajo con el empeoramiento, o una
/// flecha gris sin texto ni píldora si se mantiene (igual que en la app).
struct ChangeBadge: View {
  let change: PeriodChange
  let money: Bool
  /// Solo la flecha de color, para el widget pequeño. VoiceOver sigue leyendo
  /// cuánto cambia.
  var arrowOnly = false

  private var amount: String {
    if let p = change.percent {
      return (Double(p) / 100).formatted(.percent.precision(.fractionLength(0)))
    }
    return money
      ? change.difference.formatted(.currency(code: "USD").precision(.fractionLength(0)))
      : Int(change.difference).formatted(.number)
  }

  var body: some View {
    let amount = self.amount
    switch change.trend {
    case .up where arrowOnly:
      Image(systemName: "arrow.up")
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.green)
        .accessibilityLabel(Text("Up \(amount) on the previous period"))
    case .down where arrowOnly:
      Image(systemName: "arrow.down")
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.red)
        .accessibilityLabel(Text("Down \(amount) on the previous period"))
    case .up:
      Label("+\(amount)", systemImage: "arrow.up")
        .labelStyle(BadgeLabelStyle())
        .foregroundStyle(.green)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Color.green.opacity(0.15), in: Capsule())
        .accessibilityLabel(Text("Up \(amount) on the previous period"))
    case .down:
      Label("−\(amount)", systemImage: "arrow.down")
        .labelStyle(BadgeLabelStyle())
        .foregroundStyle(.red)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Color.red.opacity(0.15), in: Capsule())
        .accessibilityLabel(Text("Down \(amount) on the previous period"))
    case .stable:
      Image(systemName: "arrow.right")
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
        .accessibilityLabel(Text("Stable on the previous period"))
    }
  }
}

/// Los borradores por aplicar, en una píldora azul (solo el mediano).
struct DraftsPill: View {
  let count: Int

  var body: some View {
    Text("\(count) drafts to apply")
      .font(.caption2.weight(.semibold))
      .lineLimit(1)
      .foregroundStyle(.blue)
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(Color.blue.opacity(0.15), in: Capsule())
      .layoutPriority(1)
  }
}

private struct BadgeLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 1) {
      configuration.icon
      configuration.title.monospacedDigit()
    }
    .font(.caption2.weight(.semibold))
    .lineLimit(1)
  }
}

// MARK: - Widget

@main
struct StoreDeskWidgetBundle: WidgetBundle {
  var body: some Widget { MetricsWidget() }
}

struct MetricsWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "StoreDeskMetrics", intent: PeriodIntent.self, provider: MetricsProvider()
    ) { entry in
      MetricsWidgetView(entry: entry)
    }
    .configurationDisplayName("Downloads and revenue")
    .description("Recent downloads and net revenue (sales minus refunds) of every app.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
