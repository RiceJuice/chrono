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

struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
  public typealias LiveDeliveryData = ContentState

  /// Vollstaendiger Payload fuer Remote Push-to-Start/-Update (APNS `content-state`).
  /// Lokale Starts via Flutter schreiben weiterhin in UserDefaults; fehlende Felder
  /// werden dort als Fallback gelesen.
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
    /// Studienversion (R12): Versatz der Studienzeit in Millisekunden. Nur fuer
    /// angezeigte Uhrzeiten; Countdown und Fortschritt bleiben auf echter Zeit.
    var displayOffsetMs: Double?
  }

  var id = UUID()
}

let sharedDefault = UserDefaults(suiteName: "group.com.domspatzen.chronoapp")!

/// Liest Anzeigefelder primaer aus [ActivityViewContext.state] (Remote-Push),
/// mit UserDefaults als Fallback (lokaler App-Start via live_activities-Plugin).
private struct LiveActivityDataSource {
  let state: LiveActivitiesAppAttributes.ContentState
  let prefixedKey: (String) -> String

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    state = context.state
    prefixedKey = context.attributes.prefixedKey
  }

  func string(_ name: String, stateValue: String?) -> String {
    if let value = stateValue { return value }
    return sharedDefault.string(forKey: prefixedKey(name)) ?? ""
  }

  func double(_ name: String, stateValue: Double?) -> Double {
    if let value = stateValue { return value }
    return sharedDefault.double(forKey: prefixedKey(name))
  }

  func int(_ name: String, stateValue: Int?) -> Int {
    if let value = stateValue { return value }
    return Int(sharedDefault.integer(forKey: prefixedKey(name)))
  }

  func bool(_ name: String, stateValue: Bool?) -> Bool? {
    if let value = stateValue { return value }
    if sharedDefault.object(forKey: prefixedKey(name)) != nil {
      return sharedDefault.bool(forKey: prefixedKey(name))
    }
    return nil
  }
}

private struct ScheduleLiveData {
  let eventId: String
  let currentTitle: String
  let currentSubtitle: String
  let hasNext: Bool
  let nextTitle: String
  let nextSubtitle: String
  let segmentStart: Date
  let segmentEnd: Date
  let displayOffsetMs: Double

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let source = LiveActivityDataSource(context: context)
    displayOffsetMs = source.double(
      "displayOffsetMs", stateValue: source.state.displayOffsetMs)
    currentTitle = source.string("currentTitle", stateValue: source.state.currentTitle)
    currentSubtitle = source.string("currentSubtitle", stateValue: source.state.currentSubtitle)
    eventId = source.string("eventId", stateValue: source.state.eventId)
    nextTitle = source.string("nextTitle", stateValue: source.state.nextTitle)
    nextSubtitle = source.string("nextSubtitle", stateValue: source.state.nextSubtitle)
    if let resolvedHasNext = source.bool("hasNext", stateValue: source.state.hasNext) {
      hasNext = resolvedHasNext
    } else {
      hasNext = !nextTitle.isEmpty
    }
    let startMs = source.double("segmentStartMs", stateValue: source.state.segmentStartMs)
    let endMs = source.double("segmentEndMs", stateValue: source.state.segmentEndMs)
    segmentStart = Date(timeIntervalSince1970: startMs / 1000)
    segmentEnd = Date(timeIntervalSince1970: endMs / 1000)
  }
}

/// [offsetMs]: Versatz der Studienzeit (R12), sonst 0.
private func formatTime(_ date: Date, offsetMs: Double = 0) -> String {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "de_DE")
  formatter.dateFormat = "HH:mm"
  return formatter.string(from: date.addingTimeInterval(offsetMs / 1000))
}

private func compactTitle(_ title: String) -> String {
  let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
  guard trimmed.count > 10 else { return trimmed }
  return String(trimmed.prefix(9)) + "…"
}

private func scheduleDeepLink(for eventId: String) -> URL? {
  guard !eventId.isEmpty else { return nil }
  var components = URLComponents()
  components.scheme = "chronoapp"
  components.host = "schedule"
  components.queryItems = [URLQueryItem(name: "eventId", value: eventId)]
  return components.url
}

private func timetableDeepLink(for dayDate: String) -> URL? {
  guard !dayDate.isEmpty else { return nil }
  var components = URLComponents()
  components.scheme = "chronoapp"
  components.host = "timetable"
  components.queryItems = [URLQueryItem(name: "date", value: dayDate)]
  return components.url
}

private func readKind(context: ActivityViewContext<LiveActivitiesAppAttributes>) -> String {
  if let kind = context.state.kind, !kind.isEmpty {
    return kind
  }
  let key = context.attributes.prefixedKey("kind")
  return sharedDefault.string(forKey: key) ?? "schedule"
}

/// Ein Segment aus `segmentsJson` (Fallback-Quelle, siehe unten).
private struct TimetableSegmentData {
  let id: String
  let title: String
  let shortTitle: String
  let subtitle: String
  let startMs: Double
  let endMs: Double
  let accentColor: String
  let isMeal: Bool
  let imageUrl: String?
}

private func parseTimetableSegments(_ rawJson: String?) -> [TimetableSegmentData] {
  guard let rawJson = rawJson, !rawJson.isEmpty,
    let data = rawJson.data(using: .utf8),
    let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
  else { return [] }

  return array.compactMap { dict in
    guard let id = dict["id"] as? String,
      let title = dict["title"] as? String,
      let startMs = (dict["startMs"] as? NSNumber)?.doubleValue,
      let endMs = (dict["endMs"] as? NSNumber)?.doubleValue
    else { return nil }

    return TimetableSegmentData(
      id: id,
      title: title,
      shortTitle: dict["shortTitle"] as? String ?? title,
      subtitle: dict["subtitle"] as? String ?? "",
      startMs: startMs,
      endMs: endMs,
      accentColor: dict["accentColor"] as? String ?? "#124E30",
      isMeal: (dict["type"] as? String) == "meal",
      imageUrl: dict["imageUrl"] as? String
    )
  }
}

private struct ResolvedTimetableSegment {
  let index: Int
  let segmentStartMs: Double
  let segmentEndMs: Double
  let isPreStart: Bool
}

/// Ermittelt das aktuelle Segment rein aus den Rohdaten - identische Logik wie
/// serverseitig (timetable_snapshot.ts) und im Dart-Resolver. Dient als
/// Fallback, falls das per Push gesendete segmentStart/segmentEnd fehlt oder
/// ungueltig ist (z. B. 0/0 bei einem fehlgeschlagenen Server-Snapshot).
private func resolveTimetableSegment(
  segments: [TimetableSegmentData],
  activityStartMs: Double,
  nowMs: Double
) -> ResolvedTimetableSegment? {
  for (index, segment) in segments.enumerated() {
    if nowMs < segment.startMs {
      let gapStart = index > 0 ? segments[index - 1].endMs : activityStartMs
      return ResolvedTimetableSegment(
        index: index, segmentStartMs: gapStart, segmentEndMs: segment.startMs, isPreStart: true)
    }
    if nowMs < segment.endMs {
      return ResolvedTimetableSegment(
        index: index, segmentStartMs: segment.startMs, segmentEndMs: segment.endMs,
        isPreStart: false)
    }
  }
  return nil
}

/// Stundenplan: primär payload-gesteuert (wie Schedule); segmentsJson dient als
/// lokaler Fallback, wenn segmentStart/segmentEnd aus dem Push fehlen oder
/// ungueltig sind (verhindert eingefrorene "0:00"-Anzeige).
private struct TimetableLiveData {
  let dayDate: String
  let currentTitle: String
  let currentSubtitle: String
  let hasNext: Bool
  let nextTitle: String
  let nextSubtitle: String
  let segmentStart: Date
  let segmentEnd: Date
  let accentColor: Color
  let isMeal: Bool
  let imageUrl: String?
  let mealImagePath: String?
  let remainingLessons: Int
  let isPreStart: Bool
  let displayOffsetMs: Double

  init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
    let source = LiveActivityDataSource(context: context)
    dayDate = source.string("dayDate", stateValue: source.state.dayDate)
    displayOffsetMs = source.double(
      "displayOffsetMs", stateValue: source.state.displayOffsetMs)

    var resolvedCurrentTitle = source.string("currentTitle", stateValue: source.state.currentTitle)
    var resolvedCurrentSubtitle = source.string(
      "currentSubtitle", stateValue: source.state.currentSubtitle)
    var resolvedNextTitle = source.string("nextTitle", stateValue: source.state.nextTitle)
    var resolvedNextSubtitle = source.string("nextSubtitle", stateValue: source.state.nextSubtitle)
    var resolvedHasNext: Bool
    if let hasNextValue = source.bool("hasNext", stateValue: source.state.hasNext) {
      resolvedHasNext = hasNextValue
    } else {
      resolvedHasNext = !resolvedNextTitle.isEmpty
    }
    var resolvedAccentHex = source.string("accentColor", stateValue: source.state.accentColor)
    if resolvedAccentHex.isEmpty {
      resolvedAccentHex = "#124E30"
    }
    var resolvedIsMeal = source.bool("isMeal", stateValue: source.state.isMeal) ?? false
    var resolvedIsPreStart = source.bool("isPreStart", stateValue: source.state.isPreStart) ?? false
    var resolvedRemainingLessons = source.int(
      "remainingLessons", stateValue: source.state.remainingLessons)

    var startMs = source.double("segmentStartMs", stateValue: source.state.segmentStartMs)
    var endMs = source.double("segmentEndMs", stateValue: source.state.segmentEndMs)

    if endMs <= startMs {
      let segmentsJson = source.string("segmentsJson", stateValue: source.state.segmentsJson)
      let segments = parseTimetableSegments(segmentsJson.isEmpty ? nil : segmentsJson)
      let activityStartMs = source.double(
        "activityStartMs", stateValue: source.state.activityStartMs)
      let nowMs = Date().timeIntervalSince1970 * 1000
      if let resolved = resolveTimetableSegment(
        segments: segments, activityStartMs: activityStartMs, nowMs: nowMs)
      {
        resolvedIsPreStart = resolved.isPreStart
        startMs = resolved.segmentStartMs
        endMs = resolved.segmentEndMs
        let current = segments[resolved.index]
        let next = resolved.index + 1 < segments.count ? segments[resolved.index + 1] : nil
        resolvedCurrentTitle = current.title
        resolvedCurrentSubtitle = current.subtitle
        resolvedNextTitle = next?.title ?? ""
        resolvedNextSubtitle = next?.subtitle ?? ""
        resolvedHasNext = next != nil
        resolvedAccentHex = current.accentColor
        resolvedIsMeal = current.isMeal

        var remainingCount = 0
        for i in resolved.index..<segments.count {
          if segments[i].isMeal { continue }
          if i == resolved.index && !resolved.isPreStart { continue }
          remainingCount += 1
        }
        resolvedRemainingLessons = remainingCount
      }
    }

    currentTitle = resolvedCurrentTitle
    currentSubtitle = resolvedCurrentSubtitle
    nextTitle = resolvedNextTitle
    nextSubtitle = resolvedNextSubtitle
    hasNext = resolvedHasNext
    accentColor = parseHexColor(resolvedAccentHex)
    isMeal = resolvedIsMeal
    remainingLessons = resolvedRemainingLessons
    isPreStart = resolvedIsPreStart
    segmentStart = Date(timeIntervalSince1970: startMs / 1000)
    segmentEnd = Date(timeIntervalSince1970: endMs / 1000)
    imageUrl = source.string("imageUrl", stateValue: source.state.imageUrl)
    mealImagePath = sharedDefault.string(forKey: source.prefixedKey("mealImage"))
  }

  var compactLeadingLabel: String {
    let trimmed = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count > 3 else { return trimmed.isEmpty ? "—" : trimmed }
    return String(trimmed.prefix(3))
  }
}

private func parseHexColor(_ hex: String) -> Color {
  var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
  if cleaned.hasPrefix("#") {
    cleaned.removeFirst()
  }
  guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else {
    return Color(red: 0.07, green: 0.31, blue: 0.19)
  }
  let r = Double((value >> 16) & 0xFF) / 255.0
  let g = Double((value >> 8) & 0xFF) / 255.0
  let b = Double(value & 0xFF) / 255.0
  return Color(red: r, green: g, blue: b)
}

private func remainingLessonsLabel(_ count: Int) -> String {
  if count == 1 { return "Noch 1 Stunde" }
  return "Noch \(count) Stunden"
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleColumn: View {
  let title: String
  let subtitle: String
  let alignment: HorizontalAlignment
  var titleSize: CGFloat = 16
  var subtitleSize: CGFloat = 14

  var body: some View {
    VStack(alignment: alignment, spacing: 5) {
      Text(title)
        .font(.system(size: titleSize, weight: .bold))
        .foregroundColor(.white)
        .lineLimit(2)
        .minimumScaleFactor(0.85)
        .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
      if !subtitle.isEmpty {
        Text(subtitle)
          .font(.system(size: subtitleSize, weight: .regular))
          .foregroundColor(Color(red: 0.67, green: 0.67, blue: 0.67))
          .lineLimit(2)
          .minimumScaleFactor(0.85)
          .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
      }
    }
    .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleNextColumn: View {
  let data: ScheduleLiveData
  let alignment: HorizontalAlignment
  var titleSize: CGFloat = 16
  var subtitleSize: CGFloat = 14

  var body: some View {
    Group {
      if data.hasNext {
        ScheduleColumn(
          title: data.nextTitle,
          subtitle: data.nextSubtitle,
          alignment: alignment,
          titleSize: titleSize,
          subtitleSize: subtitleSize
        )
      }
    }
  }
}

/// Proportionen wie [CalendarDayMarkerPill]: Außenhöhe mit Inset, Innenhöhe für
/// den schlanken Fortschrittsbalken darin.
@available(iOSApplicationExtension 16.1, *)
private struct PillProgressMetrics {
  let outerHeight: CGFloat

  var contentInset: CGFloat { outerHeight * (1.5 / 9.0) }
  var innerHeight: CGFloat { outerHeight - contentInset * 2 }
}

/// Systemanimierter Fortschrittsbalken, direkt an den nativen Zeit-Timer
/// von `ProgressView(timerInterval:)` gekoppelt.
///
/// Visuell wie [CalendarDayMarkerPill] / früheres `PillTimerProgressStyle`:
/// größere transparente Außen-Pille, darin ein schmalerer Innen-Balken mit
/// Inset. Der Standard-`ProgressView`-Stil bleibt erhalten (eigener
/// `ProgressViewStyle` würde den Timer einfrieren).
@available(iOSApplicationExtension 16.1, *)
private struct SegmentTimerProgressBar: View {
  let segmentStart: Date
  let segmentEnd: Date
  var fillColor: Color
  var outerHeight: CGFloat = 18

  /// Native Balkendicke der Standard-`ProgressView` (linear), auf die wir
  /// per `scaleEffect` auf [PillProgressMetrics.innerHeight] hochskalieren.
  private var baseBarHeight: CGFloat { 4 }

  var body: some View {
    let metrics = PillProgressMetrics(outerHeight: outerHeight)
    let inset = metrics.contentInset
    let verticalScale = metrics.innerHeight / baseBarHeight

    ZStack {
      Capsule()
        .stroke(Color.white.opacity(0.14), lineWidth: 0.5)

      progressView
        .tint(fillColor)
        .scaleEffect(x: 1, y: verticalScale, anchor: .center)
        .clipShape(Capsule())
        .padding(.horizontal, inset)
    }
    .frame(height: outerHeight)
  }

  @ViewBuilder
  private var progressView: some View {
    if segmentEnd > segmentStart {
      ProgressView(
        timerInterval: segmentStart...segmentEnd,
        countsDown: false,
        label: { EmptyView() },
        currentValueLabel: { EmptyView() }
      )
      .labelsHidden()
    } else {
      ProgressView(value: 1)
        .labelsHidden()
    }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableMealImageView: View {
  let appGroupPath: String?
  let remoteUrl: String?
  var width: CGFloat = 34
  var height: CGFloat = 34
  var cornerRadius: CGFloat? = nil
  var fillsAvailableWidth: Bool = false

  private var resolvedCornerRadius: CGFloat {
    cornerRadius ?? height * 0.18
  }

  var body: some View {
    Group {
      if let appGroupPath,
         !appGroupPath.isEmpty,
         let uiImage = UIImage(contentsOfFile: appGroupPath) {
        Image(uiImage: uiImage)
          .resizable()
          .scaledToFill()
      } else if let remoteUrl,
                let url = URL(string: remoteUrl),
                !remoteUrl.isEmpty {
        AsyncImage(url: url) { phase in
          switch phase {
          case .success(let image):
            image
              .resizable()
              .scaledToFill()
          default:
            mealPlaceholder
          }
        }
      } else {
        mealPlaceholder
      }
    }
    .frame(
      minWidth: fillsAvailableWidth ? 0 : width,
      maxWidth: fillsAvailableWidth ? .infinity : width,
      minHeight: height,
      maxHeight: height
    )
    .clipShape(RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous))
  }

  private var mealPlaceholder: some View {
    Rectangle()
      .fill(Color(red: 0.20, green: 0.20, blue: 0.20))
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct SegmentTimeCountdownRow: View {
  let segmentStart: Date
  let segmentEnd: Date
  var timeFontSize: CGFloat = 13
  var displayOffsetMs: Double = 0

  var body: some View {
    HStack(spacing: 4) {
      Text(formatTime(segmentStart, offsetMs: displayOffsetMs))
        .font(.system(size: timeFontSize, weight: .regular))
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
      TimetableCountdownText(
        segmentStart: segmentStart,
        segmentEnd: segmentEnd,
        fontSize: timeFontSize
      )
      .frame(maxWidth: .infinity, alignment: .center)
      Text(formatTime(segmentEnd, offsetMs: displayOffsetMs))
        .font(.system(size: timeFontSize, weight: .regular))
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableCountdownText: View {
  let segmentStart: Date
  let segmentEnd: Date
  var fontSize: CGFloat = 13
  var fontWeight: Font.Weight = .regular

  var body: some View {
    Group {
      if segmentEnd > segmentStart {
        (Text("Noch ")
          + Text(
            timerInterval: segmentStart...segmentEnd,
            countsDown: true,
            showsHours: false
          ))
      } else {
        Text("Noch 0:00")
      }
    }
    .font(.system(size: fontSize, weight: fontWeight).monospacedDigit())
    .foregroundColor(.white)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct LiveActivityProgressSection: View {
  let segmentStart: Date
  let segmentEnd: Date
  let fillColor: Color
  var timeFontSize: CGFloat = 13
  var barOuterHeight: CGFloat = 15
  var horizontalPadding: CGFloat = 0
  var rowSpacing: CGFloat = 10
  var displayOffsetMs: Double = 0

  var body: some View {
    VStack(spacing: rowSpacing) {
      SegmentTimeCountdownRow(
        segmentStart: segmentStart,
        segmentEnd: segmentEnd,
        timeFontSize: timeFontSize,
        displayOffsetMs: displayOffsetMs
      )
      SegmentTimerProgressBar(
        segmentStart: segmentStart,
        segmentEnd: segmentEnd,
        fillColor: fillColor,
        outerHeight: barOuterHeight
      )
    }
    .padding(.horizontal, horizontalPadding)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableLiveActivityView: View {
  let data: TimetableLiveData
  let layout: ScheduleLiveActivityLayout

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
        VStack(alignment: .trailing, spacing: 3) {
          Text(data.isPreStart ? "Beginnt in" : "Noch")
            .font(.caption2)
            .foregroundStyle(.secondary)
          if data.segmentEnd > data.segmentStart {
            Text(timerInterval: data.segmentStart...data.segmentEnd, countsDown: true, showsHours: false)
              .font(.subheadline.weight(.semibold).monospacedDigit())
              .multilineTextAlignment(.trailing)
              .frame(width: 60)
          }
        }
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

@available(iOSApplicationExtension 16.1, *)
private struct LessonProgressView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(spacing: 5) {
      if data.segmentEnd > data.segmentStart {
        ProgressView(timerInterval: data.segmentStart...data.segmentEnd, countsDown: false) {
          EmptyView()
        } currentValueLabel: {
          EmptyView()
        }
        .labelsHidden()
        .tint(data.accentColor)
        .accessibilityLabel(data.isPreStart ? "Zeit bis Unterrichtsbeginn" : "Fortschritt der Unterrichtsstunde")
      }
      HStack {
        Text(
          data.isPreStart
            ? "Pause" : formatTime(data.segmentStart, offsetMs: data.displayOffsetMs))
        Spacer()
        Text(formatTime(data.segmentEnd, offsetMs: data.displayOffsetMs))
      }
      .font(.caption2.monospacedDigit())
      .foregroundStyle(.secondary)
    }
  }
}

/// Farbig hinterlegtes Kürzel-Badge für die linke Dynamic-Island-Region.
/// Bleibt fernab der Sensor-Aussparung und ersetzt lange Fachnamen dort,
/// wo ohnehin nur wenig Platz ist.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableDynamicIslandLeadingBadge: View {
  let data: TimetableLiveData

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .fill(data.accentColor.opacity(0.92))
      if data.isMeal {
        TimetableMealImageView(
          appGroupPath: data.mealImagePath,
          remoteUrl: data.imageUrl,
          width: 40,
          height: 40,
          cornerRadius: 12
        )
      } else {
        Text(data.compactLeadingLabel)
          .font(.system(size: 15, weight: .bold))
          .foregroundColor(.white)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          .padding(.horizontal, 4)
      }
    }
    .frame(width: 40, height: 40)
  }
}

/// Aktuelles Fach + Raum, mittig zwischen der Sensor-Aussparung.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableDynamicIslandCenterView: View {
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
          .font(.system(size: 12, weight: .regular))
          .foregroundColor(Color(red: 0.67, green: 0.67, blue: 0.67))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .frame(maxWidth: .infinity)
    .multilineTextAlignment(.center)
  }
}

/// Restzeit bleibt rechts; der nächste Unterricht steht unter dem Fortschritt.
@available(iOSApplicationExtension 16.1, *)
private struct TimetableDynamicIslandTrailingView: View {
  let data: TimetableLiveData

  var body: some View {
    VStack(alignment: .trailing, spacing: 3) {
      Text(data.isPreStart ? "Beginnt in" : "Noch")
        .font(.caption2)
        .foregroundStyle(.secondary)
      if data.segmentEnd > data.segmentStart {
        Text(timerInterval: data.segmentStart...data.segmentEnd, countsDown: true, showsHours: false)
          .font(.subheadline.weight(.semibold).monospacedDigit())
          .multilineTextAlignment(.trailing)
          .frame(width: 54)
      }
    }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableDynamicIslandBottomView: View {
  let data: TimetableLiveData
  let layout: ScheduleLiveActivityLayout

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      LessonProgressView(data: data)
      if data.hasNext {
        Text("Danach: \(data.nextTitle)" + (data.nextSubtitle.isEmpty ? "" : " · \(data.nextSubtitle)"))
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      } else {
        Text("Danach Unterrichtsende").font(.caption).foregroundStyle(.secondary)
      }
    }
    .padding(.bottom, 8)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct TimetableLiveActivityLockScreenView: View {
  let data: TimetableLiveData
  var body: some View {
    TimetableLiveActivityView(data: data, layout: .timetableLockScreen)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleProgressSection: View {
  let data: ScheduleLiveData
  var timeFontSize: CGFloat = 13
  var barOuterHeight: CGFloat = 15
  var horizontalPadding: CGFloat = 0

  private var scheduleFillColor: Color {
    Color(red: 0.23, green: 0.30, blue: 0.42)
  }

  var body: some View {
    LiveActivityProgressSection(
      segmentStart: data.segmentStart,
      segmentEnd: data.segmentEnd,
      fillColor: scheduleFillColor,
      timeFontSize: timeFontSize,
      barOuterHeight: barOuterHeight,
      horizontalPadding: horizontalPadding,
      displayOffsetMs: data.displayOffsetMs
    )
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLiveActivityLayout {
  let sectionSpacing: CGFloat
  let columnSpacing: CGFloat
  let titleSize: CGFloat
  let subtitleSize: CGFloat
  let timeFontSize: CGFloat
  let barOuterHeight: CGFloat
  let horizontalPadding: CGFloat
  let verticalPadding: CGFloat
  let topPadding: CGFloat
  let bottomPadding: CGFloat
  let showsBackground: Bool

  static let lockScreen = ScheduleLiveActivityLayout(
    sectionSpacing: 22,
    columnSpacing: 18,
    titleSize: 21,
    subtitleSize: 17,
    timeFontSize: 15,
    barOuterHeight: 18,
    horizontalPadding: 30,
    verticalPadding: 32,
    topPadding: 32,
    bottomPadding: 32,
    showsBackground: false
  )

  static let timetableLockScreen = ScheduleLiveActivityLayout(
    sectionSpacing: 16,
    columnSpacing: 14,
    titleSize: 21,
    subtitleSize: 16,
    timeFontSize: 15,
    barOuterHeight: 18,
    horizontalPadding: 28,
    verticalPadding: 24,
    topPadding: 28,
    bottomPadding: 22,
    showsBackground: false
  )

  // Die DynamicIslandExpandedRegion bringt bereits eigene System-Insets und
  // den dunklen Island-Hintergrund mit. Deshalb hier kein eigener Background
  // und nur minimales vertikales Padding, um doppelte Ränder zu vermeiden.
  static let dynamicIsland = ScheduleLiveActivityLayout(
    sectionSpacing: 20,
    columnSpacing: 16,
    titleSize: 17,
    subtitleSize: 14,
    timeFontSize: 13,
    barOuterHeight: 12,
    horizontalPadding: 10,
    verticalPadding: 6,
    topPadding: 6,
    bottomPadding: 6,
    showsBackground: false
  )

  static let timetableDynamicIsland = ScheduleLiveActivityLayout(
    sectionSpacing: 8,
    columnSpacing: 10,
    titleSize: 16,
    subtitleSize: 12,
    timeFontSize: 12,
    barOuterHeight: 12,
    horizontalPadding: 16,
    verticalPadding: 2,
    topPadding: 8,
    bottomPadding: 12,
    showsBackground: false
  )
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLiveActivityView: View {
  let data: ScheduleLiveData
  let layout: ScheduleLiveActivityLayout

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
        }
        if data.hasNext {
          ScheduleNextColumn(
            data: data,
            alignment: .trailing,
            titleSize: layout.titleSize,
            subtitleSize: layout.subtitleSize
          )
        }
      }
      ScheduleProgressSection(
        data: data,
        timeFontSize: layout.timeFontSize,
        barOuterHeight: layout.barOuterHeight
      )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, layout.horizontalPadding)
    .padding(.vertical, layout.verticalPadding)
    .background(layout.showsBackground ? Color.black : Color.clear)
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLiveActivityLockScreenGlassBackground: View {
  var body: some View {
    if #available(iOSApplicationExtension 26.0, *) {
      Rectangle()
        .fill(.clear)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    } else {
      Rectangle()
        .fill(.ultraThinMaterial)
    }
  }
}

/// Event-Ablaufplan: schwarze Fläche mit Liquid-Glass-Rand (Lockscreen).
@available(iOSApplicationExtension 16.1, *)
private struct ScheduleEventLiveActivityLockScreenBackground: View {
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
private struct ScheduleLiveActivityLockScreenView: View {
  let data: ScheduleLiveData
  @Environment(\.showsWidgetContainerBackground) private var showsWidgetContainerBackground

  var body: some View {
    ScheduleLiveActivityView(data: data, layout: .lockScreen)
      .background {
        if showsWidgetContainerBackground {
          ScheduleEventLiveActivityLockScreenBackground()
            .ignoresSafeArea()
        }
      }
  }
}

@available(iOSApplicationExtension 16.1, *)
private struct ScheduleLiveActivityDynamicIslandView: View {
  let data: ScheduleLiveData

  var body: some View {
    ScheduleLiveActivityView(data: data, layout: .dynamicIsland)
  }
}

@available(iOSApplicationExtension 16.1, *)
struct ChronoScheduleLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
      let kind = readKind(context: context)
      if kind == "timetable" {
        let data = TimetableLiveData(context: context)
        TimetableLiveActivityLockScreenView(data: data)
          .widgetURL(timetableDeepLink(for: data.dayDate))
          .activityBackgroundTint(nil)
          .activitySystemActionForegroundColor(.primary)
      } else {
        let data = ScheduleLiveData(context: context)
        ScheduleLiveActivityLockScreenView(data: data)
          .widgetURL(scheduleDeepLink(for: data.eventId))
          .activityBackgroundTint(.black)
          .activitySystemActionForegroundColor(.white)
      }
    } dynamicIsland: { context in
      let kind = readKind(context: context)
      if kind == "timetable" {
        let data = TimetableLiveData(context: context)
        return DynamicIsland {
          DynamicIslandExpandedRegion(.leading) {
            TimetableDynamicIslandLeadingBadge(data: data)
          }
          DynamicIslandExpandedRegion(.center) {
            TimetableDynamicIslandCenterView(data: data)
          }
          DynamicIslandExpandedRegion(.trailing) {
            TimetableDynamicIslandTrailingView(data: data)
          }
          DynamicIslandExpandedRegion(.bottom) {
            TimetableDynamicIslandBottomView(data: data, layout: .timetableDynamicIsland)
          }
        } compactLeading: {
          Text(data.compactLeadingLabel)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } compactTrailing: {
          if data.segmentEnd > data.segmentStart {
            Text(
              timerInterval: data.segmentStart...data.segmentEnd,
              countsDown: true,
              showsHours: false
            )
              .font(.subheadline.monospacedDigit().weight(.semibold))
              .foregroundColor(.white)
              .lineLimit(1)
              .minimumScaleFactor(0.85)
              .frame(width: 52, alignment: .trailing)
          }
        } minimal: {
          Image(systemName: "book")
            .font(.body.weight(.semibold))
            .foregroundColor(.white)
        }
        .widgetURL(timetableDeepLink(for: data.dayDate))
      }

      let data = ScheduleLiveData(context: context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.bottom) {
          ScheduleLiveActivityDynamicIslandView(data: data)
        }
      } compactLeading: {
        if data.hasNext {
          Text(formatTime(data.segmentEnd, offsetMs: data.displayOffsetMs))
            .font(.footnote.monospacedDigit().weight(.semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        } else {
          Text(compactTitle(data.currentTitle))
            .font(.footnote.weight(.semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
      } compactTrailing: {
        if data.segmentEnd > data.segmentStart {
          Text(
            timerInterval: data.segmentStart...data.segmentEnd,
            countsDown: true,
            showsHours: false
          )
            .font(.footnote.monospacedDigit().weight(.semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
      } minimal: {
        Image(systemName: data.hasNext ? "calendar" : "flag.checkered")
          .font(.body.weight(.semibold))
          .foregroundColor(.white)
      }
      .widgetURL(scheduleDeepLink(for: data.eventId))
    }
  }
}

extension LiveActivitiesAppAttributes {
  func prefixedKey(_ key: String) -> String {
    return "\(id)_\(key)"
  }
}
