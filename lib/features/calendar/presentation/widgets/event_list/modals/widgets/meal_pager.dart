import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Seiten nebeneinander ohne Scrollable und ohne angeschnittene Nachbarseite.
///
/// [page] ist die fortlaufende Position (0 = erste Seite). Jede Seite wird in
/// ihrer natürlichen Höhe gelegt; die Höhe des Pagers liegt zwischen den
/// Höhen der beiden gerade sichtbaren Seiten. So folgt sie beim Wischen der
/// aktuellen Seite, und wächst eine Seite (zum Beispiel „Mehr anzeigen“),
/// wächst der Pager mit.
///
/// Gesten verarbeitet der Pager nicht; die steuert der Elternteil über
/// [page].
class MealPager extends MultiChildRenderObjectWidget {
  const MealPager({super.key, required this.page, required super.children});

  final Animation<double> page;

  @override
  RenderMealPager createRenderObject(BuildContext context) =>
      RenderMealPager(page: page);

  @override
  void updateRenderObject(BuildContext context, RenderMealPager renderObject) {
    renderObject.page = page;
  }
}

class _MealPagerParentData extends ContainerBoxParentData<RenderBox> {}

class RenderMealPager extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MealPagerParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MealPagerParentData> {
  RenderMealPager({required Animation<double> page}) : _page = page;

  Animation<double> _page;
  int? _semanticsIndex;

  set page(Animation<double> value) {
    if (identical(value, _page)) return;
    if (attached) _page.removeListener(_onPage);
    _page = value;
    if (attached) _page.addListener(_onPage);
    markNeedsLayout();
  }

  void _onPage() {
    markNeedsLayout();
    // Bedienungshilfen sehen nur die aktuelle Seite; bei Wechsel neu melden.
    if (_semanticsIndex != _currentIndex) {
      _semanticsIndex = _currentIndex;
      markNeedsSemanticsUpdate();
    }
  }

  /// Aktuelle Position, auf die vorhandenen Seiten begrenzt.
  double get _position {
    final last = math.max(0, childCount - 1).toDouble();
    return _page.value.clamp(0.0, last);
  }

  /// Gerundete Seite; nur sie ist für Bedienungshilfen sichtbar.
  int get _currentIndex => _position.round();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _page.addListener(_onPage);
  }

  @override
  void detach() {
    _page.removeListener(_onPage);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MealPagerParentData) {
      child.parentData = _MealPagerParentData();
    }
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    // Unbegrenzte Höhe: Die Seite meldet nie einen Überlauf; was über die
    // verfügbare Höhe hinausgeht, schneidet der Pager ab.
    return BoxConstraints.tightFor(width: width);
  }

  double _lerpHeight(List<double> heights) {
    final position = _position;
    final lower = position.floor();
    final upper = math.min(lower + 1, heights.length - 1);
    return lerpDouble(heights[lower], heights[upper], position - lower)!;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final childConstraints = _childConstraints(constraints);
    final heights = <double>[];
    var child = firstChild;
    while (child != null) {
      heights.add(child.getDryLayout(childConstraints).height);
      child = childAfter(child);
    }
    final height = heights.isEmpty ? 0.0 : _lerpHeight(heights);
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  double _maxChildHeight(double width, {required bool min}) {
    var result = 0.0;
    var child = firstChild;
    while (child != null) {
      result = math.max(
        result,
        min
            ? child.getMinIntrinsicHeight(width)
            : child.getMaxIntrinsicHeight(width),
      );
      child = childAfter(child);
    }
    return result;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _maxChildHeight(width, min: true);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _maxChildHeight(width, min: false);

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final childConstraints = _childConstraints(constraints);
    final heights = <double>[];
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      heights.add(child.size.height);
      child = childAfter(child);
    }
    if (heights.isEmpty) {
      size = constraints.constrain(Size(width, 0));
      return;
    }

    final position = _position;
    size = constraints.constrain(Size(width, _lerpHeight(heights)));

    var index = 0;
    child = firstChild;
    while (child != null) {
      final data = child.parentData! as _MealPagerParentData;
      data.offset = Offset((index - position) * width, 0);
      index++;
      child = childAfter(child);
    }
  }

  bool _isVisible(int index) => (index - _position).abs() < 1;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushClipRect(needsCompositing, offset, Offset.zero & size, (
      context,
      offset,
    ) {
      var index = 0;
      var child = firstChild;
      while (child != null) {
        if (_isVisible(index)) {
          final data = child.parentData! as _MealPagerParentData;
          context.paintChild(child, offset + data.offset);
        }
        index++;
        child = childAfter(child);
      }
    });
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!(Offset.zero & size).contains(position)) return false;
    var child = lastChild;
    var index = childCount - 1;
    while (child != null) {
      if (_isVisible(index)) {
        final data = child.parentData! as _MealPagerParentData;
        final hit = result.addWithPaintOffset(
          offset: data.offset,
          position: position,
          hitTest: (result, transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      index--;
      child = childBefore(child);
    }
    return false;
  }

  /// Die ganze Fläche nimmt Wischgesten an, auch zwischen den Inhalten.
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var index = 0;
    var child = firstChild;
    final current = _currentIndex;
    while (child != null) {
      if (index == current) visitor(child);
      index++;
      child = childAfter(child);
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
