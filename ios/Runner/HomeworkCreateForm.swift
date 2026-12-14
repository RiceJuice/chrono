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

/// Native examination editor. SwiftUI owns the sheet, pickers and toolbar glass.
@available(iOS 15.0, macOS 11.0, *)
final class ExamFormChannel {
  private let channel: FlutterMethodChannel
  private let window: () -> HomeworkCreateWindow?
  private var model: ExamFormModel?

  init(messenger: FlutterBinaryMessenger, window: @escaping () -> HomeworkCreateWindow?) {
    self.window = window
    channel = FlutterMethodChannel(name: "chrono/exam_form", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self, let options = call.arguments as? [String: Any] else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "update":
        self.model?.update(options)
        result(nil)
      case "present":
        guard self.model == nil, let window = self.window() else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        let model = ExamFormModel(options: options, channel: self.channel)
        self.model = model
        let content = ExamNativeForm(model: model).environment(\.locale, Locale(identifier: "de_DE"))
        let finish: () -> Void = { [weak self] in self?.model = nil; result(nil) }
        #if os(iOS)
        guard var presenter = window.rootViewController else {
          self.model = nil
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        while let next = presenter.presentedViewController { presenter = next }
        guard presenter.viewIfLoaded?.window != nil, !presenter.isBeingDismissed else {
          self.model = nil
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        let sheet = UIHostingController(rootView: content)
        sheet.modalPresentationStyle = .formSheet
        sheet.preferredContentSize = CGSize(width: 540, height: 610)
        sheet.isModalInPresentation = true
        if let tint = options["tint"] as? NSNumber {
          sheet.view.tintColor = UIColor(chronoARGB: tint.intValue)
        }
        if let dark = options["isDark"] as? Bool { sheet.overrideUserInterfaceStyle = dark ? .dark : .light }
        model.close = { [weak sheet] in sheet?.dismiss(animated: true, completion: finish) }
        presenter.present(sheet, animated: true)
        #elseif os(macOS)
        guard window.attachedSheet == nil else {
          self.model = nil
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        let sheet = NSWindow(contentViewController: NSHostingController(rootView: content))
        sheet.styleMask = [.titled]
        sheet.setContentSize(NSSize(width: 520, height: 480))
        model.close = { [weak window, weak sheet] in if let sheet { window?.endSheet(sheet) } }
        window.beginSheet(sheet) { _ in finish() }
        #endif
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}

@available(iOS 15.0, macOS 11.0, *)
private final class ExamFormModel: ObservableObject {
  struct Subject: Identifiable {
    let id: String
    let name: String
    /// Fachfarbe als ARGB, inklusive individueller Anpassung.
    let colorARGB: Int?
    /// Tage mit Unterricht in diesem Fach als yyyymmdd.
    let lessonDays: Set<Int>
  }
  struct Kind: Identifiable { let id: Int; let label: String }
  struct Lesson { let subjectId: String; let start: Date; let end: Date }
  @Published var subjects: [Subject] = []
  @Published var kinds: [Kind] = []
  @Published var subjectId = ""
  @Published var kind = -1
  @Published var start: Date
  @Published var end: Date
  @Published var loading = false
  @Published var failed = false
  @Published var saving = false
  @Published var error: String?
  @Published var customPeriod = false
  let editing: Bool
  let tint: Color?
  let tintARGB: Int?
  var close: () -> Void = {}
  private let channel: FlutterMethodChannel
  private var lessons: [Lesson] = []
  private var touched = false
  private var originalKind: Kind?

  init(options: [String: Any], channel: FlutterMethodChannel) {
    self.channel = channel
    tintARGB = (options["tint"] as? NSNumber)?.intValue
    tint = tintARGB.map { chronoColor(argb: $0) }
    let exam = options["exam"] as? [String: Any]
    editing = exam != nil
    let initialStart = Self.date(exam?["start"]) ?? Date()
    start = initialStart
    end = Self.date(exam?["end"]) ?? initialStart.addingTimeInterval(45 * 60)
    if let exam {
      subjectId = exam["subjectId"] as? String ?? ""
      kind = exam["kind"] as? Int ?? -1
      if let label = exam["kindLabel"] as? String { originalKind = Kind(id: kind, label: label) }
      touched = true
    }
    update(options)
  }

  static func date(_ value: Any?) -> Date? {
    (value as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
  }

  func update(_ options: [String: Any]) {
    loading = options["subjectsLoading"] as? Bool ?? false
    failed = options["subjectsFailed"] as? Bool ?? false
    subjects = (options["subjects"] as? [[String: Any]] ?? []).compactMap {
      guard let id = $0["id"] as? String, let name = $0["name"] as? String else { return nil }
      return Subject(
        id: id,
        name: name,
        colorARGB: ($0["color"] as? NSNumber)?.intValue,
        lessonDays: homeworkDayKeys($0["lessonDays"] as? [String] ?? [])
      )
    }
    let updatedKinds: [Kind] = (options["kinds"] as? [[String: Any]] ?? []).compactMap {
      guard let id = $0["id"] as? Int, let label = $0["label"] as? String else { return nil }
      return Kind(id: id, label: label)
    }
    // Keep an existing legacy type selectable when editing its date or subject.
    kinds = updatedKinds
    if let originalKind, !kinds.contains(where: { $0.id == originalKind.id }) {
      kinds.append(originalKind)
    }
    if !kinds.contains(where: { $0.id == kind }) { kind = kinds.first?.id ?? -1 }
    lessons = (options["lessons"] as? [[String: Any]] ?? []).compactMap {
      guard let id = $0["subjectId"] as? String, let start = Self.date($0["start"]),
            let end = Self.date($0["end"]) else { return nil }
      return Lesson(subjectId: id, start: start, end: end)
    }.sorted { $0.start < $1.start }
    if !touched {
      subjectId = options["currentSubjectId"] as? String ?? subjectId
      suggestLesson(on: nil)
    }
  }

  var selectedSubject: Subject? { subjects.first { $0.id == subjectId } }

  /// Kalenderbereich; schließt ein älteres Prüfungsdatum beim Bearbeiten ein.
  var allowedDays: ClosedRange<Date> {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())
    let lower = min(calendar.startOfDay(for: start), calendar.date(byAdding: .year, value: -1, to: today) ?? today)
    let upper = calendar.date(byAdding: .year, value: 6, to: today) ?? today
    return lower...upper
  }

  func selectSubject(_ value: String) {
    touched = true
    subjectId = value
    suggestLesson(on: Calendar.current.startOfDay(for: start))
  }

  func selectDay(_ value: Date) {
    touched = true
    let calendar = Calendar.current
    let day = calendar.dateComponents([.year, .month, .day], from: value)
    func moved(_ date: Date) -> Date {
      var components = calendar.dateComponents([.hour, .minute], from: date)
      components.year = day.year; components.month = day.month; components.day = day.day
      return calendar.date(from: components) ?? date
    }
    start = moved(start); end = moved(end)
    suggestLesson(on: value)
  }

  func selectStart(_ value: Date) {
    touched = true; customPeriod = true
    let duration = end.timeIntervalSince(start)
    start = value; end = value.addingTimeInterval(duration)
  }
  func selectEnd(_ value: Date) { touched = true; customPeriod = true; end = value }
  func selectKind(_ value: Int) { touched = true; kind = value }

  var schoolHours: Int {
    let duration = end.timeIntervalSince(start)
    let hours = Int(duration / (45 * 60))
    return !customPeriod && hours >= 1 && hours <= 8 && duration == Double(hours * 45 * 60) ? hours : 0
  }

  func selectSchoolHours(_ value: Int) {
    touched = true
    customPeriod = value == 0
    if value >= 1 && value <= 8 { end = start.addingTimeInterval(Double(value * 45 * 60)) }
  }

  private func suggestLesson(on day: Date?) {
    guard let lesson = lessons.first(where: { lesson in
      lesson.subjectId == subjectId && (day.map { Calendar.current.isDate(lesson.start, inSameDayAs: $0) } ?? (lesson.end > Date()))
    }) else { return }
    start = lesson.start; end = lesson.end; customPeriod = false
  }

  var canSave: Bool { !saving && subjects.contains(where: { $0.id == subjectId }) && kind >= 0 && end > start }

  func save() {
    guard canSave else { return }
    saving = true
    error = nil
    channel.invokeMethod("save", arguments: [
      "subjectId": subjectId, "kind": kind,
      "start": Int64(start.timeIntervalSince1970 * 1000),
      "end": Int64(end.timeIntervalSince1970 * 1000),
    ]) { [weak self] response in
      DispatchQueue.main.async {
        guard let self else { return }
        self.saving = false
        if response == nil || response is NSNull { self.close() }
        else { self.error = response as? String ?? "Prüfung konnte nicht gespeichert werden." }
      }
    }
  }
}

@available(iOS 15.0, macOS 11.0, *)
private struct ExamNativeForm: View {
  @ObservedObject var model: ExamFormModel

  /// Wie im Hausaufgaben-Formular: Kalender mit den Unterrichtstagen des
  /// gewählten Fachs in dessen Farbe.
  @ViewBuilder
  private var dayPicker: some View {
    let day = Binding(get: { model.start }, set: model.selectDay)
    #if os(iOS)
    if #available(iOS 16.0, *) {
      HomeworkLessonCalendar(
        day: day,
        range: model.allowedDays,
        lessonDays: model.selectedSubject?.lessonDays ?? [],
        markColor: model.selectedSubject?.colorARGB.map { UIColor(chronoARGB: $0) },
        tint: model.tintARGB.map { UIColor(chronoARGB: $0) }
      )
      .accessibilityLabel("Datum")
    } else {
      DatePicker("Datum", selection: day, displayedComponents: .date)
    }
    #else
    DatePicker("Datum", selection: day, displayedComponents: .date)
    #endif
  }
  var body: some View {
    NavigationView {
      Form {
        Section {
          if model.loading { ProgressView("Fächer werden geladen") }
          if model.failed { Text("Fächer konnten nicht geladen werden.").foregroundColor(.red) }
          Picker("Fach", selection: Binding(get: { model.subjectId }, set: model.selectSubject)) {
            Text("Fach auswählen").tag("")
            ForEach(model.subjects) { subject in Text(subject.name).tag(subject.id) }
          }
          Picker("Prüfungsart", selection: Binding(get: { model.kind }, set: model.selectKind)) {
            ForEach(model.kinds) { kind in Text(kind.label).tag(kind.id) }
          }
        }
        Section {
          dayPicker
          Picker("Zeitraum", selection: Binding(get: { model.schoolHours }, set: model.selectSchoolHours)) {
            Text("Eigener Zeitraum").tag(0)
            ForEach(1...8, id: \.self) { hours in
              Text("\(hours) \(hours == 1 ? "Schulstunde" : "Schulstunden") (\(hours * 45) Min.)").tag(hours)
            }
          }
          DatePicker("Beginn", selection: Binding(get: { model.start }, set: model.selectStart), displayedComponents: .hourAndMinute)
          DatePicker("Ende", selection: Binding(get: { model.end }, set: model.selectEnd), displayedComponents: .hourAndMinute)
          if model.end <= model.start { Text("Das Ende muss nach dem Beginn liegen.").foregroundColor(.red) }
        }
        if let error = model.error { Section { Text(error).foregroundColor(.red).accessibilityLabel(error) } }
      }
      .disabled(model.saving)
      .navigationTitle(model.editing ? "Prüfung bearbeiten" : "Neue Prüfung")
      #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { model.close() }.disabled(model.saving) }
        ToolbarItem(placement: .confirmationAction) { Button(model.saving ? "Speichern …" : "Speichern") { model.save() }.disabled(!model.canSave) }
      }
    }
    #if os(iOS)
    .navigationViewStyle(.stack)
    #endif
    .accentColor(model.tint)
  }
}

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
