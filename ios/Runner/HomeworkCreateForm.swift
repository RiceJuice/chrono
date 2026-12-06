import SwiftUI

#if os(iOS)
import Flutter
import UIKit
typealias HomeworkCreateWindow = UIWindow
#elseif os(macOS)
import FlutterMacOS
import AppKit
typealias HomeworkCreateWindow = NSWindow
#endif

@available(iOS 15.0, macOS 11.0, *)
final class HomeworkCreateChannel {
  private let channel: FlutterMethodChannel
  private let window: () -> HomeworkCreateWindow?
  private var form: HomeworkCreateModel?

  init(messenger: FlutterBinaryMessenger, window: @escaping () -> HomeworkCreateWindow?) {
    self.channel = FlutterMethodChannel(name: "chrono/homework_create", binaryMessenger: messenger)
    self.window = window
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let options = call.arguments as? [String: Any] else {
      result(FlutterMethodNotImplemented)
      return
    }
    switch call.method {
    case "update":
      form?.update(options)
      result(nil)
    case "present":
      guard form == nil, let window = window() else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      let form = HomeworkCreateModel(options: options, channel: channel)
      self.form = form
      present(form, in: window) { [weak self] in
        self?.form = nil
        result(nil)
      } unavailable: { [weak self] in
        self?.form = nil
        result(FlutterError(code: "unavailable", message: nil, details: nil))
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func present(
    _ form: HomeworkCreateModel,
    in window: HomeworkCreateWindow,
    completed: @escaping () -> Void,
    unavailable: () -> Void
  ) {
    let content = HomeworkCreateForm(model: form)
      .environment(\.locale, Locale(identifier: "de_DE"))
    #if os(iOS)
    guard var presenter = window.rootViewController else {
      unavailable()
      return
    }
    while let presented = presenter.presentedViewController {
      presenter = presented
    }
    guard presenter.viewIfLoaded?.window != nil, !presenter.isBeingDismissed else {
      unavailable()
      return
    }
    let sheet = UIHostingController(rootView: content)
    if let tint = form.tintARGB {
      sheet.view.tintColor = UIColor(chronoARGB: tint)
    }
    if let isDark = form.isDark {
      sheet.overrideUserInterfaceStyle = isDark ? .dark : .light
    }
    sheet.modalPresentationStyle = .formSheet
    sheet.preferredContentSize = CGSize(width: 540, height: 610)
    // The explicit cancel action protects the draft and keeps saves atomic.
    sheet.isModalInPresentation = true
    form.close = { [weak sheet] in
      sheet?.dismiss(animated: true, completion: completed)
    }
    presenter.present(sheet, animated: true)
    #elseif os(macOS)
    guard window.attachedSheet == nil else {
      unavailable()
      return
    }
    let sheet = NSWindow(contentViewController: NSHostingController(rootView: content))
    sheet.styleMask = [.titled]
    sheet.title = form.isEditing ? "Aufgabe bearbeiten" : "Neue Aufgabe"
    sheet.setContentSize(NSSize(width: 520, height: 480))
    form.close = { [weak window, weak sheet] in
      if let sheet { window?.endSheet(sheet) }
    }
    window.beginSheet(sheet) { _ in completed() }
    #endif
  }
}

@available(iOS 15.0, macOS 11.0, *)
private final class HomeworkCreateModel: ObservableObject {
  struct Subject: Identifiable {
    let id: String
    let name: String
    let nextLesson: String?
    /// Fachfarbe als ARGB, inklusive individueller Anpassung.
    let colorARGB: Int?
    /// Tage mit Unterricht in diesem Fach als yyyymmdd.
    let lessonDays: Set<Int>
  }

  enum Due: Hashable {
    case unset
    case nextLesson
    case customDate
  }

  @Published var title = ""
  @Published var notes = ""
  @Published private(set) var subjectId = ""
  @Published var due = Due.unset
  @Published var day: Date
  @Published private(set) var subjects: [Subject] = []
  @Published private(set) var subjectsLoading = false
  @Published private(set) var subjectsFailed = false
  @Published private(set) var lessonsLoading = false
  @Published private(set) var lessonsFailed = false
  @Published private(set) var saving = false
  @Published var error: String?
  var close: () -> Void = {}
  let allowedDays: ClosedRange<Date>
  /// Chrono-Akzentfarbe als ARGB fuer Schrift und Symbole.
  let tintARGB: Int?
  let isDark: Bool?
  /// Bearbeitet eine vorhandene Aufgabe statt eine neue anzulegen.
  let isEditing: Bool

  private let channel: FlutterMethodChannel
  private var choseSubjectOrDate = false
  /// Gespeicherte Stunde der bearbeiteten Aufgabe; sie gilt, solange das
  /// urspruengliche Fach gewaehlt bleibt.
  private var keptSubjectId: String?
  private var keptNextLesson: String?

  init(options: [String: Any], channel: FlutterMethodChannel) {
    self.channel = channel
    let calendar = Calendar(identifier: .gregorian)
    let today = calendar.startOfDay(for: Date())
    let year = calendar.component(.year, from: today)
    let lastDay = calendar.date(from: DateComponents(year: year + 5, month: 12, day: 31)) ?? today
    tintARGB = (options["tint"] as? NSNumber)?.intValue
    isDark = options["isDark"] as? Bool

    let edit = options["editTask"] as? [String: Any]
    isEditing = edit != nil
    var initialDay = today
    if let value = edit?["day"] as? String {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.calendar = calendar
      formatter.dateFormat = "yyyy-MM-dd"
      if let parsed = formatter.date(from: value) {
        initialDay = calendar.startOfDay(for: parsed)
      }
    }
    day = initialDay
    // Ein bereits vergangener Abgabetag bleibt beim Bearbeiten waehlbar.
    allowedDays = min(today, initialDay)...max(lastDay, initialDay)

    if let edit {
      title = edit["title"] as? String ?? ""
      notes = edit["notes"] as? String ?? ""
      subjectId = edit["subjectId"] as? String ?? ""
      switch edit["due"] as? String {
      case "nextLesson" where !subjectId.isEmpty:
        due = .nextLesson
        keptSubjectId = subjectId
        keptNextLesson = edit["nextLesson"] as? String
      case "nextLesson", "customDate":
        due = .customDate
      default:
        due = .unset
      }
      choseSubjectOrDate = true
    }
    update(options)
  }

  var selectedSubject: Subject? {
    subjects.first(where: { $0.id == subjectId })
  }

  var nextLesson: String? {
    if let keptNextLesson, subjectId == keptSubjectId { return keptNextLesson }
    return selectedSubject?.nextLesson
  }

  var tint: Color? {
    tintARGB.map(chronoColor(argb:))
  }

  var canSave: Bool {
    !saving && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
      (due == .customDate || (due == .nextLesson && nextLesson != nil))
  }

  func update(_ options: [String: Any]) {
    subjectsLoading = options["subjectsLoading"] as? Bool ?? false
    subjectsFailed = options["subjectsFailed"] as? Bool ?? false
    lessonsLoading = options["lessonsLoading"] as? Bool ?? false
    lessonsFailed = options["lessonsFailed"] as? Bool ?? false
    subjects = (options["subjects"] as? [[String: Any]] ?? []).compactMap { value in
      guard let id = value["id"] as? String, let name = value["name"] as? String else {
        return nil
      }
      return Subject(
        id: id,
        name: name,
        nextLesson: value["nextLesson"] as? String,
        colorARGB: (value["color"] as? NSNumber)?.intValue,
        lessonDays: homeworkDayKeys(value["lessonDays"] as? [String] ?? [])
      )
    }

    if !choseSubjectOrDate, subjectId.isEmpty,
       let current = options["currentSubjectId"] as? String,
       subjects.contains(where: { $0.id == current }) {
      subjectId = current
      due = .nextLesson
    } else if !subjectId.isEmpty, !subjectsLoading, !subjectsFailed,
              !subjects.contains(where: { $0.id == subjectId }) {
      selectSubject("")
    }
  }

  func selectSubject(_ id: String) {
    choseSubjectOrDate = true
    subjectId = id
    if id.isEmpty, due == .nextLesson {
      due = .unset
    } else if !id.isEmpty, due == .unset {
      due = .nextLesson
    }
  }

  func selectDue(_ value: Due) {
    choseSubjectOrDate = true
    due = value
  }

  func save() {
    guard canSave else { return }
    saving = true
    var draft: [String: Any] = ["title": title, "notes": notes, "nextLesson": due == .nextLesson]
    if !subjectId.isEmpty { draft["subjectId"] = subjectId }
    if due == .customDate {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.dateFormat = "yyyy-MM-dd"
      draft["day"] = formatter.string(from: day)
    }
    channel.invokeMethod("save", arguments: draft) { [weak self] response in
      guard let self else { return }
      if response == nil {
        self.close()
      } else {
        self.saving = false
        self.error = response as? String ?? "Aufgabe konnte nicht gespeichert werden."
      }
    }
  }
}

@available(iOS 15.0, macOS 11.0, *)
private struct HomeworkCreateForm: View {
  @ObservedObject var model: HomeworkCreateModel

  /// Blendet die Tastatur aus, damit sie Auswahlmenues und den Kalender
  /// nicht verdeckt.
  private func dismissKeyboard() {
    #if os(iOS)
    UIApplication.shared.sendAction(
      #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
    )
    #endif
  }

  var body: some View {
    presentation
      .accentColor(model.tint)
      .alert(isPresented: Binding(
        get: { model.error != nil },
        set: { if !$0 { model.error = nil } }
      )) {
        Alert(
          title: Text("Speichern fehlgeschlagen"),
          message: Text(model.error ?? ""),
          dismissButton: .default(Text("OK"))
        )
      }
  }

  @ViewBuilder
  private var presentation: some View {
    #if os(iOS)
    NavigationView {
      form
        .navigationTitle(model.isEditing ? "Aufgabe bearbeiten" : "Neue Aufgabe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { closeButton }
          ToolbarItem(placement: .confirmationAction) { saveButton }
        }
    }
    .navigationViewStyle(.stack)
    #elseif os(macOS)
    VStack(spacing: 0) {
      if #available(macOS 13.0, *) {
        form.formStyle(.grouped)
      } else {
        ScrollView { form.padding(20) }
      }
      Divider()
      HStack {
        Spacer()
        closeButton.keyboardShortcut(.cancelAction)
        saveButton.keyboardShortcut(.defaultAction)
      }
      .padding()
    }
    .frame(minWidth: 460, minHeight: 420)
    #endif
  }

  private var form: some View {
    Form {
      Section(header: Text("Aufgabe")) {
        #if os(iOS)
        titleField
          .textInputAutocapitalization(.sentences)
        #else
        titleField
        #endif
        VStack(alignment: .leading, spacing: 4) {
          Text("Beschreibung")
            .font(.subheadline)
            .foregroundColor(.secondary)
            .accessibilityHidden(true)
          TextEditor(text: $model.notes)
            .font(.body)
            .frame(minHeight: 64, maxHeight: 100)
            .accessibilityLabel("Beschreibung, optional")
        }
      }
      Section(header: Text("Fach und Fälligkeit")) {
        Picker(selection: Binding(get: { model.subjectId }, set: { id in
          dismissKeyboard()
          model.selectSubject(id)
        })) {
          Text("Kein Fach").tag("")
          ForEach(model.subjects) { subject in
            Text(subject.name).tag(subject.id)
          }
        } label: {
          Label("Fach", systemImage: "book")
        }
        .pickerStyle(.menu)
        .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })

        if model.subjectsLoading && model.subjects.isEmpty {
          ProgressView("Fächer werden geladen …").font(.footnote)
        } else if model.subjectsFailed && model.subjects.isEmpty {
          Text("Fächer konnten nicht geladen werden. Du kannst ein eigenes Datum wählen.")
            .font(.footnote)
            .foregroundColor(.secondary)
        }

        Picker(selection: Binding(get: { model.due }, set: { value in
          dismissKeyboard()
          model.selectDue(value)
        })) {
          if model.due == .unset { Text("Auswählen").tag(HomeworkCreateModel.Due.unset) }
          if !model.subjectId.isEmpty {
            Text("Nächste Stunde").tag(HomeworkCreateModel.Due.nextLesson)
          }
          Text("Eigenes Datum").tag(HomeworkCreateModel.Due.customDate)
        } label: {
          Label("Fällig am", systemImage: "calendar")
        }
        .pickerStyle(.menu)
        .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })

        if model.due == .customDate {
          dayPicker
        } else if model.due == .nextLesson {
          if model.lessonsLoading {
            ProgressView("Stunde wird gesucht …").font(.footnote)
          } else {
            Text(model.nextLesson ?? (model.lessonsFailed
              ? "Kalender konnte nicht geladen werden."
              : "Keine kommende Stunde. Wähle ein eigenes Datum."))
              .font(.footnote)
              .foregroundColor(.secondary)
          }
        }
      }
    }
    .disabled(model.saving)
    .modifier(HomeworkKeyboardScrollDismiss())
  }

  /// Platzhalter in derselben Farbe und Deckkraft wie die Beschriftung der
  /// Beschreibung, damit beide Felder einheitlich wirken.
  private var titleField: some View {
    ZStack(alignment: .leading) {
      if model.title.isEmpty {
        Text("Titel")
          .font(.body)
          .foregroundColor(.secondary)
          .accessibilityHidden(true)
      }
      TextField("", text: $model.title)
        .font(.body)
        .accessibilityLabel("Titel")
    }
  }

  @ViewBuilder
  private var dayPicker: some View {
    #if os(iOS)
    if #available(iOS 16.0, *) {
      HomeworkLessonCalendar(
        day: $model.day,
        range: model.allowedDays,
        lessonDays: model.selectedSubject?.lessonDays ?? [],
        markColor: model.selectedSubject?.colorARGB.map { UIColor(chronoARGB: $0) },
        tint: model.tintARGB.map { UIColor(chronoARGB: $0) }
      )
      .accessibilityLabel("Abgabetag")
    } else {
      DatePicker("Abgabetag", selection: $model.day, in: model.allowedDays, displayedComponents: .date)
    }
    #else
    DatePicker("Abgabetag", selection: $model.day, in: model.allowedDays, displayedComponents: .date)
    #endif
  }

  @ViewBuilder
  private var closeButton: some View {
    let button = Button(action: model.close) {
      Image(systemName: "xmark")
        .font(.body.weight(.semibold))
    }
    .accessibilityLabel("Schließen")
    .disabled(model.saving)

    #if os(macOS)
    if #available(macOS 26.0, *) {
      button
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
    } else {
      button
    }
    #else
    // The navigation toolbar supplies its own Liquid Glass background on iOS 26.
    button
    #endif
  }

  private var saveButton: some View {
    Button(action: model.save) {
      if model.saving {
        ProgressView().controlSize(.small).accessibilityLabel("Wird gespeichert")
      } else {
        Text(model.isEditing ? "Fertig" : "Hinzufügen").fontWeight(.semibold)
      }
    }
    .disabled(!model.canSave)
  }
}

/// Blendet die Tastatur beim Scrollen des Formulars aus, wo verfuegbar.
@available(iOS 15.0, macOS 11.0, *)
private struct HomeworkKeyboardScrollDismiss: ViewModifier {
  func body(content: Content) -> some View {
    #if os(iOS)
    if #available(iOS 16.0, *) {
      content.scrollDismissesKeyboard(.interactively)
    } else {
      content
    }
    #else
    content
    #endif
  }
}

/// Wandelt yyyy-MM-dd in einen Tagesschluessel yyyymmdd um.
func homeworkDayKeys(_ values: [String]) -> Set<Int> {
  Set(values.compactMap { Int($0.replacingOccurrences(of: "-", with: "")) })
}

@available(iOS 15.0, macOS 11.0, *)
func chronoColor(argb: Int) -> Color {
  Color(
    .sRGB,
    red: Double((argb >> 16) & 0xFF) / 255,
    green: Double((argb >> 8) & 0xFF) / 255,
    blue: Double(argb & 0xFF) / 255,
    opacity: 1
  )
}

#if os(iOS)
extension UIColor {
  convenience init(chronoARGB value: Int) {
    self.init(
      red: CGFloat((value >> 16) & 0xFF) / 255,
      green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255,
      alpha: 1
    )
  }
}

/// Markiert im Kalender die Unterrichtstage eines Fachs mit einem Punkt in
/// dessen Farbe.
@available(iOS 16.0, *)
final class HomeworkLessonDayDecorator: NSObject, UICalendarViewDelegate {
  private(set) var lessonDays: Set<Int> = []
  private(set) var color: UIColor?

  static func key(_ components: DateComponents) -> Int? {
    guard let year = components.year, let month = components.month, let day = components.day else {
      return nil
    }
    return year * 10_000 + month * 100 + day
  }

  static func components(_ key: Int) -> DateComponents {
    DateComponents(
      calendar: Calendar(identifier: .gregorian),
      year: key / 10_000,
      month: key / 100 % 100,
      day: key % 100
    )
  }

  func calendarView(_ calendarView: UICalendarView, decorationFor dateComponents: DateComponents)
    -> UICalendarView.Decoration? {
    guard let color, let key = Self.key(dateComponents), lessonDays.contains(key) else { return nil }
    return .default(color: color, size: .small)
  }

  func update(_ view: UICalendarView, lessonDays: Set<Int>, color: UIColor?) {
    let changed = color == self.color
      ? self.lessonDays.symmetricDifference(lessonDays)
      : self.lessonDays.union(lessonDays)
    self.lessonDays = lessonDays
    self.color = color
    guard !changed.isEmpty else { return }
    view.reloadDecorations(forDateComponents: changed.map(Self.components), animated: true)
  }
}

@available(iOS 16.0, *)
private struct HomeworkLessonCalendar: UIViewRepresentable {
  @Binding var day: Date
  let range: ClosedRange<Date>
  let lessonDays: Set<Int>
  let markColor: UIColor?
  let tint: UIColor?

  private static let calendar = Calendar(identifier: .gregorian)

  func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

  func makeUIView(context: Context) -> UICalendarView {
    let view = UICalendarView()
    view.calendar = Self.calendar
    view.locale = Locale(identifier: "de_DE")
    view.availableDateRange = DateInterval(start: range.lowerBound, end: range.upperBound)
    view.delegate = context.coordinator.decorator
    let selection = UICalendarSelectionSingleDate(delegate: context.coordinator.selection)
    selection.setSelected(Self.dayComponents(day), animated: false)
    view.selectionBehavior = selection
    view.visibleDateComponents = Self.dayComponents(day)
    view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    context.coordinator.decorator.update(view, lessonDays: lessonDays, color: markColor)
    return view
  }

  func updateUIView(_ view: UICalendarView, context: Context) {
    context.coordinator.parent = self
    context.coordinator.selection.day = day
    if let tint { view.tintColor = tint }
    if let selection = view.selectionBehavior as? UICalendarSelectionSingleDate,
       selection.selectedDate.flatMap(HomeworkLessonDayDecorator.key) != Self.key(day) {
      selection.setSelected(Self.dayComponents(day), animated: false)
    }
    context.coordinator.decorator.update(view, lessonDays: lessonDays, color: markColor)
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
    let width = proposal.width ?? 320
    let height = uiView.systemLayoutSizeFitting(
      CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    ).height
    return CGSize(width: width, height: height)
  }

  static func dayComponents(_ date: Date) -> DateComponents {
    calendar.dateComponents([.year, .month, .day], from: date)
  }

  static func key(_ date: Date) -> Int? {
    HomeworkLessonDayDecorator.key(dayComponents(date))
  }

  final class Coordinator {
    var parent: HomeworkLessonCalendar
    let decorator = HomeworkLessonDayDecorator()
    lazy var selection = HomeworkDaySelectionHandler(day: parent.day) { [weak self] day in
      self?.parent.day = day
    }

    init(parent: HomeworkLessonCalendar) { self.parent = parent }
  }
}

/// Uebernimmt einen angetippten Tag. Ein erneuter Tipp auf den gewaehlten Tag
/// hebt die Auswahl nicht auf, damit immer ein Abgabetag gesetzt bleibt.
@available(iOS 16.0, *)
final class HomeworkDaySelectionHandler: NSObject, UICalendarSelectionSingleDateDelegate {
  private static let calendar = Calendar(identifier: .gregorian)
  var day: Date
  private let onSelect: (Date) -> Void

  init(day: Date, onSelect: @escaping (Date) -> Void) {
    self.day = day
    self.onSelect = onSelect
  }

  func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
    guard let dateComponents,
          let date = Self.calendar.date(from: DateComponents(
            year: dateComponents.year, month: dateComponents.month, day: dateComponents.day
          )) else {
      selection.setSelected(Self.calendar.dateComponents([.year, .month, .day], from: day), animated: false)
      return
    }
    day = date
    onSelect(date)
  }
}
#endif
