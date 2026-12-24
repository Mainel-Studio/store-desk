// Widget de descargas e ingresos recientes (spec widgets-metricas), el mismo
// código para macOS y iOS. El periodo, las cifras y el gráfico se eligen en
// «Editar widget».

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

/// Qué enseña el gráfico del mediano. Ingresos y anuncios se combinan porque
/// los dos son US$; las descargas no comparten escala con ellos.
enum ChartOption: String, AppEnum {
  case downloads, revenue, ads, revenueAndAds

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Chart"
  static var caseDisplayRepresentations: [ChartOption: DisplayRepresentation] = [
    .downloads: "Downloads",
    .revenue: "Revenue",
    .ads: "Ads",
    .revenueAndAds: "Revenue and ads",
  ]

  var metrics: [Metric] {
    switch self {
    case .downloads: [.downloads]
    case .revenue: [.revenue]
    case .ads: [.ads]
    case .revenueAndAds: [.revenue, .ads]
    }
  }
}

enum ChartStyleOption: String, AppEnum {
  case bars, line

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Chart type"
  static var caseDisplayRepresentations: [ChartStyleOption: DisplayRepresentation] = [
    .bars: "Bars",
    .line: "Line",
  ]
}

struct PeriodIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Period"
  static var description = IntentDescription("Downloads and revenue of every app.")

  @Parameter(title: "Period", default: .week)
  var period: PeriodOption

  @Parameter(title: "Downloads", default: true)
  var downloads: Bool

  @Parameter(title: "Revenue", default: true)
  var revenue: Bool

  @Parameter(title: "Ads", default: true)
  var ads: Bool

  @Parameter(title: "Chart", default: .downloads)
  var chart: ChartOption

  @Parameter(title: "Chart type", default: .bars)
  var chartStyle: ChartStyleOption

  /// Las cifras elegidas. Sin ninguna, todas: un widget vacío no sirve.
  var metrics: [Metric] {
    var out: [Metric] = []
    if downloads { out.append(.downloads) }
    if revenue { out.append(.revenue) }
    if ads { out.append(.ads) }
    return out.isEmpty ? Metric.allCases : out
  }

  /// El pequeño no lleva gráfico: solo se eligen el periodo y las cifras.
  static var parameterSummary: some ParameterSummary {
    When(widgetFamily: .equalTo, .systemMedium) {
      Summary {
        \.$period
        \.$downloads
        \.$revenue
        \.$ads
        \.$chart
        \.$chartStyle
      }
    } otherwise: {
      Summary {
        \.$period
        \.$downloads
        \.$revenue
        \.$ads
      }
    }
  }
}

// MARK: - Línea de tiempo

struct MetricsEntry: TimelineEntry {
  var date: Date
  let period: PeriodOption
  let figures: PeriodFigures?
  var downloadsChange: PeriodChange? = nil
  var revenueChange: PeriodChange? = nil
  var adsChange: PeriodChange? = nil
  /// Las cifras que se enseñan. Anuncios, solo con AdMob conectado («—» sin
  /// dato).
  var metrics: [Metric] = [.downloads, .revenue]
  let syncedAt: Date?
  /// Borradores por aplicar en todas las apps; el mediano los enseña.
  var pendingDrafts = 0
  /// Lo que dibuja el gráfico del mediano. Vacío si no hay nada que dibujar.
  var series: [DaySeries] = []
  var chartStyle = ChartStyleOption.bars
}

struct MetricsProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> MetricsEntry {
    MetricsEntry(
      date: .now, period: .week,
      figures: PeriodFigures(downloads: 1234, revenue: 567.89), syncedAt: .now)
  }

  func snapshot(for configuration: PeriodIntent, in context: Context) async -> MetricsEntry {
    context.isPreview && WidgetSnapshot.load() == nil
      ? placeholder(in: context) : entry(configuration, now: .now)
  }

  func timeline(for configuration: PeriodIntent, in context: Context) async -> Timeline<
    MetricsEntry
  > {
    // La app pide recargar cada vez que guarda cifras nuevas; esto solo
    // cambia de día a medianoche y refresca el «hace 12 min».
    let now = Date.now
    let next = min(
      Calendar.current.date(byAdding: .hour, value: 1, to: now)!,
      Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 60))
    // Una entrada cada 5 minutos, solo para que el «hace 12 min» avance.
    let first = entry(configuration, now: now)
    let entries = stride(from: 0, to: next.timeIntervalSince(now), by: 300).map { seconds in
      var later = first
      later.date = now.addingTimeInterval(seconds)
      return later
    }
    return Timeline(entries: entries, policy: .after(next))
  }

  private func entry(_ configuration: PeriodIntent, now: Date) -> MetricsEntry {
    let period = configuration.period
    let snapshot = WidgetSnapshot.load()
    let compared = snapshot?.compared(for: period.period, now: now)
    // Sin AdMob no hay anuncios que enseñar. Si era lo único elegido, se queda
    // y sale «—».
    let withData = configuration.metrics.filter { $0 != .ads || snapshot?.ads == true }
    return MetricsEntry(
      date: now, period: period,
      figures: compared?.current,
      downloadsChange: compared?.downloadsChange,
      revenueChange: compared?.revenueChange,
      adsChange: compared?.adsChange,
      metrics: withData.isEmpty ? configuration.metrics : withData,
      syncedAt: snapshot?.syncedAt ?? snapshot?.generatedAt,
      pendingDrafts: snapshot?.pendingDrafts ?? 0,
      series: snapshot?.daily(configuration.chart.metrics, for: period.period, now: now) ?? [],
      chartStyle: configuration.chartStyle)
  }
}

// MARK: - Vistas

struct MetricsWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: MetricsEntry

  var body: some View {
    MetricsCard(entry: entry, family: family)
      .containerBackground(.fill.tertiary, for: .widget)
  }
}

struct MetricsCard: View {
  let entry: MetricsEntry
  let family: WidgetFamily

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
      if family == .systemSmall || entry.series.isEmpty {
        rows(f)
      } else {
        figuresAndChart(f)
      }
      Spacer(minLength: 0)
      footer(f)
    }
  }

  /// Qué enseña el gráfico; con dos cifras, cada una con su color.
  /// Es un solo texto para que, si no cabe, encoja todo por igual.
  private var legend: some View {
    legendText
      .font(.caption2)
      .foregroundStyle(.secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
  }

  private var legendText: Text {
    if entry.series.count == 1, let only = entry.series.first {
      return Text(only.metric.perDay)
    }
    return entry.series.enumerated().reduce(Text(verbatim: "")) { text, item in
      text + Text(verbatim: item.offset == 0 ? "" : " ")
        + Text(verbatim: "• ").bold().foregroundStyle(item.element.metric.color)
        + Text(item.element.metric.name)
    }
  }

  /// Las cifras ocupan lo que necesitan y el gráfico, el resto. Antes que
  /// encoger las cifras se quitan los porcentajes, en todas las filas a la vez.
  @ViewBuilder
  private func figuresAndChart(_ f: PeriodFigures) -> some View {
    if entry.metrics.count == 1 {
      HStack(spacing: 12) {
        rows(f)
        chart
      }
    } else {
      ViewThatFits(in: .horizontal) {
        ForEach(rowStyles, id: \.self) { style in
          HStack(spacing: 12) {
            table(f, style).fixedSize(horizontal: true, vertical: false)
            chart
          }
        }
      }
    }
  }

  private var chart: some View {
    VStack(alignment: .leading, spacing: 4) {
      legend
      DailyChart(series: entry.series, style: entry.chartStyle)
    }
    .frame(minWidth: 80, idealWidth: 80, maxWidth: .infinity)
  }

  @ViewBuilder
  private func rows(_ f: PeriodFigures) -> some View {
    if entry.metrics.count == 1, let only = entry.metrics.first {
      single(only, f)
    } else {
      ViewThatFits(in: .horizontal) {
        ForEach(rowStyles, id: \.self) { table(f, $0) }
      }
    }
  }

  private struct RowStyle: Hashable {
    let font: Font
    let arrowOnly: Bool
  }

  /// De más a menos ancho: se usa el primero que cabe, así que todas las cifras
  /// tienen el mismo tamaño. El pequeño solo lleva flechas.
  private var rowStyles: [RowStyle] {
    let fonts: [Font] = entry.metrics.count > 2 ? [.title3, .body] : [.title2, .title3, .body]
    let full = family == .systemSmall ? [] : fonts.map { RowStyle(font: $0, arrowOnly: false) }
    return full + (fonts + [.subheadline, .footnote]).map { RowStyle(font: $0, arrowOnly: true) }
  }

  /// Una cifra por línea: el nombre a la izquierda y el valor a la derecha.
  private func table(_ f: PeriodFigures, _ style: RowStyle) -> some View {
    Grid(
      alignment: .trailing, horizontalSpacing: family == .systemSmall ? 2 : 4, verticalSpacing: 6
    ) {
      ForEach(entry.metrics, id: \.self) { metric in
        GridRow(alignment: .firstTextBaseline) {
          Text(metric.name)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
          if let delta = change(metric) {
            ChangeBadge(change: delta, money: metric != .downloads, arrowOnly: style.arrowOnly)
              .fixedSize()
          } else {
            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
          }
          value(metric, f).font(style.font.bold()).lineLimit(1).minimumScaleFactor(0.5)
        }
      }
    }
  }

  /// Con una sola cifra hay sitio: el valor en grande y el cambio entero.
  private func single(_ metric: Metric, _ f: PeriodFigures) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 4) {
        Text(metric.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        if let delta = change(metric) {
          ChangeBadge(change: delta, money: metric != .downloads)
        }
      }
      value(metric, f).font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.5)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func change(_ metric: Metric) -> PeriodChange? {
    switch metric {
    case .downloads: entry.downloadsChange
    case .revenue: entry.revenueChange
    case .ads: entry.adsChange
    }
  }

  private func value(_ metric: Metric, _ f: PeriodFigures) -> Text {
    switch metric {
    case .downloads: downloads(f)
    case .revenue: money(f.revenue)
    case .ads: money(f.ads)
    }
  }

  /// Sale en las cifras o en el gráfico: el pie solo avisa de lo que se ve.
  private func shows(_ metric: Metric) -> Bool {
    entry.metrics.contains(metric)
      || (family != .systemSmall && entry.series.contains { $0.metric == metric })
  }

  private func downloads(_ f: PeriodFigures) -> Text {
    guard let d = f.totalDownloads else { return Text(verbatim: "—") }
    return Text(d, format: .number)
  }

  private func money(_ value: Double?) -> Text {
    guard let v = value else { return Text(verbatim: "—") }
    // En el pequeño, «$» en vez de «US$»: deja sitio a la cifra.
    return Text(
      v,
      format: .currency(code: "USD")
        .presentation(family == .systemSmall ? .narrow : .standard)
        .precision(.fractionLength(abs(v) >= 100 ? 0 : 2)))
  }

  /// Falta algo: una tienda sin ingresos o días sin datos. El punto del pie
  /// sale naranja; si no, verde.
  private func warning(_ f: PeriodFigures) -> Bool {
    (shows(.revenue) && !f.revenueMissing.isEmpty) || f.partial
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
          ForEach(lines.indices, id: \.self) { i in lines[i].lineLimit(1).minimumScaleFactor(0.7) }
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
    if !shows(.revenue) {
      // Sin ingresos a la vista no hay nada que avisar de ellos.
    } else if f.revenueMissing.contains("google") {
      out.append(Text("No revenue from Google Play"))
    } else if f.revenueMissing.contains("apple") {
      out.append(Text("No revenue from the App Store"))
    }
    // Con estimadas, los días que faltan ya están en la cifra: basta con decir
    // cuántas son.
    if shows(.downloads), let estimated = f.estimated {
      out.append(Text("~\(estimated) estimated"))
    } else if shows(.downloads) || shows(.revenue), let through = f.dataThrough,
      let day = DayKey.date(through, .current) {
      out.append(Text("Data until \(day.formatted(.dateTime.day().month()))"))
    } else if f.partial {
      out.append(Text("Some days are missing"))
    }
    if let synced = entry.syncedAt {
      out.append(updated(synced))
    }
    return out
  }

  /// «Actualizado hace 12 min», sin segundos.
  private func updated(_ synced: Date) -> Text {
    guard entry.date.timeIntervalSince(synced) >= 60 else { return Text("Updated just now") }
    let formatter = RelativeDateTimeFormatter()
    formatter.unitsStyle = .short
    return Text("Updated \(formatter.localizedString(for: synced, relativeTo: entry.date))")
  }
}

extension Metric {
  var color: Color {
    switch self {
    case .downloads: .blue
    case .revenue: .green
    case .ads: .orange
    }
  }

  var name: LocalizedStringResource {
    switch self {
    case .downloads: "Downloads"
    case .revenue: "Revenue"
    case .ads: "Ads"
    }
  }

  var perDay: LocalizedStringResource {
    switch self {
    case .downloads: "Downloads per day"
    case .revenue: "Revenue per day"
    case .ads: "Ads per day"
    }
  }
}

/// Las cifras de cada día, en barras apiladas o en líneas. Lo estimado va más
/// claro en las barras y con línea discontinua en las líneas. Un día con más
/// devoluciones que ventas se queda en 0.
struct DailyChart: View {
  let series: [DaySeries]
  let style: ChartStyleOption

  var body: some View {
    GeometryReader { area in
      switch style {
      case .bars: bars(area.size.height)
      case .line: lines(area.size)
      }
    }
    .accessibilityHidden(true)
  }

  private func bars(_ height: CGFloat) -> some View {
    let count = series.first?.days.count ?? 0
    let totals = (0..<count).map { i in series.reduce(0) { $0 + $1.days[i].total } }
    let top = max(totals.max() ?? 0, 0.01)
    return HStack(alignment: .bottom, spacing: count > 40 ? 0.5 : 2) {
      ForEach(0..<count, id: \.self) { i in
        VStack(spacing: 0) {
          ForEach(series.reversed(), id: \.metric) { one in
            Rectangle().fill(one.metric.color.opacity(0.35))
              .frame(height: height * one.days[i].estimated / top)
            Rectangle().fill(one.metric.color)
              .frame(height: height * (one.days[i].published ?? 0) / top)
          }
        }
        .frame(maxWidth: .infinity)
      }
    }
    .frame(maxHeight: .infinity, alignment: .bottom)
  }

  private func lines(_ size: CGSize) -> some View {
    let top = max(series.flatMap(\.days).map(\.total).max() ?? 0, 0.01)
    return ZStack {
      ForEach(series, id: \.metric) { one in
        path(one, estimated: false, size: size, top: top)
          .stroke(one.metric.color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        path(one, estimated: true, size: size, top: top)
          .stroke(one.metric.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
      }
    }
  }

  /// Une los días con dato. Un tramo es estimado si lo es el día al que llega.
  private func path(_ one: DaySeries, estimated: Bool, size: CGSize, top: Double) -> Path {
    let step = size.width / CGFloat(max(one.days.count - 1, 1))
    // Un punto de margen para que el trazo no se corte arriba ni abajo.
    let height = size.height - 2
    var path = Path()
    var last: CGPoint?
    for (i, day) in one.days.enumerated() where day.hasData {
      let point = CGPoint(x: CGFloat(i) * step, y: 1 + height * (1 - day.total / top))
      if let last, (day.estimated > 0) == estimated {
        path.move(to: last)
        path.addLine(to: point)
      }
      last = point
    }
    return path
  }
}

/// El cambio frente al periodo anterior, en pequeño: píldora verde con flecha
/// hacia arriba con la mejora, roja hacia abajo con el empeoramiento, o una
/// flecha gris sin texto ni píldora si se mantiene (igual que en la app).
struct ChangeBadge: View {
  let change: PeriodChange
  let money: Bool
  /// Solo la flecha de color, cuando no cabe más. VoiceOver sigue leyendo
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
