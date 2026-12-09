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
  let syncedAt: Date?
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
    return MetricsEntry(
      date: now, period: period,
      figures: snapshot?.figures(for: period.period, now: now),
      syncedAt: snapshot?.syncedAt ?? snapshot?.generatedAt)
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
        figure("Downloads", downloads(f))
        figure("Revenue", revenue(f))
      } else {
        HStack(alignment: .top) {
          figure("Downloads", downloads(f)).frame(maxWidth: .infinity, alignment: .leading)
          figure("Revenue", revenue(f)).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      Spacer(minLength: 0)
      footer(f)
    }
  }

  private func figure(_ label: LocalizedStringResource, _ value: Text) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(label).font(.caption2).foregroundStyle(.secondary)
      value
        .font(family == .systemSmall ? .title3.bold() : .title.bold())
        .minimumScaleFactor(0.5)
        .lineLimit(1)
    }
  }

  private func downloads(_ f: PeriodFigures) -> Text {
    guard let d = f.downloads else { return Text(verbatim: "—") }
    return Text(d, format: .number)
  }

  private func revenue(_ f: PeriodFigures) -> Text {
    guard let r = f.revenue else { return Text(verbatim: "—") }
    return Text(r, format: .currency(code: "USD").precision(.fractionLength(r >= 1000 ? 0 : 2)))
  }

  @ViewBuilder
  private func footer(_ f: PeriodFigures) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if f.revenueMissing.contains("google") {
        Text("No revenue from Google Play").lineLimit(1)
      } else if f.revenueMissing.contains("apple") {
        Text("No revenue from the App Store").lineLimit(1)
      }
      if let through = f.dataThrough,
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
