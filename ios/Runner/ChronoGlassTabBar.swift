import Flutter
import UIKit

// Native iOS 26 tab bar with Apple's own search tab.
//
// The tab bar is a real UITabBarController with a UISearchTab. UIKit draws the
// Liquid Glass, morphs the search tab into the search field, collapses the
// other tabs and keeps the field above the keyboard. Nothing of that is
// rebuilt here.
//
// The controller lives in a transparent overlay above the Flutter view. The
// tab contents are empty; Flutter renders the actual pages underneath. Touches
// outside the tab bar and the search field pass through to Flutter.
//
// Flutter owns the state (selected tab, search open, query, visibility) and
// pushes it via "update" on the channel "chrono/native_tab_bar". User
// interaction is reported back on the same channel.

@available(iOS 26.0, *)
final class ChronoNativeTabBar: NSObject {
  private let channel: FlutterMethodChannel
  private var controller: ChronoTabBarController?
  private var overlay: ChronoTabBarOverlayView?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "chrono/native_tab_bar", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(nil); return }
      switch call.method {
      case "update":
        guard let args = call.arguments as? [String: Any] else {
          result(FlutterError(code: "bad_args", message: nil, details: nil))
          return
        }
        self.update(args)
        result(nil)
      case "unfocus":
        self.controller?.unfocusSearch()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func update(_ args: [String: Any]) {
    let visible = args["visible"] as? Bool ?? false
    if controller == nil {
      // Install lazily: before the first visible frame there is nothing to show.
      guard visible, install() else { return }
    }
    controller?.apply(ChronoTabBarState(args))
  }

  /// Puts the tab bar controller's view into the window directly above the
  /// root view, not into the Flutter view, so Flutter's platform views can
  /// never be stacked on top of it while modally presented controllers still
  /// cover it.
  ///
  /// The controller is deliberately not a child of the root view controller:
  /// UIKit requires a child's view to live inside its parent's view and throws
  /// UIViewControllerHierarchyInconsistency otherwise. As a detached
  /// controller it gets its appearance callbacks forwarded manually.
  private func install() -> Bool {
    guard let window = Self.keyWindow, let rootView = window.rootViewController?.view else {
      return false
    }
    let send: (String, Any?) -> Void = { [weak channel] method, arguments in
      channel?.invokeMethod(method, arguments: arguments)
    }
    let tabController = ChronoTabBarController(send: send)
    let overlay = ChronoTabBarOverlayView(frame: window.bounds)
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.tabController = tabController

    tabController.beginAppearanceTransition(true, animated: false)
    tabController.view.frame = overlay.bounds
    tabController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.addSubview(tabController.view)
    window.insertSubview(overlay, aboveSubview: rootView)
    tabController.endAppearanceTransition()

    controller = tabController
    self.overlay = overlay
    return true
  }

  private static var keyWindow: UIWindow? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    return windows.first(where: \.isKeyWindow) ?? windows.first
  }

  deinit { channel.setMethodCallHandler(nil) }
}

// MARK: - State

@available(iOS 26.0, *)
private struct ChronoTabBarState {
  struct Item: Equatable {
    let label: String
    let symbol: String
    let activeSymbol: String
    let imageData: Data?
    let imageScale: CGFloat
    let imageSize: CGFloat
  }

  let items: [Item]
  let selectedIndex: Int
  let searchActive: Bool
  let text: String
  let placeholder: String
  let searchLabel: String
  let filterLabel: String
  let tint: UIColor?
  let isDark: Bool
  let visible: Bool
  let dimmed: Bool

  init(_ args: [String: Any]) {
    items = (args["items"] as? [[String: Any]] ?? []).map { raw in
      Item(
        label: raw["label"] as? String ?? "",
        symbol: raw["symbol"] as? String ?? "circle",
        activeSymbol: raw["activeSymbol"] as? String ?? raw["symbol"] as? String ?? "circle",
        imageData: (raw["image"] as? FlutterStandardTypedData)?.data,
        imageScale: CGFloat((raw["imageScale"] as? NSNumber)?.doubleValue ?? 3),
        imageSize: CGFloat((raw["imageSize"] as? NSNumber)?.doubleValue ?? 24)
      )
    }
    selectedIndex = (args["selectedIndex"] as? NSNumber)?.intValue ?? 0
    searchActive = args["searchActive"] as? Bool ?? false
    text = args["text"] as? String ?? ""
    placeholder = args["placeholder"] as? String ?? "Suchen"
    searchLabel = args["searchLabel"] as? String ?? "Suchen"
    filterLabel = args["filterLabel"] as? String ?? "Filter"
    tint = (args["tint"] as? NSNumber).map { UIColor(chronoTabBarARGB: $0.intValue) }
    isDark = args["isDark"] as? Bool ?? false
    visible = args["visible"] as? Bool ?? false
    dimmed = args["dimmed"] as? Bool ?? false
  }
}

// MARK: - Tab bar controller

@available(iOS 26.0, *)
private final class ChronoTabBarController: UITabBarController, UITabBarControllerDelegate,
  UISearchResultsUpdating, UISearchBarDelegate, UISearchControllerDelegate {
  private let send: (String, Any?) -> Void
  private let searchController = UISearchController(searchResultsController: nil)
  private lazy var searchNavigation = makeSearchNavigation()
  private var regularTabs: [UITab] = []
  private var searchTab: UISearchTab?
  private var items: [ChronoTabBarState.Item] = []
  private var images: [(normal: UIImage?, active: UIImage?)] = []

  /// Index Flutter last confirmed. Only differences are reported back.
  private var flutterIndex = 0
  private var lastText = ""
  /// Set while Flutter's state is applied, so programmatic changes are not
  /// echoed back as user interaction.
  private var applying = false
  private(set) var interactive = false
  /// Set after the X of the search field: it only ends typing. The search
  /// stays active in the tab bar at the bottom with its query and results;
  /// only the collapsed tab button on the left leaves the search.
  private var endingSearchInput = false

  init(send: @escaping (String, Any?) -> Void) {
    self.send = send
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

  override func viewDidLoad() {
    super.viewDidLoad()
    delegate = self
    mode = .tabBar
    // Always the compact bottom tab bar, also on iPad, like the Flutter tabs.
    traitOverrides.horizontalSizeClass = .compact
    view.backgroundColor = .clear
    view.isOpaque = false

    searchController.searchResultsUpdater = self
    searchController.delegate = self
    searchController.obscuresBackgroundDuringPresentation = false
    searchController.hidesNavigationBarDuringPresentation = false
    searchController.automaticallyShowsCancelButton = false
    let searchBar = searchController.searchBar
    searchBar.delegate = self
    searchBar.autocorrectionType = .no
    searchBar.returnKeyType = .search
    searchBar.showsBookmarkButton = true
    searchBar.setImage(UIImage(systemName: "line.3.horizontal.decrease"), for: .bookmark, state: .normal)
  }

  // MARK: Apply Flutter state

  func apply(_ state: ChronoTabBarState) {
    applying = true
    defer { applying = false }

    overrideUserInterfaceStyle = state.isDark ? .dark : .light
    if let tint = state.tint, tabBar.tintColor != tint {
      tabBar.tintColor = tint
      view.tintColor = tint
    }
    if state.items != items { rebuildTabs(state.items) }
    searchTab?.title = state.searchLabel
    searchController.searchBar.placeholder = state.placeholder

    let index = regularTabs.indices.contains(state.selectedIndex) ? state.selectedIndex : 0
    flutterIndex = index
    updateSymbols(selected: index)

    let nativeSearch = searchTab != nil && selectedTab === searchTab
    if state.searchActive, !nativeSearch, let searchTab {
      selectedTab = searchTab
      DispatchQueue.main.async { [weak self] in self?.activateSearchField() }
    } else if !state.searchActive, nativeSearch {
      searchController.isActive = false
      if regularTabs.indices.contains(index) { selectedTab = regularTabs[index] }
    } else if !state.searchActive, regularTabs.indices.contains(index), selectedTab !== regularTabs[index] {
      selectedTab = regularTabs[index]
    }

    // While the field is in use the native text is authoritative; Flutter's
    // echo lags behind fast typing and would drop characters.
    let searchBar = searchController.searchBar
    if !searchBar.isFirstResponder, (searchBar.text ?? "") != state.text {
      searchBar.text = state.text
      lastText = state.text
    }

    interactive = state.visible && !state.dimmed
    tabBar.isUserInteractionEnabled = !state.dimmed
    if isTabBarHidden == state.visible {
      if !state.visible { searchController.searchBar.resignFirstResponder() }
      setTabBarHidden(!state.visible, animated: viewIfLoaded?.window != nil)
    }
    let alpha: CGFloat = state.dimmed ? 0.45 : 1
    if tabBar.alpha != alpha {
      UIView.animate(withDuration: 0.14) { self.tabBar.alpha = alpha }
    }
  }

  func unfocusSearch() {
    searchController.searchBar.resignFirstResponder()
    searchController.searchBar.setShowsCancelButton(false, animated: true)
  }

  private func activateSearchField() {
    guard selectedTab === searchTab else { return }
    searchController.isActive = true
    // iPhone: Tastatur erst auf Tap ins Suchfeld, nicht beim Oeffnen der Suche.
    if UIDevice.current.userInterfaceIdiom != .phone {
      searchController.searchBar.becomeFirstResponder()
    }
  }

  private func rebuildTabs(_ newItems: [ChronoTabBarState.Item]) {
    items = newItems
    images = newItems.map { item in
      if let data = item.imageData, let image = Self.templateImage(data, scale: item.imageScale, size: item.imageSize) {
        return (image, image)
      }
      return (UIImage(systemName: item.symbol), UIImage(systemName: item.activeSymbol))
    }
    regularTabs = newItems.enumerated().map { index, item in
      UITab(title: item.label, image: images[index].normal, identifier: "chrono.tab.\(index)") { _ in
        ChronoClearViewController()
      }
    }
    let search = UISearchTab { [weak self] _ in
      self?.searchNavigation ?? ChronoClearViewController()
    }
    search.automaticallyActivatesSearch = UIDevice.current.userInterfaceIdiom != .phone
    searchTab = search
    setTabs(regularTabs + [search], animated: false)
  }

  private func updateSymbols(selected: Int) {
    for (index, tab) in regularTabs.enumerated() where images.indices.contains(index) {
      let image = index == selected ? images[index].active : images[index].normal
      if tab.image !== image { tab.image = image }
    }
  }

  private func makeSearchNavigation() -> UINavigationController {
    let root = ChronoClearViewController()
    root.navigationItem.searchController = searchController
    root.navigationItem.hidesSearchBarWhenScrolling = false
    root.definesPresentationContext = true

    let navigation = UINavigationController(rootViewController: root)
    let appearance = UINavigationBarAppearance()
    appearance.configureWithTransparentBackground()
    navigation.navigationBar.standardAppearance = appearance
    navigation.navigationBar.scrollEdgeAppearance = appearance
    navigation.navigationBar.compactAppearance = appearance
    navigation.view.backgroundColor = .clear
    return navigation
  }

  /// Views that only exist because UIKit needs a content area. Touches on them
  /// belong to Flutter.
  func isBackground(_ view: UIView) -> Bool {
    if view === self.view { return true }
    if let navigation = searchNavigation.viewIfLoaded, view === navigation { return true }
    if view.isDescendant(of: searchNavigation.navigationBar) { return true }
    return children.contains { $0.viewIfLoaded === view }
      || searchNavigation.viewControllers.contains { $0.viewIfLoaded === view }
  }

  func ownsInteractiveView(_ view: UIView) -> Bool {
    view.isDescendant(of: tabBar) || view.isDescendant(of: searchController.searchBar)
  }

  // MARK: UITabBarControllerDelegate

  func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
    guard !applying else { return }
    if selectedTab === searchTab {
      send("searchActivated", nil)
      return
    }
    guard let index = regularTabs.firstIndex(where: { $0 === selectedTab }) else { return }
    let leftSearch = previousTab != nil && previousTab === searchTab
    if leftSearch, endingSearchInput, let searchTab {
      // UIKit left the search tab because of the X; stay in the search.
      applying = true
      self.selectedTab = searchTab
      applying = false
      return
    }
    if leftSearch {
      searchController.isActive = false
      send("searchDismissed", nil)
    }
    updateSymbols(selected: index)
    // Leaving the search restores the previous tab; only a different tab or a
    // plain tap on a tab is a navigation.
    if !leftSearch || index != flutterIndex {
      send("select", index)
    }
  }

  // MARK: Search

  func updateSearchResults(for searchController: UISearchController) {
    // UIKit empties the field when the X ends the search. The query stays, so
    // the results remain visible and scrollable.
    guard searchController.isActive, !endingSearchInput else { return }
    let text = searchController.searchBar.text ?? ""
    guard text != lastText else { return }
    lastText = text
    guard !applying else { return }
    send("textChanged", text)
  }

  func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
    searchBar.setShowsCancelButton(true, animated: true)
    send("focusChanged", true)
  }

  func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
    searchBar.setShowsCancelButton(false, animated: true)
    send("focusChanged", false)
  }

  func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
    endingSearchInput = true
    unfocusSearch()
    // Fallback in case UIKit never dismisses the search after the X.
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
      self?.endingSearchInput = false
    }
  }

  // MARK: UISearchControllerDelegate

  func didDismissSearchController(_ searchController: UISearchController) {
    guard endingSearchInput else { return }
    // The X dismissed the search. Bring it back at the bottom of the tab bar
    // with the previous query, without the keyboard.
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if let searchTab = self.searchTab, self.selectedTab !== searchTab {
        self.applying = true
        self.selectedTab = searchTab
        self.applying = false
      }
      self.searchController.isActive = true
      self.searchController.searchBar.text = self.lastText
      self.searchController.searchBar.resignFirstResponder()
      self.searchController.searchBar.setShowsCancelButton(false, animated: true)
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.searchController.searchBar.resignFirstResponder()
        self.endingSearchInput = false
      }
    }
  }

  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
    searchBar.resignFirstResponder()
    send("submitted", searchBar.text ?? "")
  }

  func searchBarBookmarkButtonClicked(_ searchBar: UISearchBar) {
    searchBar.resignFirstResponder()
    send("filter", nil)
  }

  // MARK: Helpers

  private static func templateImage(_ data: Data, scale: CGFloat, size: CGFloat) -> UIImage? {
    guard let source = UIImage(data: data, scale: scale) else { return nil }
    let box = CGSize(width: size, height: size)
    let ratio = min(box.width / max(source.size.width, 1), box.height / max(source.size.height, 1))
    let drawn = CGSize(width: source.size.width * ratio, height: source.size.height * ratio)
    let format = UIGraphicsImageRendererFormat()
    format.scale = scale
    let image = UIGraphicsImageRenderer(size: box, format: format).image { _ in
      source.draw(in: CGRect(
        x: (box.width - drawn.width) / 2,
        y: (box.height - drawn.height) / 2,
        width: drawn.width,
        height: drawn.height
      ))
    }
    return image.withRenderingMode(.alwaysTemplate)
  }
}

// MARK: - Overlay

@available(iOS 26.0, *)
private final class ChronoTabBarOverlayView: UIView {
  weak var tabController: ChronoTabBarController?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    isOpaque = false
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard let controller = tabController, controller.interactive,
          let hit = super.hitTest(point, with: event), hit !== self else {
      return nil
    }
    if controller.ownsInteractiveView(hit) { return hit }
    if controller.isBackground(hit) { return nil }
    // UIKit's private full-screen wrappers (transition and layout containers).
    let area = hit.bounds.width * hit.bounds.height
    if area >= bounds.width * bounds.height * 0.5 { return nil }
    return hit
  }
}

@available(iOS 26.0, *)
private final class ChronoClearViewController: UIViewController {
  override func loadView() {
    let view = UIView()
    view.backgroundColor = .clear
    view.isOpaque = false
    self.view = view
  }
}

private extension UIColor {
  convenience init(chronoTabBarARGB argb: Int) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }
}
