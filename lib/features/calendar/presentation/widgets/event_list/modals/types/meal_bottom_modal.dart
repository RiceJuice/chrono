import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_alternatives_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_pager_nudge_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_expandable_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_images.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_bottom_modal_typography.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_badge.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_pill.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_pager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

/// Abstand zum oberen Sheet-Rand ohne Foto: Platz für Griff und die 44 px hohe
/// Admin-Schaltfläche (6 px Rand).
const double kMealPageTopWithoutPhoto = 52;

/// Oberkante des Badges ohne Foto (unter dem Griff).
const double kMealBadgeTopWithoutPhoto = 20;

/// Mindesthöhe des Speiseplan-Modals als Anteil der Displayhöhe.
const double kMealModalMinHeightFraction = 0.6;

/// Fotohöhe im Normalfall und kleinste Fotohöhe bei großer Schrift.
const double kMealPhotoHeight = kBottomModalImagesPanelHeight;
const double kMealPhotoMinHeight = 120;

/// Zeilen der eingeklappten Beschreibung im Normalfall.
const int kMealDescriptionMaxLines = 3;

const double _kGapAfterTop = AppSpacing.m;
const double _kGapTitleTime = AppSpacing.xs;
const double _kGapTimeDescription = AppSpacing.m;
const double _kPageBottom = AppSpacing.l;

/// Abstand zwischen Inhalt und Pille sowie zwischen Pille und Home-Leiste.
const double kMealControlTopGap = AppSpacing.s;
const double kMealControlBottomGap = 28;

/// Wie weit der Anstupser die Seite anwischt.
const double kMealPagerNudgeDistance = 46;

/// Aufteilung einer Seite: Fotohöhe und Zeilen der eingeklappten
/// Beschreibung, so dass alles ohne Scrollen passt.
@immutable
class MealPagePlan {
  const MealPagePlan({
    required this.photoHeight,
    required this.descriptionLines,
  });

  final double photoHeight;
  final int descriptionLines;
}

TextStyle _titleStyle(BuildContext context) => GoogleFonts.libreBaskerville(
  fontSize: 24,
  fontWeight: FontWeight.bold,
  height: 1.15,
  color: Theme.of(context).colorScheme.onSurface,
);

TextStyle? _timeStyle(BuildContext context) => Theme.of(
  context,
).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600);

TextStyle? _descriptionStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Theme.of(context).textTheme.bodyMedium?.copyWith(
    color: scheme.onSurface.withValues(alpha: AppOpacity.secondaryContent),
  );
}

double _textHeight(
  BuildContext context,
  String text,
  TextStyle? style,
  double width, {
  int? maxLines,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: math.max(0, width));
  final height = painter.height;
  painter.dispose();
  return height;
}

/// Höhe des Kopfbereichs ohne Foto (Badge wächst mit der Schrift).
double _topWithoutPhoto(BuildContext context, CalendarEntry entry) {
  final label = entry.dietKind.badgeLabel;
  if (label == null) return kMealPageTopWithoutPhoto;
  final badge =
      _textHeight(
        context,
        label,
        Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        double.infinity,
      ) +
      kMealDietBadgeVerticalChrome;
  return math.max(kMealPageTopWithoutPhoto, kMealBadgeTopWithoutPhoto + badge);
}

/// Legt Fotohöhe und Beschreibungszeilen fest, damit die Seite in
/// [maxHeight] passt: zuerst schrumpft das Foto (bis [kMealPhotoMinHeight]),
/// dann werden es weniger Zeilen (bis eine).
MealPagePlan planMealPage({
  required BuildContext context,
  required CalendarEntry entry,
  required double width,
  required double maxHeight,
  required bool showImage,
}) {
  final textWidth = width - EventBottomModalTypography.contentHorizontal * 2;
  final description = entry.displayDescription;
  final fixed =
      _kGapAfterTop +
      _textHeight(context, entry.eventName, _titleStyle(context), textWidth) +
      _kGapTitleTime +
      _textHeight(
        context,
        calendarEntryTimeRangeText(entry, suffix: ' Uhr'),
        _timeStyle(context),
        textWidth,
      ) +
      _kPageBottom +
      (showImage ? 0 : _topWithoutPhoto(context, entry));

  double descriptionHeight(int lines) => description.isEmpty
      ? 0
      : _kGapTimeDescription +
            _textHeight(
              context,
              description,
              _descriptionStyle(context),
              textWidth,
              maxLines: lines,
            );

  if (!maxHeight.isFinite) {
    return const MealPagePlan(
      photoHeight: kMealPhotoHeight,
      descriptionLines: kMealDescriptionMaxLines,
    );
  }
  for (var lines = kMealDescriptionMaxLines; lines >= 1; lines--) {
    final rest = fixed + descriptionHeight(lines);
    if (!showImage) {
      if (rest <= maxHeight || lines == 1) {
        return MealPagePlan(photoHeight: 0, descriptionLines: lines);
      }
      continue;
    }
    final photo = maxHeight - rest;
    if (photo >= kMealPhotoMinHeight || lines == 1) {
      return MealPagePlan(
        photoHeight: photo.clamp(kMealPhotoMinHeight, kMealPhotoHeight),
        descriptionLines: lines,
      );
    }
  }
  return const MealPagePlan(
    photoHeight: kMealPhotoMinHeight,
    descriptionLines: 1,
  );
}

/// Detailansicht einer Mahlzeit.
///
/// Gibt es für denselben Tag und dieselbe Mahlzeit Alternativen, wischt man
/// zwischen ganzen Seiten (Foto mit Kennzeichnung, Titel, Uhrzeit,
/// Beschreibung); darunter steht die Schiebepille. Startseite ist das Gericht,
/// das zur Ernährungseinstellung in den Kalendereinstellungen passt.
///
/// Das Modal scrollt nie: Es ist so hoch wie sein Inhalt und passt sich bei
/// großer Schrift an (siehe [planMealPage]).
class MealBottomModal extends ConsumerStatefulWidget {
  const MealBottomModal({
    super.key,
    required this.entry,
    this.onVisibleEntryIdChanged,
    this.minHeight = 0,
  });

  final CalendarEntry entry;

  /// Mindesthöhe des Modals (das Sheet geht mindestens so weit hoch).
  final double minHeight;

  /// Meldet die Id des gerade sichtbaren Gerichts (für „Bearbeiten“).
  final ValueChanged<String>? onVisibleEntryIdChanged;

  @override
  ConsumerState<MealBottomModal> createState() => _MealBottomModalState();
}

class _MealBottomModalState extends ConsumerState<MealBottomModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _page;

  List<CalendarEntry> _entries = const [];
  bool _positioned = false;
  bool _interacted = false;
  bool _dragging = false;
  String? _visibleId;
  double _width = 1;
  Timer? _nudgeTimer;

  @override
  void initState() {
    super.initState();
    _page = AnimationController.unbounded(vsync: this)
      ..addListener(_onPageChanged);
  }

  @override
  void dispose() {
    _nudgeTimer?.cancel();
    _page.dispose();
    super.dispose();
  }

  int get _currentIndex =>
      _page.value.round().clamp(0, math.max(0, _entries.length - 1));

  void _onPageChanged() {
    if (_entries.isEmpty) return;
    final id = _entries[_currentIndex].id;
    if (id == _visibleId) return;
    _visibleId = id;
    if (_dragging) AppHaptics.selection();
    final callback = widget.onVisibleEntryIdChanged;
    if (callback == null) return;
    // Während des Builds (Begrenzen der Seite) erst nach dem Frame melden.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visibleId == id) callback(id);
      });
    } else {
      callback(id);
    }
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  void _markInteracted() {
    _nudgeTimer?.cancel();
    if (_interacted) return;
    _interacted = true;
    unawaited(ref.read(mealPagerNudgePendingProvider.notifier).markDone());
  }

  void _scheduleNudge(int start) {
    unawaited(
      ref.read(mealPagerNudgePendingProvider.future).then((pending) {
        if (!pending || !mounted || _interacted || _reduceMotion) return;
        _nudgeTimer = Timer(const Duration(milliseconds: 450), () async {
          if (!mounted || _interacted || _entries.length < 2) return;
          final direction = start < _entries.length - 1 ? 1 : -1;
          final peak = start + direction * kMealPagerNudgeDistance / _width;
          await _page.animateTo(
            peak,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
          if (!mounted || _interacted) return;
          await _page.animateTo(
            start.toDouble(),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
          );
        });
      }),
    );
  }

  double _withResistance(double next) {
    final last = (_entries.length - 1).toDouble();
    if (next < 0) return next * 0.3;
    if (next > last) return last + (next - last) * 0.3;
    return next;
  }

  void _dragStart() {
    _markInteracted();
    _dragging = true;
    _page.stop();
  }

  void _dragBy(double pageDelta) {
    _page.value = _withResistance(_page.value + pageDelta);
  }

  void _dragEnd(double pageVelocity, {required double flingThreshold}) {
    _dragging = false;
    final position = _page.value;
    int target;
    if (pageVelocity.abs() > flingThreshold) {
      target = pageVelocity > 0 ? position.floor() + 1 : position.ceil() - 1;
    } else {
      target = position.round();
    }
    _goTo(target.clamp(0, _entries.length - 1));
  }

  /// Abgebrochene Geste (z. B. Systemgeste): auf die nächste Seite einrasten.
  void _dragCancel() {
    if (!_dragging) return;
    _dragEnd(0, flingThreshold: 1);
  }

  void _goTo(int index) {
    if (_reduceMotion) {
      _page.value = index.toDouble();
      return;
    }
    _page.animateTo(
      index.toDouble(),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _select(int index) {
    _markInteracted();
    if (index != _currentIndex) AppHaptics.selection();
    _goTo(index);
  }

  /// Abstand zur Home-Leiste: Das Sheet blendet die untere Safe Area aus,
  /// deshalb direkt aus der View gelesen.
  double _homeIndicatorInset(BuildContext context) {
    final view = View.maybeOf(context);
    if (view == null) return 0;
    return view.viewPadding.bottom / view.devicePixelRatio;
  }

  @override
  Widget build(BuildContext context) {
    final alternatives = watchMealAlternatives(ref, widget.entry);
    final showMealImages = ref.watch(showMealImagesProvider);
    final bottomGap = _homeIndicatorInset(context) + kMealControlBottomGap;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        _width = width <= 0 ? 1 : width;
        final multiple = alternatives.hasMultiple;
        _entries = multiple ? alternatives.entries : [widget.entry];

        if (multiple && !_positioned) {
          _positioned = true;
          _visibleId = _entries[alternatives.startIndex].id;
          _page.value = alternatives.startIndex.toDouble();
          _scheduleNudge(alternatives.startIndex);
        } else if (multiple && _page.value > _entries.length - 1) {
          // Alternative entfallen: erst nach dem Frame begrenzen, nicht im
          // Build benachrichtigen.
          final last = (_entries.length - 1).toDouble();
          SchedulerBinding.instance.addPostFrameCallback((_) {
            if (mounted && _page.value > last) _page.value = last;
          });
        }

        final controlHeight = multiple
            ? kMealDietPillHeight
            : kMealSingleHintHeight;
        final controlArea = kMealControlTopGap + controlHeight + bottomGap;
        final available = constraints.maxHeight - controlArea;

        MealDetailPage page(CalendarEntry entry) => MealDetailPage(
          key: ValueKey<String>('meal-page-${entry.id}'),
          entry: entry,
          plan: planMealPage(
            context: context,
            entry: entry,
            width: width,
            maxHeight: available,
            showImage: _showImage(entry, showMealImages),
          ),
        );

        final Widget content = multiple
            ? GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (_) => _dragStart(),
                onHorizontalDragUpdate: (details) =>
                    _dragBy(-details.primaryDelta! / _width),
                onHorizontalDragEnd: (details) => _dragEnd(
                  -details.primaryVelocity! / _width,
                  flingThreshold: 350 / _width,
                ),
                onHorizontalDragCancel: _dragCancel,
                child: MealPager(
                  page: _page,
                  children: [for (final entry in _entries) page(entry)],
                ),
              )
            : MealPager(
                page: const AlwaysStoppedAnimation<double>(0),
                children: [page(widget.entry)],
              );

        final Widget control = multiple
            ? MealDietPill(
                kinds: [for (final e in _entries) e.dietKind],
                titles: [for (final e in _entries) e.eventName],
                page: _page,
                onSelect: _select,
                onDragStart: _dragStart,
                onDragUpdate: _dragBy,
                onDragEnd: (velocity) => _dragEnd(velocity, flingThreshold: 6),
                onDragCancel: _dragCancel,
              )
            : const MealSingleOptionHint();

        // Mindesthöhe: Der Inhalt steht oben, die Pille (bzw. der Hinweis)
        // unten mit festem Abstand zur Home-Leiste.
        final minHeight = math.min(widget.minHeight, constraints.maxHeight);
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: controlArea),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(0, available),
                  ),
                  child: content,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomGap,
                height: controlHeight,
                child: Center(child: control),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Höhe des Hinweises, wenn es nur ein Gericht gibt.
const double kMealSingleHintHeight = 40;

/// Hinweis an der Stelle der Pille: Zu dieser Mahlzeit gibt es nur ein
/// Gericht (zum Beispiel keine Fleisch- oder keine vegetarische Alternative).
class MealSingleOptionHint extends StatelessWidget {
  const MealSingleOptionHint({super.key});

  static const String label = 'Nur dieses Gericht, keine Alternative';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: EventBottomModalTypography.contentHorizontal,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.info_outline, size: 18, color: color),
            const SizedBox(width: AppSpacing.s),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _showImage(CalendarEntry entry, bool showMealImages) =>
    showMealImages &&
    ((entry.imageUrls?.isNotEmpty ?? false) ||
        (entry.imagePaths?.isNotEmpty ?? false));

/// Eine Seite des Speiseplans: Foto mit Kennzeichnung oben links, Titel,
/// Uhrzeit und Beschreibung (eingeklappt mit „Mehr anzeigen“).
class MealDetailPage extends ConsumerWidget {
  const MealDetailPage({super.key, required this.entry, required this.plan});

  final CalendarEntry entry;
  final MealPagePlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showImage = _showImage(entry, ref.watch(showMealImagesProvider));
    final description = entry.displayDescription;
    const inset = EventBottomModalTypography.imageHeaderSpacing;
    const horizontal = EventBottomModalTypography.contentHorizontal;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showImage)
          Stack(
            children: [
              BottomModalImages(
                entry: entry,
                layout: BottomModalImagesLayout.single,
                imageOuterBorderRadius: AppRadius.sheet,
                panelHeight: plan.photoHeight,
              ),
              Positioned(
                left: inset + AppSpacing.m,
                top: inset + AppSpacing.m,
                // Platz für die Admin-Schaltfläche oben rechts.
                right: 56,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: MealDietBadge(kind: entry.dietKind),
                ),
              ),
            ],
          )
        else
          // Ohne Foto: Badge unter dem Griff, mindestens so tief wie die
          // Admin-Schaltfläche, damit nichts überlappt.
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMealPageTopWithoutPhoto,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                horizontal,
                kMealBadgeTopWithoutPhoto,
                56,
                0,
              ),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: MealDietBadge(kind: entry.dietKind),
              ),
            ),
          ),
        const SizedBox(height: _kGapAfterTop),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: horizontal),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.eventName,
                style: _titleStyle(context),
                semanticsLabel: entry.eventName,
              ),
              const SizedBox(height: _kGapTitleTime),
              Text(
                calendarEntryTimeRangeText(entry, suffix: ' Uhr'),
                style: _timeStyle(context),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: _kGapTimeDescription),
                BottomModalExpandableTextSection(
                  text: description,
                  bodyStyle: _descriptionStyle(context),
                  maxCollapsedLines: plan.descriptionLines,
                ),
              ],
              const SizedBox(height: _kPageBottom),
            ],
          ),
        ),
      ],
    );
  }
}
