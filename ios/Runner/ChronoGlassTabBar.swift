import Flutter
import SwiftUI
import UIKit

// Native iOS 26 tab bar with a separate Liquid Glass search button.
//
// Normal state: the tab capsule sits on the left, a round glass search button
// on the right. Tapping the button morphs both glass shapes inside one
// GlassEffectContainer: the tabs collapse into a circle with the current tab
// icon, the search button stretches into a search field and the magnifying
// glass flies to the field's leading corner.
//
// Flutter owns the state (selected tab, search open, query) and pushes it via
// "update". User interaction is reported back on the same channel.

@available(iOS 26.0, *)
final class ChronoGlassTabBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    ChronoGlassTabBarPlatformView(frame: frame, id: viewId, args: args, messenger: messenger)
  }
}

@available(iOS 26.0, *)
private final class ChronoGlassTabBarPlatformView: NSObject, FlutterPlatformView {
  private let model = ChronoGlassTabBarModel()
  private let host: UIHostingController<ChronoGlassTabBarView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "chrono/glass_tab_bar/\(id)", binaryMessenger: messenger)
    self.channel = channel
    let send: (String, Any?) -> Void = { [weak channel] method, arguments in
      channel?.invokeMethod(method, arguments: arguments)
    }
    host = UIHostingController(rootView: ChronoGlassTabBarView(model: model, send: send))
    super.init()

    // Flutter positions the view (including above the keyboard). SwiftUI must
    // neither add safe-area padding nor do its own keyboard avoidance.
    host.safeAreaRegions = []
    host.view.frame = frame
    host.view.backgroundColor = .clear
    host.view.isOpaque = false
    host.view.clipsToBounds = false

    apply(args, animated: false)

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(nil); return }
      switch call.method {
      case "update":
        self.apply(call.arguments, animated: true)
        result(nil)
      case "unfocus":
        self.model.unfocusRequest &+= 1
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host.view }

  private func apply(_ arguments: Any?, animated: Bool) {
    guard let args = arguments as? [String: Any] else { return }
    if let isDark = args["isDark"] as? Bool {
      host.overrideUserInterfaceStyle = isDark ? .dark : .light
    }
    model.apply(args, animated: animated)
  }

  deinit { channel.setMethodCallHandler(nil) }
}

// MARK: - Model

@available(iOS 26.0, *)
private final class ChronoGlassTabBarModel: ObservableObject {
  struct Item: Equatable {
    let label: String
    let symbol: String
    let activeSymbol: String
    let image: UIImage?
    let imageSize: CGFloat
  }

  @Published var items: [Item] = []
  @Published var selectedIndex = 0
  @Published var searchActive = false
  @Published var text = ""
  @Published var placeholder = "Suchen"
  @Published var searchLabel = "Suchen"
  @Published var filterLabel = "Filter"
  @Published var tint: Color = .accentColor
  @Published var focusRequest = 0
  @Published var unfocusRequest = 0

  /// Bytes of the last applied images, so unchanged icons are not decoded again.
  private var imageBytes: [Data?] = []

  var selectedItem: Item? {
    items.indices.contains(selectedIndex) ? items[selectedIndex] : items.first
  }

  func apply(_ args: [String: Any], animated: Bool) {
    if let rawItems = args["items"] as? [[String: Any]] {
      let bytes = rawItems.map { ($0["image"] as? FlutterStandardTypedData)?.data }
      let newItems = rawItems.enumerated().map { index, raw -> Item in
        let data = bytes[index]
        let scale = CGFloat((raw["imageScale"] as? NSNumber)?.doubleValue ?? 3.0)
        let reuse = index < items.count && index < imageBytes.count && imageBytes[index] == data
        let image = reuse ? items[index].image : data.flatMap { UIImage(data: $0, scale: scale) }
        return Item(
          label: raw["label"] as? String ?? "",
          symbol: raw["symbol"] as? String ?? "circle",
          activeSymbol: raw["activeSymbol"] as? String ?? raw["symbol"] as? String ?? "circle",
          image: image,
          imageSize: CGFloat((raw["imageSize"] as? NSNumber)?.doubleValue ?? 24)
        )
      }
      imageBytes = bytes
      if newItems != items { items = newItems }
    }
    if let value = args["placeholder"] as? String, value != placeholder { placeholder = value }
    if let value = args["searchLabel"] as? String, value != searchLabel { searchLabel = value }
    if let value = args["filterLabel"] as? String, value != filterLabel { filterLabel = value }
    if let argb = (args["tint"] as? NSNumber)?.intValue {
      let color = Color(uiColor: Self.color(fromARGB: argb))
      if color != tint { tint = color }
    }
    let nextIndex = (args["selectedIndex"] as? NSNumber)?.intValue ?? selectedIndex
    let nextSearch = args["searchActive"] as? Bool ?? searchActive

    // While the field is in use, the native text is authoritative. Flutter's
    // echo of the query lags behind fast typing and would drop characters.
    if let value = args["text"] as? String, value != text, !(searchActive && nextSearch) {
      text = value
    }
    let change = {
      self.selectedIndex = nextIndex
      self.searchActive = nextSearch
    }
    let searchChanged = nextSearch != searchActive
    if nextIndex != selectedIndex || searchChanged {
      if animated {
        withAnimation(searchChanged ? ChronoGlassTabBarView.morph : ChronoGlassTabBarView.selection, change)
      } else {
        change()
      }
    }
    if searchChanged {
      if nextSearch { focusRequest &+= 1 } else { unfocusRequest &+= 1 }
    }
  }

  private static func color(fromARGB argb: Int) -> UIColor {
    UIColor(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }
}

// MARK: - View

@available(iOS 26.0, *)
private struct ChronoGlassTabBarView: View {
  @ObservedObject var model: ChronoGlassTabBarModel
  let send: (String, Any?) -> Void

  @Namespace private var glassSpace
  @Namespace private var motionSpace
  @FocusState private var fieldFocused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  static let morph = Animation.spring(response: 0.46, dampingFraction: 0.84)
  static let selection = Animation.spring(response: 0.34, dampingFraction: 0.82)

  private enum Metrics {
    static let barHeight: CGFloat = 62
    static let searchHeight: CGFloat = 52
    static let spacing: CGFloat = 12
    static let sideInset: CGFloat = 21
    static let tabInset: CGFloat = 4
    static let symbolSize: CGFloat = 19
    static let lensSize: CGFloat = 18
    static let labelSize: CGFloat = 10
  }

  private enum GlassID: Hashable { case tabs, search }

  var body: some View {
    GlassEffectContainer(spacing: Metrics.spacing) {
      HStack(spacing: Metrics.spacing) {
        if model.searchActive {
          collapsedTabButton
          searchField
        } else {
          tabCapsule
          searchButton
        }
      }
    }
    .padding(.horizontal, Metrics.sideInset)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .onChange(of: model.focusRequest) { _, _ in focusField() }
    .onChange(of: model.unfocusRequest) { _, _ in fieldFocused = false }
    .onChange(of: fieldFocused) { _, focused in send("focusChanged", focused) }
    .onChange(of: model.text) { _, text in send("textChanged", text) }
  }

  private var morphAnimation: Animation {
    reduceMotion ? .easeInOut(duration: 0.2) : Self.morph
  }

  // MARK: Tabs

  private var tabCapsule: some View {
    HStack(spacing: 0) {
      ForEach(Array(model.items.enumerated()), id: \.offset) { index, item in
        tabButton(item: item, index: index)
      }
    }
    .padding(Metrics.tabInset)
    .frame(maxWidth: .infinity)
    .frame(height: Metrics.barHeight)
    .glassEffect(.regular.interactive(), in: .capsule)
    .glassEffectID(GlassID.tabs, in: glassSpace)
  }

  private func tabButton(item: ChronoGlassTabBarModel.Item, index: Int) -> some View {
    let selected = index == model.selectedIndex
    return Button {
      selectTab(index)
    } label: {
      VStack(spacing: 2) {
        tabIcon(item, selected: selected)
          .frame(height: 26)
          .matchedGeometryEffect(id: "tab-icon-\(index)", in: motionSpace, isSource: selected)
        Text(item.label)
          .font(.system(size: Metrics.labelSize, weight: .semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .foregroundStyle(selected ? AnyShapeStyle(model.tint) : AnyShapeStyle(.primary))
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        if selected {
          Capsule()
            .fill(Color.primary.opacity(0.08))
            .matchedGeometryEffect(id: "selection", in: motionSpace)
        }
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(item.label)
    .accessibilityAddTraits(selected ? [.isSelected] : [])
  }

  @ViewBuilder
  private func tabIcon(_ item: ChronoGlassTabBarModel.Item, selected: Bool) -> some View {
    if let image = item.image {
      Image(uiImage: image)
        .renderingMode(.template)
        .resizable()
        .scaledToFit()
        .frame(width: item.imageSize, height: item.imageSize)
    } else {
      Image(systemName: selected ? item.activeSymbol : item.symbol)
        .font(.system(size: Metrics.symbolSize, weight: .medium))
    }
  }

  private var searchButton: some View {
    Button(action: activateSearch) {
      lens
        .frame(width: Metrics.barHeight, height: Metrics.barHeight)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(.primary)
    .glassEffect(.regular.interactive(), in: .circle)
    .glassEffectID(GlassID.search, in: glassSpace)
    .accessibilityLabel(model.searchLabel)
  }

  // MARK: Search

  private var collapsedTabButton: some View {
    Button(action: dismissSearch) {
      Group {
        if let item = model.selectedItem {
          tabIcon(item, selected: false)
            .matchedGeometryEffect(id: "tab-icon-\(model.selectedIndex)", in: motionSpace)
        }
      }
      .frame(width: Metrics.searchHeight, height: Metrics.searchHeight)
      .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(.primary)
    .glassEffect(.regular.interactive(), in: .circle)
    .glassEffectID(GlassID.tabs, in: glassSpace)
    .accessibilityLabel(model.selectedItem?.label ?? "")
    .accessibilityHint("Beendet die Suche")
  }

  private var searchField: some View {
    HStack(spacing: 8) {
      lens
        .foregroundStyle(.secondary)
      TextField(model.placeholder, text: $model.text)
        .font(.system(size: 17))
        .lineLimit(1)
        .submitLabel(.search)
        .autocorrectionDisabled()
        .focused($fieldFocused)
        .onSubmit { send("submitted", model.text) }
        .transition(.opacity)
      if !model.text.isEmpty {
        Button {
          model.text = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 17))
            .foregroundStyle(.secondary)
            .frame(width: 30, height: Metrics.searchHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Suchtext löschen")
        .transition(.opacity.combined(with: .scale(scale: 0.6)))
      }
      Button {
        fieldFocused = false
        send("filter", nil)
      } label: {
        Image(systemName: "line.3.horizontal.decrease")
          .font(.system(size: 17, weight: .medium))
          .foregroundStyle(.secondary)
          .frame(width: 36, height: Metrics.searchHeight)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(model.filterLabel)
      .transition(.opacity)
    }
    .padding(.leading, 16)
    .padding(.trailing, 6)
    .frame(maxWidth: .infinity)
    .frame(height: Metrics.searchHeight)
    .contentShape(Capsule())
    .onTapGesture { fieldFocused = true }
    .glassEffect(.regular.interactive(), in: .capsule)
    .glassEffectID(GlassID.search, in: glassSpace)
    .animation(Self.selection, value: model.text.isEmpty)
  }

  private var lens: some View {
    Image(systemName: "magnifyingglass")
      .font(.system(size: Metrics.lensSize, weight: .medium))
      .matchedGeometryEffect(id: "lens", in: motionSpace)
  }

  // MARK: Actions

  private func selectTab(_ index: Int) {
    if index != model.selectedIndex {
      withAnimation(Self.selection) { model.selectedIndex = index }
    }
    send("select", index)
  }

  private func activateSearch() {
    guard !model.searchActive else { return }
    withAnimation(morphAnimation) { model.searchActive = true }
    send("searchActivated", nil)
    focusField()
  }

  private func dismissSearch() {
    guard model.searchActive else { return }
    fieldFocused = false
    withAnimation(morphAnimation) { model.searchActive = false }
    send("searchDismissed", nil)
  }

  private func focusField() {
    guard model.searchActive else { return }
    // Let the morph start first, like UISearchTab does before the keyboard.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
      if model.searchActive { fieldFocused = true }
    }
  }
}
