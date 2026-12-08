import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

/// Swipe-to-delete row that follows the finger and behaves like the platform.
///
/// Apple (iOS, macOS): swiping left pulls a delete button out from behind the
/// row's trailing edge. Releasing past half of the button keeps it open, a tap
/// on it deletes. Swiping further than [_appleFullSwipeFraction] of the width
/// arms a full swipe (haptic), which deletes on release. All motion uses a
/// critically damped spring that keeps the release velocity.
///
/// Material (Android and others): Gmail-style swipe to dismiss. The background
/// turns from neutral to Chrono red once the threshold is crossed, releasing
/// past it (or flinging) dismisses the row with Material easing.
///
/// In both cases the row first slides out and collapses, then [onDelete] runs.
/// This keeps the list from jumping when the data source removes the item. If
/// [onDelete] returns false, the row expands and slides back.
class SwipeToDeleteRow extends StatefulWidget {
  const SwipeToDeleteRow({
    super.key,
    required this.child,
    required this.onDelete,
    this.deleteLabel = 'Löschen',
  });

  final Widget child;
  final Future<bool> Function() onDelete;
  final String deleteLabel;

  @override
  State<SwipeToDeleteRow> createState() => _SwipeToDeleteRowState();
}

class _SwipeToDeleteRowState extends State<SwipeToDeleteRow>
    with TickerProviderStateMixin {
  /// Only one row may show its delete button at a time.
  static final ValueNotifier<_SwipeToDeleteRowState?> _openRow = ValueNotifier(
    null,
  );

  static const double _appleFullSwipeFraction = 0.6;
  static const double _appleFullSwipeReleaseFraction = 0.5;
  static const double _materialDismissFraction = 0.4;
  static const double _flingVelocity = 450;
  static const double _materialFlingVelocity = 1000;

  static final SpringDescription _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
    ratio: 1,
  );

  /// Horizontal offset of the row content in logical pixels (<= 0).
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _collapse = AnimationController(
    vsync: this,
    value: 1,
  );
  late final Animation<double> _collapseCurve = CurvedAnimation(
    parent: _collapse,
    curve: Curves.easeInOutCubic,
  );

  bool _apple = false;
  double _width = 0;
  double _buttonWidth = 76;
  bool _open = false;
  bool _armed = false;
  bool _dragging = false;
  bool _deleting = false;
  ScrollPosition? _scrollPosition;

  double get _openExtent => _buttonWidth + AppSpacing.m;

  @override
  void initState() {
    super.initState();
    _openRow.addListener(_handleOpenRowChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _scrollPosition) {
      _scrollPosition?.isScrollingNotifier.removeListener(_handleScrolling);
      _scrollPosition = position;
      _scrollPosition?.isScrollingNotifier.addListener(_handleScrolling);
    }
  }

  @override
  void dispose() {
    _openRow.removeListener(_handleOpenRowChanged);
    if (_openRow.value == this) _openRow.value = null;
    _scrollPosition?.isScrollingNotifier.removeListener(_handleScrolling);
    _offset.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _handleOpenRowChanged() {
    final other = _openRow.value;
    if (other != null && other != this && !_deleting && _offset.value != 0) {
      _close();
    }
  }

  void _handleScrolling() {
    final scrolling = _scrollPosition?.isScrollingNotifier.value ?? false;
    if (scrolling && !_dragging && !_deleting && _offset.value != 0) {
      _close();
    }
  }

  void _setOpen(bool open) {
    if (_open == open) return;
    setState(() => _open = open);
    if (open) {
      _openRow.value = this;
    } else if (_openRow.value == this) {
      _openRow.value = null;
    }
  }

  void _setArmed(bool armed) {
    if (_armed == armed) return;
    setState(() => _armed = armed);
    if (armed) {
      _apple ? AppHaptics.medium() : AppHaptics.light();
    }
  }

  void _updateArmed(double reveal) {
    if (_apple) {
      final arm = _width * _appleFullSwipeFraction;
      final release = _width * _appleFullSwipeReleaseFraction;
      _setArmed(_armed ? reveal > release : reveal > arm);
    } else {
      _setArmed(reveal > _width * _materialDismissFraction);
    }
  }

  TickerFuture _animateTo(double target, {double velocity = 0}) {
    if (_apple) {
      return _offset.animateWith(
        SpringSimulation(_spring, _offset.value, target, velocity),
      );
    }
    return _offset.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _close({double velocity = 0}) {
    _setOpen(false);
    _setArmed(false);
    _animateTo(0, velocity: velocity);
  }

  void _openActions({double velocity = 0}) {
    _setOpen(true);
    _setArmed(false);
    _animateTo(-_openExtent, velocity: velocity);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_deleting) return;
    _dragging = true;
    _offset.stop();
    // Claim the open slot so another open row closes right away.
    _openRow.value = this;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_deleting || !_dragging) return;
    final next = (_offset.value + (details.primaryDelta ?? 0)).clamp(
      -_width,
      0.0,
    );
    _offset.value = next;
    _updateArmed(-next);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_deleting || !_dragging) return;
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0;
    final reveal = -_offset.value;

    if (_apple) {
      if (_armed) {
        _delete(velocity: velocity);
      } else if (velocity < -_flingVelocity) {
        _openActions(velocity: velocity);
      } else if (velocity > _flingVelocity) {
        _close(velocity: velocity);
      } else if (reveal > _openExtent / 2) {
        _openActions(velocity: velocity);
      } else {
        _close(velocity: velocity);
      }
      return;
    }

    final flung = velocity < -_materialFlingVelocity && reveal > _width * 0.15;
    if (_armed || flung) {
      _delete(velocity: velocity);
    } else {
      _close(velocity: velocity);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    if (_open) {
      _openActions();
    } else {
      _close();
    }
  }

  Future<void> _delete({double velocity = 0}) async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _armed = true;
      _open = false;
    });
    if (_openRow.value == this) _openRow.value = null;

    await _animateTo(-_width, velocity: velocity);
    if (!mounted) return;
    await _collapse.animateTo(
      0,
      duration: Duration(milliseconds: _apple ? 300 : 250),
    );
    if (!mounted) return;

    final deleted = await widget.onDelete();
    if (!mounted) return;
    if (deleted) {
      AppHaptics.medium();
      return;
    }

    unawaited(AppHaptics.error());
    await _collapse.animateTo(1, duration: const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() {
      _deleting = false;
      _armed = false;
    });
    await _animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    _apple = platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    _buttonWidth = (_apple ? 76.0 : 64.0) * textScale;

    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.deleteLabel): _delete,
      },
      child: SizeTransition(
        sizeFactor: _collapseCurve,
        axisAlignment: -1,
        child: TapRegion(
          onTapOutside: _open ? (_) => _close() : null,
          child: LayoutBuilder(
            builder: (context, constraints) {
              _width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: _handleDragStart,
                onHorizontalDragUpdate: _handleDragUpdate,
                onHorizontalDragEnd: _handleDragEnd,
                onHorizontalDragCancel: _handleDragCancel,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: [
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _offset,
                          builder: (context, _) => _buildBackground(context),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _offset,
                        child: widget.child,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(math.min(_offset.value, 0), 0),
                          child: child,
                        ),
                      ),
                      if (_open)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          right: _openExtent,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _close,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBackground(BuildContext context) {
    final reveal = -math.min(_offset.value, 0.0);
    if (reveal < 0.5 && !_deleting) return const SizedBox.shrink();

    const inset = AppSpacing.m;
    final left = math.max(_width - reveal, inset);
    final width = math.max(_width - inset - left, 0.0);
    final progress = (reveal / _openExtent).clamp(0.0, 1.0);
    final labelOpacity = Curves.easeIn.transform(
      ((progress - 0.3) / 0.7).clamp(0.0, 1.0),
    );

    return FadeTransition(
      opacity: _collapseCurve,
      child: Stack(
        children: [
          Positioned(
            left: left,
            width: width,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
            child: _apple
                ? _AppleDeleteButton(
                    label: widget.deleteLabel,
                    contentWidth: _buttonWidth,
                    labelOpacity: labelOpacity,
                    onPressed: _open ? _delete : null,
                  )
                : _MaterialDismissBackground(
                    armed: _armed,
                    contentWidth: _buttonWidth,
                    iconOpacity: labelOpacity,
                    label: widget.deleteLabel,
                  ),
          ),
        ],
      ),
    );
  }
}

class _AppleDeleteButton extends StatelessWidget {
  const _AppleDeleteButton({
    required this.label,
    required this.contentWidth,
    required this.labelOpacity,
    required this.onPressed,
  });

  final String label;
  final double contentWidth;
  final double labelOpacity;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = scheme.onDestructive;

    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: AppSquircle.shape(AppRadius.l)),
          child: ColoredBox(
            color: scheme.destructiveFill,
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: contentWidth,
              maxWidth: contentWidth,
              child: Opacity(
                opacity: labelOpacity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.trash_fill,
                          color: foreground,
                          size: 20,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          maxLines: 1,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MaterialDismissBackground extends StatelessWidget {
  const _MaterialDismissBackground({
    required this.armed,
    required this.contentWidth,
    required this.iconOpacity,
    required this.label,
  });

  final bool armed;
  final double contentWidth;
  final double iconOpacity;
  final String label;

  static const _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = armed
        ? scheme.destructiveFill
        : scheme.surfaceContainerHighest;
    final foreground = armed ? scheme.onDestructive : scheme.onSurfaceVariant;

    return ClipPath(
      clipper: ShapeBorderClipper(shape: AppSquircle.shape(AppRadius.l)),
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: background),
        duration: _duration,
        builder: (context, color, child) =>
            ColoredBox(color: color ?? background, child: child),
        child: OverflowBox(
          alignment: Alignment.centerRight,
          minWidth: contentWidth,
          maxWidth: contentWidth,
          child: Opacity(
            opacity: iconOpacity,
            child: AnimatedScale(
              scale: armed ? 1 : 0.85,
              duration: _duration,
              curve: Curves.easeOut,
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: foreground),
                duration: _duration,
                builder: (context, color, _) => Icon(
                  Icons.delete_outline,
                  color: color ?? foreground,
                  size: 24,
                  semanticLabel: label,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
