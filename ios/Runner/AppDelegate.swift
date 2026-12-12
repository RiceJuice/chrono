import ActivityKit
import Flutter
import UIKit
import SwiftUI

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var homeworkCreateChannel: HomeworkCreateChannel?
  private var examFormChannel: ExamFormChannel?
  private var musicLessonEditorChannel: AnyObject?
  private var tuningForkHaptics: TuningForkHapticsChannel?
  private var dismissHomeworkUndo: (() -> Void)?
  /// ChronoNativeTabBar (iOS 26+); typed as AnyObject for older deployment targets.
  private var nativeTabBar: AnyObject?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 16.1, *) {
      LiveActivityTokenReporter.start()
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if #available(iOS 26.0, *),
       let searchRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoNativeSearch") {
      searchRegistrar.register(ChronoSearchFactory(messenger: searchRegistrar.messenger()), withId: "chrono/native_search")
    }
    if #available(iOS 26.0, *),
       let tabBarRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoNativeTabBar") {
      nativeTabBar = ChronoNativeTabBar(messenger: tabBarRegistrar.messenger())
    }
    if let switchRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoSettingsSwitch") {
      let messenger = switchRegistrar.messenger()
      switchRegistrar.register(SettingsSwitchFactory(messenger: messenger), withId: "chrono/settings_switch")
      FlutterMethodChannel(name: "chrono/settings_switch", binaryMessenger: messenger)
        .setMethodCallHandler { call, result in
          result(call.method == "isAvailable" ? true : FlutterMethodNotImplemented)
        }
    }
    if #available(iOS 16.0, *),
       let musicRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoMusicLessonEditor") {
      musicLessonEditorChannel = MusicLessonEditorChannel(messenger: musicRegistrar.messenger()) { [weak self] in
        self?.keyWindow
      }
    }
    if let colorRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoColorPicker") {
      FlutterMethodChannel(name: "chrono/color_picker", binaryMessenger: colorRegistrar.messenger())
        .setMethodCallHandler { [weak self] call, result in
          guard call.method == "pickAndConfirm" else { result(FlutterMethodNotImplemented); return }
          guard let options = call.arguments as? [String: Any],
                let root = self?.keyWindow?.rootViewController else {
            result(FlutterError(code: "unavailable", message: nil, details: nil))
            return
          }
          ChronoColorPicker.present(from: root, options: options, result: result)
        }
    }
    if let hapticsRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoTuningForkHaptics") {
      tuningForkHaptics = TuningForkHapticsChannel(messenger: hapticsRegistrar.messenger())
    }
    if #available(iOS 26.0, *),
       let noteBarRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChronoTuningNoteTabBar") {
      noteBarRegistrar.register(
        TuningNoteTabBarFactory(messenger: noteBarRegistrar.messenger()),
        withId: "chrono/tuning_note_bar"
      )
    }
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HomeworkDatePicker") else { return }
    registrar.register(HomeworkContextMenuFactory(messenger: registrar.messenger()),
                       withId: "chrono/homework_context_menu")
    homeworkCreateChannel = HomeworkCreateChannel(messenger: registrar.messenger()) { [weak self] in self?.keyWindow }
    examFormChannel = ExamFormChannel(messenger: registrar.messenger()) { [weak self] in self?.keyWindow }
    let undoChannel = FlutterMethodChannel(name: "chrono/homework_undo", binaryMessenger: registrar.messenger())
    undoChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "show",
            let args = call.arguments as? [String: String],
            let message = args["message"], let action = args["action"] else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self, let host = self.keyWindow?.rootViewController?.view else {
        result(FlutterError(code: "no_window", message: nil, details: nil))
        return
      }
      self.showHomeworkUndo(in: host, message: message, action: action, result: result)
    }
    let channel = FlutterMethodChannel(name: "chrono/homework_date", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickDate", let args = call.arguments as? [String: Any] else {
        result(FlutterMethodNotImplemented); return
      }
      guard let root = self?.keyWindow?.rootViewController else {
        result(FlutterError(code: "no_window", message: "Kalender nicht verfügbar", details: nil)); return
      }
      var presenter = root
      while let presented = presenter.presentedViewController { presenter = presented }
      let picker = HomeworkDatePickerController()
      picker.modalPresentationStyle = .formSheet
      picker.preferredContentSize = CGSize(width: 400, height: 480)
      picker.arguments = args
      picker.completion = result
      presenter.present(picker, animated: true)
    }
  }

  private var keyWindow: UIWindow? {
    window ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }.first(where: { $0.isKeyWindow })
  }

  private func showHomeworkUndo(in host: UIView, message: String, action: String, result: @escaping FlutterResult) {
    dismissHomeworkUndo?()

    let label = UILabel()
    label.text = message
    label.font = .preferredFont(forTextStyle: .subheadline)
    label.adjustsFontForContentSizeCategory = true
    label.numberOfLines = 0
    label.textColor = .label

    let button = UIButton(type: .system)
    button.setTitle(action, for: .normal)
    button.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
    button.titleLabel?.adjustsFontForContentSizeCategory = true
    button.tintColor = .secondaryLabel
    button.setContentCompressionResistancePriority(.required, for: .horizontal)

    let toast = UIStackView(arrangedSubviews: [label, button])
    toast.axis = host.traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
    toast.alignment = .center
    toast.spacing = 12
    toast.isLayoutMarginsRelativeArrangement = true
    toast.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14)
    toast.backgroundColor = .secondarySystemBackground
    toast.layer.cornerRadius = 16
    toast.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(toast)

    let safeArea = host.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      toast.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
      toast.leadingAnchor.constraint(greaterThanOrEqualTo: safeArea.leadingAnchor, constant: 16),
      toast.trailingAnchor.constraint(lessThanOrEqualTo: safeArea.trailingAnchor, constant: -16),
      // Keep the action above the tab bar.
      toast.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -72),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])

    let finish: (Bool) -> Void = { [weak self, weak toast] tapped in
      guard let toast, toast.superview != nil else { return }
      toast.removeFromSuperview()
      self?.dismissHomeworkUndo = nil
      result(tapped)
    }
    dismissHomeworkUndo = { finish(false) }
    button.addAction(UIAction { _ in finish(true) }, for: .touchUpInside)
    UIAccessibility.post(notification: .announcement, argument: "\(message). \(action).")
    DispatchQueue.main.asyncAfter(deadline: .now() + (UIAccessibility.isVoiceOverRunning ? 10 : 4)) {
      finish(false)
    }
  }
}

private final class ChronoColorPicker: UIViewController, UIColorPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate {
  private let picker = UIColorPickerViewController()
  private let tintColor: UIColor
  private var result: FlutterResult?

  static func present(from root: UIViewController, options: [String: Any], result: @escaping FlutterResult) {
    var presenter = root
    while let presented = presenter.presentedViewController { presenter = presented }
    guard !(presenter is ChronoColorPicker), presenter.viewIfLoaded?.window != nil, !presenter.isBeingDismissed,
          let selected = options["color"] as? Int, let tint = options["tint"] as? Int else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }

    let sheet = ChronoColorPicker(
      selected: selected, tint: tint, isDark: options["isDark"] as? Bool == true, result: result
    )
    presenter.present(sheet, animated: true)
    sheet.presentationController?.delegate = sheet
  }

  private init(selected: Int, tint: Int, isDark: Bool, result: @escaping FlutterResult) {
    self.tintColor = Self.color(from: tint)
    self.result = result
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .formSheet
    preferredContentSize = CGSize(width: 440, height: 620)
    overrideUserInterfaceStyle = isDark ? .dark : .light
    picker.supportsAlpha = false
    picker.selectedColor = Self.color(from: selected)
    picker.delegate = self
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    view.tintColor = tintColor

    let toolbar = UIToolbar()
    toolbar.items = [
      UIBarButtonItem(title: "Abbrechen", style: .plain, target: self, action: #selector(cancel)),
      UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
      UIBarButtonItem(title: "Hinzufügen", style: .done, target: self, action: #selector(confirm)),
    ]
    toolbar.translatesAutoresizingMaskIntoConstraints = false

    addChild(picker)
    let pickerView = picker.view!
    pickerView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(pickerView)
    view.addSubview(toolbar)
    NSLayoutConstraint.activate([
      pickerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      pickerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      pickerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      pickerView.bottomAnchor.constraint(equalTo: toolbar.topAnchor),
      toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      toolbar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
      toolbar.heightAnchor.constraint(equalToConstant: 44),
    ])
    picker.didMove(toParent: self)
  }

  func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
    cancel()
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(nil, dismissSheet: false)
  }

  @objc private func cancel() {
    finish(nil)
  }

  @objc private func confirm() {
    view.endEditing(true)
    let color = picker.selectedColor
    let srgb = CGColorSpace(name: CGColorSpace.sRGB)
    let converted = srgb.flatMap { color.cgColor.converted(to: $0, intent: .defaultIntent, options: nil) }
    let displayColor = converted.map { UIColor(cgColor: $0) } ?? color
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    guard displayColor.getRed(&red, green: &green, blue: &blue, alpha: nil) else {
      finish(FlutterError(code: "invalid_color", message: nil, details: nil))
      return
    }
    let value = 0xFF000000 | (Self.byte(red) << 16) | (Self.byte(green) << 8) | Self.byte(blue)
    finish(value)
  }

  private func finish(_ value: Any?, dismissSheet: Bool = true) {
    guard let result else { return }
    self.result = nil
    if dismissSheet, presentingViewController != nil, !isBeingDismissed {
      dismiss(animated: true) { result(value) }
    } else {
      result(value)
    }
  }

  private static func byte(_ component: CGFloat) -> Int {
    Int((min(max(component, 0), 1) * 255).rounded())
  }

  private static func color(from value: Int) -> UIColor {
    UIColor(
      red: CGFloat((value >> 16) & 0xFF) / 255,
      green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255,
      alpha: 1
    )
  }
}

/// Gleicher Typname wie in der Widget Extension: ActivityKit ordnet Activities
/// darueber zu. Hier werden nur die Push-Tokens gelesen.
@available(iOS 16.1, *)
struct LiveActivitiesAppAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {}
  var id = UUID()
}

/// Meldet den Update-Token jeder Live Activity (Stundenplan, Ablaufplan) an den Server, auch
/// wenn iOS die Activity per Push gestartet und die App nur im Hintergrund
/// geweckt hat. Das live_activities-Plugin beobachtet nur selbst gestartete
/// Activities, ohne diesen Token kommen Stundenwechsel nie an.
@available(iOS 16.1, *)
@MainActor
private enum LiveActivityTokenReporter {
  private static let endpoint =
    URL(string: "https://chrbvfaknykaycwumuba.supabase.co/functions/v1/live-activity")!
  private static var observedActivityIds = Set<String>()

  static func start() {
    for activity in Activity<LiveActivitiesAppAttributes>.activities {
      observe(activity)
    }
    Task {
      for await activity in Activity<LiveActivitiesAppAttributes>.activityUpdates {
        observe(activity)
      }
    }
  }

  private static func observe(_ activity: Activity<LiveActivitiesAppAttributes>) {
    guard observedActivityIds.insert(activity.id).inserted else { return }
    Task {
      for await tokenData in activity.pushTokenUpdates {
        await report(
          token: tokenData.map { String(format: "%02x", $0) }.joined(),
          activityUuid: activity.attributes.id.uuidString
        )
      }
    }
  }

  /// [activityUuid] ordnet den Token der Activity zu: Stundenplan und
  /// Ablaufplan koennen gleichzeitig laufen.
  private static func report(token: String, activityUuid: String) async {
    // Installations-ID aus SharedPreferences (PushDeviceRepository).
    guard let deviceId = UserDefaults.standard.string(forKey: "flutter.push_device_install_id")
    else { return }
    var request = URLRequest(url: endpoint)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try? JSONSerialization.data(withJSONObject: [
      "mode": "token",
      "device_id": deviceId,
      "token": token,
      "activity_uuid": activityUuid,
    ])
    _ = try? await URLSession.shared.data(for: request)
  }
}

private final class HomeworkDatePickerController: UIViewController {
  var arguments: [String: Any] = [:]
  var completion: FlutterResult?
  private let picker = UIDatePicker()
  private var selectedDay = Date()
  private var calendarHelpers: [NSObject] = []
  private let calendar = Calendar(identifier: .gregorian)
  private let formatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter
  }()
  private func date(_ key: String) -> Date? {
    (arguments[key] as? String).flatMap(formatter.date(from:))
  }
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    isModalInPresentation = true
    if let tint = (arguments["tint"] as? NSNumber)?.intValue {
      view.tintColor = UIColor(chronoARGB: tint)
    }
    if let isDark = arguments["isDark"] as? Bool {
      overrideUserInterfaceStyle = isDark ? .dark : .light
    }
    let minimum = date("minimum")
    let maximum = date("maximum")
    selectedDay = date("initial") ?? Date()
    let dayView: UIView
    if #available(iOS 16.0, *) {
      dayView = makeCalendar(minimum: minimum, maximum: maximum)
    } else {
      picker.datePickerMode = .date
      picker.locale = Locale(identifier: "de_DE")
      picker.preferredDatePickerStyle = .inline
      picker.minimumDate = minimum
      picker.maximumDate = maximum
      picker.date = selectedDay
      dayView = picker
    }
    let cancel = UIButton(type: .system)
    cancel.setTitle("Abbrechen", for: .normal)
    cancel.addTarget(self, action: #selector(cancelled), for: .touchUpInside)
    let done = UIButton(type: .system)
    done.setTitle("Fertig", for: .normal)
    done.addTarget(self, action: #selector(confirmed), for: .touchUpInside)
    let buttons = UIStackView(arrangedSubviews: [cancel, UIView(), done])
    let title = UILabel()
    title.text = "Abgabetag"
    title.font = .preferredFont(forTextStyle: .headline)
    title.textAlignment = .center
    done.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    let stack = UIStackView(arrangedSubviews: [buttons, title, dayView])
    stack.axis = .vertical
    stack.spacing = 12
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
    ])
    if let sheet = sheetPresentationController {
      if #available(iOS 16.0, *) {
        sheet.detents = [.custom(identifier: .init("homeworkCalendar")) { context in
          min(540, context.maximumDetentValue)
        }, .large()]
      } else {
        sheet.detents = [.large()]
      }
      sheet.prefersGrabberVisible = true
    }
  }
  @available(iOS 16.0, *)
  private func makeCalendar(minimum: Date?, maximum: Date?) -> UICalendarView {
    let calendarView = UICalendarView()
    calendarView.calendar = calendar
    calendarView.locale = Locale(identifier: "de_DE")
    if let minimum, let maximum, minimum <= maximum {
      calendarView.availableDateRange = DateInterval(start: minimum, end: maximum)
    }
    let decorator = HomeworkLessonDayDecorator()
    let handler = HomeworkDaySelectionHandler(day: selectedDay) { [weak self] day in
      self?.selectedDay = day
    }
    calendarHelpers = [decorator, handler]
    calendarView.delegate = decorator
    let dayComponents = calendar.dateComponents([.year, .month, .day], from: selectedDay)
    let selection = UICalendarSelectionSingleDate(delegate: handler)
    selection.setSelected(dayComponents, animated: false)
    calendarView.selectionBehavior = selection
    calendarView.visibleDateComponents = dayComponents
    decorator.update(
      calendarView,
      lessonDays: homeworkDayKeys(arguments["markedDays"] as? [String] ?? []),
      color: (arguments["markColor"] as? NSNumber).map { UIColor(chronoARGB: $0.intValue) }
    )
    return calendarView
  }
  @objc private func cancelled() { finish(nil) }
  @objc private func confirmed() {
    if #available(iOS 16.0, *) {
      finish(formatter.string(from: selectedDay))
    } else {
      finish(formatter.string(from: picker.date))
    }
  }
  private func finish(_ value: String?) {
    dismiss(animated: true) { self.completion?(value); self.completion = nil }
  }
}


@available(iOS 26.0, *)
private final class ChronoSearchFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    ChronoSearchPlatformView(frame: frame, id: viewId, args: args, messenger: messenger)
  }
}

@available(iOS 26.0, *)
private final class ChronoSearchState: ObservableObject {
  @Published var text: String
  @Published var focused = false
  init(text: String) { self.text = text }
}

@available(iOS 26.0, *)
private final class ChronoSearchPlatformView: NSObject, FlutterPlatformView {
  private let host: UIHostingController<ChronoSearchField>
  private let channel: FlutterMethodChannel
  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    let params = args as? [String: Any] ?? [:]
    let state = ChronoSearchState(text: params["text"] as? String ?? "")
    let channel = FlutterMethodChannel(name: "chrono/native_search/\(id)", binaryMessenger: messenger)
    self.channel = channel
    host = UIHostingController(rootView: ChronoSearchField(state: state, channel: channel))
    super.init()
    host.view.frame = frame
    host.view.backgroundColor = .clear
    host.overrideUserInterfaceStyle = params["isDark"] as? Bool == true ? .dark : .light
    channel.setMethodCallHandler { call, result in
      if call.method == "unfocus" {
        state.focused = false
        result(nil)
      } else { result(FlutterMethodNotImplemented) }
    }
  }
  func view() -> UIView { host.view }
  deinit { channel.setMethodCallHandler(nil) }
}

@available(iOS 26.0, *)
private struct ChronoSearchField: View {
  @ObservedObject var state: ChronoSearchState
  let channel: FlutterMethodChannel
  @FocusState private var focused: Bool
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      TextField("Suche nach Termin", text: $state.text)
        .font(.system(size: 17))
        .submitLabel(.search)
        .focused($focused)
        .onSubmit { focused = false }
      if !state.text.isEmpty {
        Button { state.text = "" } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
        }.accessibilityLabel("Suchtext löschen")
      }
      Button {
        focused = false
        channel.invokeMethod("filter", arguments: nil)
      } label: {
        Image(systemName: "line.3.horizontal.decrease").foregroundStyle(.secondary)
          .frame(width: 32, height: 44).contentShape(Rectangle())
      }.accessibilityLabel("Filter")
    }
    .buttonStyle(.plain)
    .padding(.leading, 12).padding(.trailing, 4)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .glassEffect(.regular.interactive(), in: .capsule)
    .onChange(of: state.text) { _, text in channel.invokeMethod("textChanged", arguments: text) }
    .onChange(of: focused) { _, value in
      state.focused = value
      channel.invokeMethod("focusChanged", arguments: value)
    }
    .onChange(of: state.focused) { _, value in focused = value }
  }
}


private final class HomeworkContextMenuFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    HomeworkContextMenuView(frame: frame, id: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }
}

private final class HomeworkContextMenuView: NSObject, FlutterPlatformView, UIContextMenuInteractionDelegate {
  private let content: UIView
  private let channel: FlutterMethodChannel
  private let completed: Bool
  private let flagged: Bool
  private let title: String
  private let examOnly: Bool

  init(frame: CGRect, id: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    content = UIView(frame: frame)
    channel = FlutterMethodChannel(name: "chrono/homework_context_menu/\(id)", binaryMessenger: messenger)
    completed = args["completed"] as? Bool ?? false
    flagged = args["flagged"] as? Bool ?? false
    title = args["title"] as? String ?? "Aufgabe"
    examOnly = args["examOnly"] as? Bool ?? false
    super.init()
    content.backgroundColor = .clear
    content.addInteraction(UIContextMenuInteraction(delegate: self))
    content.isAccessibilityElement = true
    content.accessibilityLabel = title
    content.accessibilityHint = examOnly ? "Gedrückt halten für Prüfungsaktionen" : "Gedrückt halten für Aufgabenaktionen"
    content.accessibilityCustomActions = [
      UIAccessibilityCustomAction(name: "Bearbeiten", actionHandler: { [weak self] _ in self?.send("edit"); return true }),
      UIAccessibilityCustomAction(name: completed ? "Als offen markieren" : "Als erledigt markieren", actionHandler: { [weak self] _ in self?.send("toggle"); return true }),
      UIAccessibilityCustomAction(name: flagged ? "Markierung entfernen" : "Markieren", actionHandler: { [weak self] _ in self?.send("flag"); return true }),
      UIAccessibilityCustomAction(name: "Löschen", actionHandler: { [weak self] _ in self?.send("delete"); return true })
    ]
    if examOnly {
      content.accessibilityCustomActions = content.accessibilityCustomActions?.filter { $0.name == "Bearbeiten" || $0.name == "Löschen" }
    }
    let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
    swipe.direction = .left
    if !examOnly { content.addGestureRecognizer(swipe) }
  }
  func view() -> UIView { content }
  private func send(_ action: String) { channel.invokeMethod("action", arguments: action) }
  @objc private func swiped() { send("delete") }

  func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
      configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
    UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      guard let self else { return nil }
      let edit = UIAction(title: "Bearbeiten", image: UIImage(systemName: "pencil")) { [weak self] _ in self?.send("edit") }
      let toggle = UIAction(title: self.completed ? "Als offen markieren" : "Als erledigt markieren",
                            image: UIImage(systemName: self.completed ? "circle" : "checkmark.circle")) { [weak self] _ in self?.send("toggle") }
      let flag = UIAction(title: self.flagged ? "Markierung entfernen" : "Markieren",
                          image: UIImage(systemName: self.flagged ? "flag.slash" : "flag")) { [weak self] _ in self?.send("flag") }
      let delete = UIAction(title: "Löschen", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in self?.send("delete") }
      if self.examOnly {
        return UIMenu(children: [edit, UIMenu(options: .displayInline, children: [delete])])
      }
      return UIMenu(children: [edit, toggle, flag, UIMenu(options: .displayInline, children: [delete])])
    }
  }
}

private final class SettingsSwitchFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    SettingsSwitchView(frame: frame, id: id, args: args, messenger: messenger)
  }
}

private final class SettingsSwitchView: NSObject, FlutterPlatformView {
  private let container: UIView
  private let control = UISwitch()
  private let channel: FlutterMethodChannel

  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    container = UIView(frame: frame)
    channel = FlutterMethodChannel(name: "chrono/settings_switch/\(id)", binaryMessenger: messenger)
    super.init()
    control.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(control)
    NSLayoutConstraint.activate([
      control.centerXAnchor.constraint(equalTo: container.centerXAnchor),
      control.centerYAnchor.constraint(equalTo: container.centerYAnchor),
    ])
    control.addTarget(self, action: #selector(changed), for: .valueChanged)
    update(args)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "update" else { result(FlutterMethodNotImplemented); return }
      self?.update(call.arguments)
      result(nil)
    }
  }

  func view() -> UIView { container }

  private func update(_ arguments: Any?) {
    guard let args = arguments as? [String: Any] else { return }
    control.setOn(args["value"] as? Bool ?? false, animated: false)
    control.isEnabled = args["enabled"] as? Bool ?? false
    control.accessibilityLabel = args["label"] as? String
    container.overrideUserInterfaceStyle = args["isDark"] as? Bool == true ? .dark : .light
  }

  @objc private func changed() {
    channel.invokeMethod("changed", arguments: control.isOn)
  }

  deinit { channel.setMethodCallHandler(nil) }
}
