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
      pendingDrafts: snapshot?.pendingDrafts ?? 0)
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
      Text("Store Desk").font(.caption.bold())
      Spacer()
      Text(entry.period.shortTitle).font(.caption).foregroundStyle(.secondary)
    }
  }

  @ViewBuilder
  private func content(_ f: PeriodFigures) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      header
      Spacer(minLength: 0)
      if family == .systemSmall {
        figure(
          "Downloads", downloads(f), change: entry.downloadsChange, money: false,
          estimated: f.estimated)
        figure("Revenue", revenue(f), change: entry.revenueChange, money: true)
        if entry.adsShown {
          figure("Ads", ads(f), change: entry.adsChange, money: true)
        }
      } else {
        HStack(alignment: .top) {
          figure(
            "Downloads", downloads(f), change: entry.downloadsChange, money: false,
            estimated: f.estimated)
            .frame(maxWidth: .infinity, alignment: .leading)
          figure("Revenue", revenue(f), change: entry.revenueChange, money: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          if entry.adsShown {
            figure("Ads", ads(f), change: entry.adsChange, money: true)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
      Spacer(minLength: 0)
      if family != .systemSmall, entry.pendingDrafts > 0 {
        HStack(alignment: .bottom, spacing: 6) {
          DraftsPill(count: entry.pendingDrafts)
          Spacer(minLength: 0)
          footer(f)
        }
      } else {
        footer(f)
      }
    }
  }

  /// Una cifra. En el pequeño, una fila como en el Resumen del teléfono: el
  /// nombre y el aviso a la izquierda, el valor y el cambio a la derecha.
  @ViewBuilder
  private func figure(
    _ label: LocalizedStringResource, _ value: Text, change: PeriodChange?, money: Bool,
    estimated: Int? = nil
  ) -> some View {
    let name = Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    let amount = value.font(valueFont).lineLimit(1).minimumScaleFactor(0.5)
    if family == .systemSmall {
      VStack(spacing: 0) {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          name.layoutPriority(1)
          Spacer(minLength: 0)
          amount
        }
        if estimated != nil || change != nil {
          HStack(spacing: 4) {
            if let estimated { estimatedNote(estimated) }
            Spacer(minLength: 0)
            if let change { ChangeBadge(change: change, money: money).layoutPriority(1) }
          }
        }
      }
    } else {
      VStack(alignment: .leading, spacing: 0) {
        name
        amount
        if let change { ChangeBadge(change: change, money: money) }
        if let estimated { estimatedNote(estimated) }
      }
    }
  }

  /// Cuántas de las descargas son estimadas, en pequeño.
  private func estimatedNote(_ n: Int) -> some View {
    Text("~\(n) estimated")
      .font(.caption2)
      .foregroundStyle(.secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
  }

  /// Con tres cifras, un poco más pequeñas para que quepan.
  private var valueFont: Font {
    if entry.adsShown {
      return family == .systemSmall ? .body.bold() : .title3.bold()
    }
    return family == .systemSmall ? .title3.bold() : .title.bold()
  }

  private func downloads(_ f: PeriodFigures) -> Text {
    guard let d = f.totalDownloads else { return Text(verbatim: "—") }
    return Text(d, format: .number)
  }

  private func revenue(_ f: PeriodFigures) -> Text { money(f.revenue) }

  private func ads(_ f: PeriodFigures) -> Text { money(f.ads) }

  private func money(_ value: Double?) -> Text {
    guard let v = value else { return Text(verbatim: "—") }
    return Text(v, format: .currency(code: "USD").precision(.fractionLength(v >= 1000 ? 0 : 2)))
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

  @ViewBuilder
  private func footerLines(_ f: PeriodFigures) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if f.revenueMissing.contains("google") {
        Text("No revenue from Google Play").lineLimit(1)
      } else if f.revenueMissing.contains("apple") {
        Text("No revenue from the App Store").lineLimit(1)
      }
      // Con estimadas, los días que faltan ya están en la cifra: basta con su
      // aviso corto.
      if f.estimated == nil, let through = f.dataThrough,
        let day = DayKey.date(through, .current)
      {
        Text("Data until \(day.formatted(.dateTime.day().month()))").lineLimit(1)
      } else if f.partial {
        Text("Some days are missing").lineLimit(1)
      }
      if let synced = entry.syncedAt {
        Text("Updated \(synced, style: .relative) ago").lineLimit(1)
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }
}

/// El cambio frente al periodo anterior, en pequeño: píldora verde con flecha
/// hacia arriba con la mejora, roja hacia abajo con el empeoramiento, o una
/// flecha gris sin texto ni píldora si se mantiene (igual que en la app).
struct ChangeBadge: View {
  let change: PeriodChange
  let money: Bool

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
