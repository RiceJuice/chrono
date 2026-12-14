import Flutter
import UIKit

// The first note row of the tuning fork (C to H) as a real UITabBar.
//
// UIKit draws the same Liquid Glass as in the bottom tab bar
// (ChronoGlassTabBar.swift): dragging across the row lifts the selection into
// the glass lens that follows the finger and snaps onto the released note.
// The bar is sized by Flutter to the note row, so the lens matches one note
// cell instead of the measurements of the bottom tab bar.
//
// Flutter pushes labels, selection and colors via "update" on the channel
// "chrono/tuning_note_bar/<id>" and receives "hover" and "selected" with the
// note index.

@available(iOS 26.0, *)
final class TuningNoteTabBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    TuningNoteTabBarView(frame: frame, id: id, args: args, messenger: messenger)
  }
}

@available(iOS 26.0, *)
private final class TuningNoteTabBarView: NSObject, FlutterPlatformView, UITabBarDelegate,
  UIGestureRecognizerDelegate {
  private let container: TuningNoteTabBarContainer
  private let tabBar = UITabBar()
  private let channel: FlutterMethodChannel
  private var labels: [String] = []
  private var textLabels = false
  private var labelFontSize: CGFloat = 20
  private var labelMaxWidth: CGFloat = 0
  private var items: [UITabBarItem] = []
  private var letterSize = CGSize.zero
  private var hovered: Int?
  /// Set when UIKit reported a selection during the current touch.
  private var selectedDuringTouch = false
  /// Vertical shift that centers the letters in the bar, found by measuring.
  private var letterOffset: CGFloat = 0
  private var centeringPasses = 0
  private var measuredHeight: CGFloat = 0
  /// Space UITabBar (iOS 26) leaves below and beside its platter, measured
  /// in the simulator.
  private static let platterBottomReserve: CGFloat = 21
  private static let platterSideInset: CGFloat = 21

  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    container = TuningNoteTabBarContainer(frame: frame)
    channel = FlutterMethodChannel(name: "chrono/tuning_note_bar/\(id)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = .clear
    container.isOpaque = false

    tabBar.delegate = self
    tabBar.itemPositioning = .fill
    tabBar.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(tabBar)
    // UITabBar (iOS 26) insets its glass platter inside its bounds: a strip
    // below it and a margin left and right. With fillHeight those insets hang
    // outside the view, so the platter fills the requested size and the
    // labels get the full width.
    let fill = (args as? [String: Any])?["fillHeight"] as? Bool == true
    NSLayoutConstraint.activate([
      tabBar.leadingAnchor.constraint(
        equalTo: container.leadingAnchor, constant: fill ? -Self.platterSideInset : 0),
      tabBar.trailingAnchor.constraint(
        equalTo: container.trailingAnchor, constant: fill ? Self.platterSideInset : 0),
      tabBar.topAnchor.constraint(equalTo: container.topAnchor),
      tabBar.bottomAnchor.constraint(
        equalTo: container.bottomAnchor, constant: fill ? Self.platterBottomReserve : 0),
    ])
    container.onLayout = { [weak self] in self?.centerLetters() }

    // Observes the finger only, for the hover haptics; the tab bar keeps its
    // own touch handling and lens.
    let tracker = UILongPressGestureRecognizer(target: self, action: #selector(track(_:)))
    tracker.minimumPressDuration = 0
    tracker.cancelsTouchesInView = false
    tracker.delaysTouchesBegan = false
    tracker.delaysTouchesEnded = false
    tracker.delegate = self
    tabBar.addGestureRecognizer(tracker)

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
    container.overrideUserInterfaceStyle = args["isDark"] as? Bool == true ? .dark : .light
    if let argb = (args["tint"] as? NSNumber)?.intValue {
      let tint = UIColor(tuningNoteARGB: argb)
      if tabBar.tintColor != tint { tabBar.tintColor = tint }
    }

    let newLabels = args["labels"] as? [String] ?? []
    let spoken = args["spokenLabels"] as? [String] ?? newLabels
    let newTextLabels = args["textLabels"] as? Bool ?? false
    let newFontSize = CGFloat((args["fontSize"] as? NSNumber)?.doubleValue ?? 20)
    let newMaxWidth = CGFloat((args["labelWidth"] as? NSNumber)?.doubleValue ?? 0)
    if newLabels != labels || newTextLabels != textLabels || newFontSize != labelFontSize || newMaxWidth != labelMaxWidth {
      textLabels = newTextLabels
      labelFontSize = newFontSize
      labelMaxWidth = newMaxWidth
      rebuildItems(newLabels, spoken: spoken)
    }

    let index = (args["selectedIndex"] as? NSNumber)?.intValue ?? -1
    let target = items.indices.contains(index) ? items[index] : nil
    if tabBar.selectedItem !== target { tabBar.selectedItem = target }
  }

  private func rebuildItems(_ newLabels: [String], spoken: [String]) {
    labels = newLabels
    let font = UIFont.systemFont(ofSize: labelFontSize, weight: .semibold)
    let widest = newLabels.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 28
    let width = labelMaxWidth > 0 ? labelMaxWidth : ceil(widest)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byCharWrapping
    let tallest = newLabels.map {
      ($0 as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font, .paragraphStyle: paragraph], context: nil).height
    }.max() ?? font.lineHeight
    letterSize = textLabels
      ? CGSize(width: width, height: ceil(tallest))
      : CGSize(width: 28, height: 26)
    items = newLabels.enumerated().map { index, label in
      let image = Self.letterImage(label, font: font, size: letterSize)
      let item = UITabBarItem(title: nil, image: image, tag: index)
      item.accessibilityLabel = spoken.indices.contains(index) ? spoken[index] : label
      item.largeContentSizeImage = image
      return item
    }
    letterOffset = 0
    centeringPasses = 0
    tabBar.setItems(items, animated: false)
    container.setNeedsLayout()
  }

  /// Items without a title may keep the space of the hidden title. Measures
  /// where UIKit put the letters and shifts them to the vertical center.
  private func centerLetters() {
    if container.bounds.height != measuredHeight {
      measuredHeight = container.bounds.height
      centeringPasses = 0
    }
    guard centeringPasses < 3, !items.isEmpty, container.bounds.height > 0 else { return }
    tabBar.layoutIfNeeded()
    let letters = Self.imageViews(in: tabBar).filter { view in
      abs(view.bounds.width - letterSize.width) < 1.5 && abs(view.bounds.height - letterSize.height) < 1.5
        && view.window != nil && !view.isHidden
    }
    guard !letters.isEmpty else { return }
    let mids = letters.map { $0.convert(CGPoint(x: 0, y: $0.bounds.midY), to: container).y }
    let average = mids.reduce(0, +) / CGFloat(mids.count)
    let delta = container.bounds.midY - average
    guard abs(delta) > 0.5 else { return }
    centeringPasses += 1
    letterOffset += delta
    for item in items {
      item.imageInsets = UIEdgeInsets(top: letterOffset, left: 0, bottom: -letterOffset, right: 0)
    }
    container.setNeedsLayout()
  }

  // MARK: UITabBarDelegate

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    selectedDuringTouch = true
    channel.invokeMethod("selected", arguments: item.tag)
  }

  // MARK: Hover

  @objc private func track(_ recognizer: UILongPressGestureRecognizer) {
    switch recognizer.state {
    case .began, .changed:
      if recognizer.state == .began { selectedDuringTouch = false }
      guard let index = noteIndex(at: recognizer), index != hovered else { return }
      hovered = index
      channel.invokeMethod("hover", arguments: index)
    case .ended:
      hovered = nil
      // Releasing a drag over the note that is already selected does not make
      // UIKit report a selection. Report it here once the tab bar has handled
      // the touch, so the pitches of that note open as for any other note.
      guard let index = noteIndex(at: recognizer) else { return }
      DispatchQueue.main.async { [weak self] in
        guard let self, !self.selectedDuringTouch,
              let selected = self.tabBar.selectedItem, selected.tag == index else { return }
        self.selectedDuringTouch = true
        self.channel.invokeMethod("selected", arguments: index)
      }
    default:
      hovered = nil
    }
  }

  private func noteIndex(at recognizer: UIGestureRecognizer) -> Int? {
    guard !items.isEmpty, tabBar.bounds.width > 0 else { return nil }
    let x = recognizer.location(in: tabBar).x
    let raw = Int(x / tabBar.bounds.width * CGFloat(items.count))
    return min(max(raw, 0), items.count - 1)
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool { true }

  // MARK: Helpers

  private static func letterImage(_ text: String, font: UIFont, size: CGSize) -> UIImage {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byCharWrapping
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: paragraph]
    let textSize = (text as NSString).size(withAttributes: attributes)
    let image = UIGraphicsImageRenderer(size: size).image { _ in
      if textSize.width > size.width {
        (text as NSString).draw(with: CGRect(origin: .zero, size: size), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil)
      } else {
        (text as NSString).draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2), withAttributes: attributes)
      }
    }
    return image.withRenderingMode(.alwaysTemplate)
  }

  private static func imageViews(in view: UIView) -> [UIImageView] {
    view.subviews.flatMap { subview -> [UIImageView] in
      let own = (subview as? UIImageView).map { [$0] } ?? []
      return own + imageViews(in: subview)
    }
  }

  deinit { channel.setMethodCallHandler(nil) }
}

@available(iOS 26.0, *)
private final class TuningNoteTabBarContainer: UIView {
  var onLayout: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    onLayout?()
  }
}

private extension UIColor {
  convenience init(tuningNoteARGB argb: Int) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }
}
