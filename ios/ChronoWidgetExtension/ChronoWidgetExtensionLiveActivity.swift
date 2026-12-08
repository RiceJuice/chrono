import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ChronoWidgetExtensionBundle: WidgetBundle {
  var body: some Widget {
    ChronoCalendarHomeWidget()
    if #available(iOS 16.1, *) {
      ChronoScheduleLiveActivity()
    }
  }
}

// MARK: - Attribute und Zustand

/// Muss zum Typ des live_activities-Plugins passen (Name und `id`), sonst kann
/// ActivityKit per Push gestartete Activities nicht zuordnen.
struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
  public typealias LiveDeliveryData = ContentState

  /// Vollstaendiger Zustand aus dem Server-Push (APNs `content-state`).
  /// Lokal ueber das Plugin gestartete Activities tragen hier nur `appGroupId`;
  /// ihre Felder liegen in den App-Group-UserDefaults (siehe [LiveActivityFields]).
  public struct ContentState: Codable, Hashable {
    var appGroupId: String?
    var kind: String?
    var dayDate: String?
    var segmentsJson: String?
    var activityStartMs: Double?
    var dayEndMs: Double?
    var remainingLessons: Int?
    var currentIndex: Int?
    var currentTitle: String?
    var currentSubtitle: String?
    var hasNext: Bool?
    var nextTitle: String?
    var nextSubtitle: String?
    var segmentStartMs: Double?
    var segmentEndMs: Double?
    var accentColor: String?
    var isMeal: Bool?
    var imageUrl: String?
    var eventId: String?
    var isPreStart: Bool?
  }

  var id = UUID()
}

extension LiveActivitiesAppAttributes {
  /// Schluessel, unter dem das Plugin die Felder in den UserDefaults ablegt.
  func prefixedKey(_ key: String) -> String {
    return "\(id)_\(key)"
  }
}

private let sharedDefaults = UserDefaults(suiteName: "group.com.domspatzen.chronoapp")

/// Liest ein Feld aus dem Push-Zustand, sonst aus den UserDefaults des Plugins.
private struct LiveActivityFields {
  let state: LiveActivitiesAppAttributes.ContentState
  let attributes: LiveActivitiesAppAttributes

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    state = context.state
    attributes = context.attributes
  }

  private func stored(_ name: String) -> Any? {
    sharedDefaults?.object(forKey: attributes.prefixedKey(name))
  }

  func string(_ name: String, _ value: String?) -> String {
    value ?? (stored(name) as? String) ?? ""
  }

  func double(_ name: String, _ value: Double?) -> Double {
    value ?? (stored(name) as? NSNumber)?.doubleValue ?? 0
  }

  func int(_ name: String, _ value: Int?) -> Int {
    value ?? (stored(name) as? NSNumber)?.intValue ?? 0
  }

  func bool(_ name: String, _ value: Bool?) -> Bool? {
    value ?? (stored(name) as? NSNumber)?.boolValue
  }

  var kind: String {
    let value = string("kind", state.kind)
    return value.isEmpty ? "schedule" : value
  }
}

private func date(fromMs ms: Double) -> Date {
  Date(timeIntervalSince1970: ms / 1000)
}

// MARK: - Ablaufplan (Konzerte, Reisen)

private struct ScheduleLiveData {
  let eventId: String
  let currentTitle: String
  let currentSubtitle: String
  let hasNext: Bool
  let nextTitle: String
  let nextSubtitle: String
  let segmentStart: Date
  let segmentEnd: Date

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let fields = LiveActivityFields(context: context)
    let state = fields.state
    eventId = fields.string("eventId", state.eventId)
    currentTitle = fields.string("currentTitle", state.currentTitle)
    currentSubtitle = fields.string("currentSubtitle", state.currentSubtitle)
    nextTitle = fields.string("nextTitle", state.nextTitle)
    nextSubtitle = fields.string("nextSubtitle", state.nextSubtitle)
    hasNext = fields.bool("hasNext", state.hasNext) ?? !nextTitle.isEmpty
    segmentStart = date(fromMs: fields.double("segmentStartMs", state.segmentStartMs))
    segmentEnd = date(fromMs: fields.double("segmentEndMs", state.segmentEndMs))
  }

  var hasSegment: Bool { segmentEnd > segmentStart }
}

// MARK: - Stundenplan

/// Eine Stunde aus `segmentsJson`.
private struct TimetableSegment: Decodable {
  let title: String
  let subtitle: String?
  let startMs: Double
  let endMs: Double
  let accentColor: String?
}

private struct TimetableLiveData {
  let dayDate: String
  let currentIndex: Int
  let currentTitle: String
  let currentSubtitle: String
  let hasNext: Bool
  let nextTitle: String
  let nextSubtitle: String
  let segmentStart: Date
  let segmentEnd: Date
  let accentColor: Color
  let isPreStart: Bool

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let fields = LiveActivityFields(context: context)
    let state = fields.state
    dayDate = fields.string("dayDate", state.dayDate)

    var index = fields.int("currentIndex", state.currentIndex)
    var title = fields.string("currentTitle", state.currentTitle)
    var subtitle = fields.string("currentSubtitle", state.currentSubtitle)
    var next = fields.string("nextTitle", state.nextTitle)
    var nextSub = fields.string("nextSubtitle", state.nextSubtitle)
    var hasNextValue = fields.bool("hasNext", state.hasNext) ?? !next.isEmpty
    var accentHex = fields.string("accentColor", state.accentColor)
    var preStart = fields.bool("isPreStart", state.isPreStart) ?? false
    var startMs = fields.double("segmentStartMs", state.segmentStartMs)
    var endMs = fields.double("segmentEndMs", state.segmentEndMs)

    // Ohne gueltiges Zeitfenster aus den Stunden des Tages neu bestimmen,
    // damit kein eingefrorener Countdown erscheint.
    if endMs <= startMs {
      let segments = TimetableLiveData.decodeSegments(fields.string("segmentsJson", state.segmentsJson))
      let activityStartMs = fields.double("activityStartMs", state.activityStartMs)
      let nowMs = Date().timeIntervalSince1970 * 1000
      if let i = segments.firstIndex(where: { nowMs < $0.endMs }) {
        let current = segments[i]
        let following = i + 1 < segments.count ? segments[i + 1] : nil
        index = i
        preStart = nowMs < current.startMs
        startMs = preStart ? (i > 0 ? segments[i - 1].endMs : activityStartMs) : current.startMs
        endMs = preStart ? current.startMs : current.endMs
        title = current.title
        subtitle = current.subtitle ?? ""
        next = following?.title ?? ""
        nextSub = following?.subtitle ?? ""
        hasNextValue = following != nil
        accentHex = current.accentColor ?? accentHex
      }
    }

    currentIndex = index
    currentTitle = title
    currentSubtitle = subtitle
    nextTitle = next
    nextSubtitle = nextSub
    hasNext = hasNextValue
    accentColor = parseHexColor(accentHex)
    isPreStart = preStart
    segmentStart = date(fromMs: startMs)
    segmentEnd = date(fromMs: endMs)
  }

  private static func decodeSegments(_ json: String) -> [TimetableSegment] {
    guard let data = json.data(using: .utf8),
      let segments = try? JSONDecoder().decode([TimetableSegment].self, from: data)
    else { return [] }
    return segments.sorted { $0.startMs < $1.startMs }
  }

  var hasSegment: Bool { segmentEnd > segmentStart }

  /// Kuerzel fuer kompakte Darstellungen (erste drei Zeichen).
  var shortTitle: String {
    let trimmed = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "-" : String(trimmed.prefix(3))
  }

  /// "Danach: Fach · Raum" bzw. Unterrichtsende.
  var followingLine: String {
    guard hasNext else { return "Danach Unterrichtsende" }
    let room = nextSubtitle.isEmpty ? "" : " \u{00B7} " + nextSubtitle
    return "Danach: " + nextTitle + room
  }

  /// Pause zwischen zwei Stunden (nicht der Vorlauf vor der ersten Stunde).
  var isBreak: Bool { isPreStart && currentIndex > 0 }
}

// MARK: - Hilfsfunktionen

private let timeFormatter: DateFormatter = {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "de_DE")
  formatter.dateFormat = "HH:mm"
  return formatter
}()

private func formatTime(_ date: Date) -> String {
  timeFormatter.string(from: date)
}

private func compactTitle(_ title: String) -> String {
  let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
  guard trimmed.count > 10 else { return trimmed }
  return String(trimmed.prefix(9)) + "\u{2026}"
}

private func parseHexColor(_ hex: String) -> Color {
  var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
  if cleaned.hasPrefix("#") { cleaned.removeFirst() }
  guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else {
    return Color(red: 0.07, green: 0.31, blue: 0.19)
  }
  return Color(
    red: Double((value >> 16) & 0xFF) / 255.0,
    green: Double((value >> 8) & 0xFF) / 255.0,
    blue: Double(value & 0xFF) / 255.0
  )
}

private func deepLink(host: String, name: String, value: String) -> URL? {
  guard !value.isEmpty else { return nil }
  var components = URLComponents()
  components.scheme = "chronoapp"
  components.host = host
  components.queryItems = [URLQueryItem(name: name, value: value)]
  return components.url
}

private let secondaryGray = Color(red: 0.67, green: 0.67, blue: 0.67)

// MARK: - Gemeinsame Bausteine

/// Vom System animierter Countdown bis [end]; laeuft ohne Updates weiter.
@available(iOSApplicationExtension 16.1, *)
private struct CountdownText: View {
  let start: Date
  let end: Date

  var body: some View {
    if end > start {
      Text(timerInterval: start...end, countsDown: true, showsHours: false)
        .monospacedDigit()
    }
  }
}

/// Restzeit bis [end] in Stunden und Minuten ("2 Std., 8 Min.", "1 Std.",
/// "45 Min."), die das System ab iOS 18 selbst minutengenau aktualisiert.
/// Die 59 Sekunden Vorlauf runden auf volle Minuten auf, wie bei einem
/// Countdown ueblich; nach Ablauf bleibt die Anzeige bei "0 Min." stehen.
@available(iOSApplicationExtension 18.0, *)
private func remainingTimeText(
  until end: Date,
  style: Date.ComponentsFormatStyle.Style = .abbreviated
) -> Text {
  Text(
    .dateRange(endingAt: end.addingTimeInterval(59)),
    format: Date.ComponentsFormatStyle(
      style: style,
      locale: Locale(identifier: "de_DE"),
      fields: [.hour, .minute]
    )
  )
}

// MARK: - Stundenplan-Ansichten

@available(iOSApplicationExtension 16.1, *)
private struct LessonProgressView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(spacing: 5) {
      if data.hasSegment {
        ProgressView(timerInterval: data.segmentStart...data.segmentEnd, countsDown: false) {
          EmptyView()
        } currentValueLabel: {
          EmptyView()
        }
        .labelsHidden()
        .tint(data.accentColor)
        .accessibilityLabel(
          data.isPreStart ? "Zeit bis Unterrichtsbeginn" : "Fortschritt der Unterrichtsstunde")
      }
      HStack {
        Text(data.isBreak ? "Pause" : formatTime(data.segmentStart))
        Spacer()
        Text(formatTime(data.segmentEnd))
      }
      .font(.caption2.monospacedDigit())
      .foregroundStyle(.secondary)
    }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableLockScreenView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: data.isPreStart ? "clock" : "book.closed.fill")
          .font(.title3)
          .foregroundStyle(data.accentColor)
          .frame(width: 36, height: 36)
          .background(data.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 3) {
          Text(data.isPreStart ? "UNTERRICHT BEGINNT BALD" : "JETZT IM UNTERRICHT")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
          Text(data.currentTitle)
            .font(.headline)
            .lineLimit(1)
          if !data.currentSubtitle.isEmpty {
            Text(data.currentSubtitle)
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
        }
        Spacer(minLength: 0)
        TimetableRemainingView(data: data, width: 60, showsUnits: true)
      }
      LessonProgressView(data: data)
      HStack(spacing: 6) {
        Image(systemName: data.hasNext ? "arrow.turn.down.right" : "checkmark.circle")
        Text(data.hasNext ? "Danach" : "Danach Unterrichtsende")
        if data.hasNext {
          Text(data.nextTitle).fontWeight(.medium).foregroundStyle(.primary)
          Spacer(minLength: 0)
          if !data.nextSubtitle.isEmpty { Text(data.nextSubtitle) }
        }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      .lineLimit(1)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 14)
  }
}

/// "Noch" bzw. "Beginnt in" mit Countdown, rechts ausgerichtet. Mit
/// [showsUnits] erscheint ab iOS 18 die Restzeit in Stunden und Minuten.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableRemainingView: View {
  let data: TimetableLiveData
  let width: CGFloat
  var showsUnits = false

  var body: some View {
    VStack(alignment: .trailing, spacing: 3) {
      Text(data.isPreStart ? "Beginnt in" : "Noch")
        .font(.caption2)
        .foregroundStyle(.secondary)
      if showsUnits {
        if #available(iOSApplicationExtension 18.0, *) {
          unitsText
        } else {
          countdown
        }
      } else {
        countdown
      }
    }
    .accessibilityElement(children: .combine)
  }

  private var countdown: some View {
    CountdownText(start: data.segmentStart, end: data.segmentEnd)
      .font(.subheadline.weight(.semibold))
      .multilineTextAlignment(.trailing)
      .frame(width: width, alignment: .trailing)
  }

  @available(iOSApplicationExtension 18.0, *)
  @ViewBuilder
  private var unitsText: some View {
    if data.hasSegment {
      remainingTimeText(until: data.segmentEnd)
        .font(.subheadline.weight(.semibold))
        .multilineTextAlignment(.trailing)
        .lineLimit(2)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: 104, alignment: .trailing)
        .accessibilityLabel(remainingTimeText(until: data.segmentEnd, style: .wide))
    }
  }
}

/// Farbiges Kuerzel-Badge fuer die linke Dynamic-Island-Region.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableIslandBadge: View {
  let data: TimetableLiveData

  var body: some View {
    Text(data.shortTitle)
      .font(.system(size: 15, weight: .bold))
      .foregroundColor(.white)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .padding(.horizontal, 4)
      .frame(width: 40, height: 40)
      .background(
        data.accentColor.opacity(0.92),
        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
  }
}

/// Aktuelles Fach und Raum, mittig neben der Sensor-Aussparung.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableIslandCenterView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(spacing: 3) {
      Text(data.isPreStart ? "Bald: \(data.currentTitle)" : data.currentTitle)
        .font(.system(size: 16, weight: .bold))
        .foregroundColor(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      if !data.currentSubtitle.isEmpty {
        Text(data.currentSubtitle)
          .font(.system(size: 12))
          .foregroundColor(secondaryGray)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .frame(maxWidth: .infinity)
    .multilineTextAlignment(.center)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableIslandBottomView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      LessonProgressView(data: data)
      Text(data.followingLine)
      .font(.caption)
      .foregroundStyle(.secondary)
      .lineLimit(1)
    }
    .padding(.bottom, 8)
  }
}

// MARK: - Ablaufplan-Ansichten

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleColumn: View {
  let title: String
  let subtitle: String
  let alignment: HorizontalAlignment
  let titleSize: CGFloat
  let subtitleSize: CGFloat

  private var textAlignment: TextAlignment { alignment == .leading ? .leading : .trailing }
  private var frameAlignment: Alignment { alignment == .leading ? .leading : .trailing }

  var body: some View {
    VStack(alignment: alignment, spacing: 5) {
      Text(title)
        .font(.system(size: titleSize, weight: .bold))
        .foregroundColor(.white)
        .lineLimit(2)
        .minimumScaleFactor(0.85)
      if !subtitle.isEmpty {
        Text(subtitle)
          .font(.system(size: subtitleSize))
          .foregroundColor(secondaryGray)
          .lineLimit(2)
          .minimumScaleFactor(0.85)
      }
    }
    .multilineTextAlignment(textAlignment)
    .frame(maxWidth: .infinity, alignment: frameAlignment)
  }
}

/// Pillenfoermiger Fortschrittsbalken (wie CalendarDayMarkerPill). Bleibt beim
/// Standard-Stil von `ProgressView(timerInterval:)`, weil ein eigener
/// `ProgressViewStyle` den System-Timer einfrieren wuerde.
@available(iOSApplicationExtension 16.1, *)
private struct PillTimerProgressBar: View {
  let start: Date
  let end: Date
  let fillColor: Color
  let outerHeight: CGFloat

  /// Native Hoehe des linearen Balkens, der per `scaleEffect` vergroessert wird.
  private let baseBarHeight: CGFloat = 4

  var body: some View {
    let inset = outerHeight * (1.5 / 9.0)
    let innerHeight = outerHeight - inset * 2

    ZStack {
      Capsule()
        .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
      ProgressView(
        timerInterval: start...end,
        countsDown: false,
        label: { EmptyView() },
        currentValueLabel: { EmptyView() }
      )
      .labelsHidden()
      .tint(fillColor)
      .scaleEffect(x: 1, y: innerHeight / baseBarHeight, anchor: .center)
      .clipShape(Capsule())
      .padding(.horizontal, inset)
    }
    .frame(height: outerHeight)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLayout {
  let sectionSpacing: CGFloat
  let columnSpacing: CGFloat
  let titleSize: CGFloat
  let subtitleSize: CGFloat
  let timeFontSize: CGFloat
  let barOuterHeight: CGFloat
  let horizontalPadding: CGFloat
  let verticalPadding: CGFloat

  static let lockScreen = ScheduleLayout(
    sectionSpacing: 22,
    columnSpacing: 18,
    titleSize: 21,
    subtitleSize: 17,
    timeFontSize: 15,
    barOuterHeight: 18,
    horizontalPadding: 30,
    verticalPadding: 32
  )

  // Die Dynamic Island bringt eigene Insets und den dunklen Hintergrund mit.
  static let dynamicIsland = ScheduleLayout(
    sectionSpacing: 20,
    columnSpacing: 16,
    titleSize: 17,
    subtitleSize: 14,
    timeFontSize: 13,
    barOuterHeight: 12,
    horizontalPadding: 10,
    verticalPadding: 6
  )
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleContentView: View {
  let data: ScheduleLiveData
  let layout: ScheduleLayout

  private let fillColor = Color(red: 0.23, green: 0.30, blue: 0.42)

  var body: some View {
    VStack(alignment: .leading, spacing: layout.sectionSpacing) {
      HStack(alignment: .center, spacing: layout.columnSpacing) {
        ScheduleColumn(
          title: data.currentTitle,
          subtitle: data.currentSubtitle,
          alignment: .leading,
          titleSize: layout.titleSize,
          subtitleSize: layout.subtitleSize
        )
        if data.hasNext {
          Image(systemName: "arrow.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Color(red: 0.54, green: 0.54, blue: 0.54))
            .frame(width: 20)
          ScheduleColumn(
            title: data.nextTitle,
            subtitle: data.nextSubtitle,
            alignment: .trailing,
            titleSize: layout.titleSize,
            subtitleSize: layout.subtitleSize
          )
        }
      }
      if data.hasSegment {
        VStack(spacing: 10) {
          // Die Uhrzeiten behalten ihre natuerliche Breite, damit die Restzeit
          // in der Mitte auch als "2 Std., 8 Min." Platz hat.
          HStack(spacing: 8) {
            Text(formatTime(data.segmentStart))
              .fixedSize()
            remainingLabel
              .lineLimit(1)
              .minimumScaleFactor(0.7)
              .frame(maxWidth: .infinity, alignment: .center)
            Text(formatTime(data.segmentEnd))
              .fixedSize()
          }
          .font(.system(size: layout.timeFontSize).monospacedDigit())
          .foregroundColor(.white)
          PillTimerProgressBar(
            start: data.segmentStart,
            end: data.segmentEnd,
            fillColor: fillColor,
            outerHeight: layout.barOuterHeight
          )
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, layout.horizontalPadding)
    .padding(.vertical, layout.verticalPadding)
  }

  /// "Noch 2 Std., 8 Min." ab iOS 18, sonst "Noch 128:00".
  @ViewBuilder
  private var remainingLabel: some View {
    if #available(iOSApplicationExtension 18.0, *) {
      (Text("Noch ") + remainingTimeText(until: data.segmentEnd))
        .accessibilityLabel(
          Text("Noch ") + remainingTimeText(until: data.segmentEnd, style: .wide))
    } else {
      Text("Noch ") + Text(
        timerInterval: data.segmentStart...data.segmentEnd,
        countsDown: true,
        showsHours: false
      )
    }
  }
}

/// Schwarze Flaeche mit Liquid-Glass-Rand auf dem Sperrbildschirm.
@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLockScreenBackground: View {
  private let cornerRadius: CGFloat = 22

  var body: some View {
    if #available(iOSApplicationExtension 26.0, *) {
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .fill(Color.black)
        .padding(1.5)
        .background {
          RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.clear)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        }
    } else {
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .fill(Color.black)
        .overlay {
          RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        }
    }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLockScreenView: View {
  let data: ScheduleLiveData
  @Environment(\.showsWidgetContainerBackground) private var showsWidgetContainerBackground

  var body: some View {
    ScheduleContentView(data: data, layout: .lockScreen)
      .background {
        if showsWidgetContainerBackground {
          ScheduleLockScreenBackground()
            .ignoresSafeArea()
        }
      }
  }
}

// MARK: - Widget

@available(iOSApplicationExtension 16.1, *)
struct ChronoScheduleLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
      if LiveActivityFields(context: context).kind == "timetable" {
        let data = TimetableLiveData(context: context)
        TimetableLockScreenView(data: data)
          .widgetURL(deepLink(host: "timetable", name: "date", value: data.dayDate))
          .activityBackgroundTint(nil)
          .activitySystemActionForegroundColor(.primary)
      } else {
        let data = ScheduleLiveData(context: context)
        ScheduleLockScreenView(data: data)
          .widgetURL(deepLink(host: "schedule", name: "eventId", value: data.eventId))
          .activityBackgroundTint(.black)
          .activitySystemActionForegroundColor(.white)
      }
    } dynamicIsland: { context in
      if LiveActivityFields(context: context).kind == "timetable" {
        return Self.timetableIsland(TimetableLiveData(context: context))
      }
      return Self.scheduleIsland(ScheduleLiveData(context: context))
    }
  }

  private static func timetableIsland(_ data: TimetableLiveData) -> DynamicIsland {
    DynamicIsland {
      DynamicIslandExpandedRegion(.leading) {
        TimetableIslandBadge(data: data)
      }
      DynamicIslandExpandedRegion(.center) {
        TimetableIslandCenterView(data: data)
      }
      DynamicIslandExpandedRegion(.trailing) {
        TimetableRemainingView(data: data, width: 54)
      }
      DynamicIslandExpandedRegion(.bottom) {
        TimetableIslandBottomView(data: data)
      }
    } compactLeading: {
      // Vor Unterrichtsbeginn und in Pausen zeigt ein Pfeil, dass die Stunde
      // erst nach dem Countdown beginnt.
      HStack(spacing: 3) {
        if data.isPreStart {
          Image(systemName: "arrow.forward")
            .font(.caption.weight(.bold))
            .foregroundColor(.white.opacity(0.7))
        }
        Text(data.shortTitle)
          .font(.subheadline.weight(.semibold))
          .foregroundColor(.white)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
      .accessibilityLabel(data.isPreStart ? "Als Nächstes: \(data.currentTitle)" : data.currentTitle)
    } compactTrailing: {
      CountdownText(start: data.segmentStart, end: data.segmentEnd)
        .font(.subheadline.weight(.semibold))
        .foregroundColor(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .frame(width: 52, alignment: .trailing)
    } minimal: {
      Image(systemName: "book")
        .font(.body.weight(.semibold))
        .foregroundColor(.white)
    }
    .widgetURL(deepLink(host: "timetable", name: "date", value: data.dayDate))
  }

  private static func scheduleIsland(_ data: ScheduleLiveData) -> DynamicIsland {
    DynamicIsland {
      DynamicIslandExpandedRegion(.bottom) {
        ScheduleContentView(data: data, layout: .dynamicIsland)
      }
    } compactLeading: {
      Text(data.hasNext && data.hasSegment ? formatTime(data.segmentEnd) : compactTitle(data.currentTitle))
        .font(.footnote.monospacedDigit().weight(.semibold))
        .foregroundColor(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    } compactTrailing: {
      CountdownText(start: data.segmentStart, end: data.segmentEnd)
        .font(.footnote.weight(.semibold))
        .foregroundColor(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    } minimal: {
      Image(systemName: data.hasNext ? "calendar" : "flag.checkered")
        .font(.body.weight(.semibold))
        .foregroundColor(.white)
    }
    .widgetURL(deepLink(host: "schedule", name: "eventId", value: data.eventId))
  }
}
