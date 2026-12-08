import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

const List<String> _kWeekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

/// Seitenlabel eines Reisetags, z. B. „Sa 11.07., Tag 1 von 2“.
String scheduleDayPageLabel(DateTime day, int page, int total) {
  final dd = day.day.toString().padLeft(2, '0');
  final mm = day.month.toString().padLeft(2, '0');
  return '${_kWeekdayShort[day.weekday - 1]} $dd.$mm., Tag ${page + 1} von $total';
}

/// Verbindung zwischen dem Tageskarussell im scrollenden Sheet-Inhalt und den
/// Seitenpunkten, die am unteren Rand des Sheets schweben (damit sie auch
/// beim vertikalen Scrollen sichtbar bleiben).
class ScheduleDayCarouselHandle extends ChangeNotifier {
  PageController? _controller;
  List<DateTime> _days = const [];
  bool _disposed = false;

  PageController? get controller => _controller;
  List<DateTime> get days => _days;

  void attach(PageController controller, List<DateTime> days) {
    if (_controller == controller && _days == days) return;
    _controller = controller;
    _days = days;
    _notifyLater();
  }

  void detach(PageController controller) {
    if (_controller != controller) return;
    _controller = null;
    _days = const [];
    _notifyLater();
  }

  void _notifyLater() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Schwebende Punkte am unteren Sheet-Rand; nur bei mehr als einem Tag.
/// Muss ein direktes Kind eines [Stack] sein.
class ScheduleDayCarouselDots extends StatelessWidget {
  const ScheduleDayCarouselDots({super.key, required this.handle});

  final ScheduleDayCarouselHandle handle;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQueryData.fromView(
      View.of(context),
    ).viewPadding.bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: AppSpacing.m + bottomSafe,
      child: ListenableBuilder(
        listenable: handle,
        builder: (context, _) {
          final controller = handle.controller;
          final days = handle.days;
          if (controller == null || days.length < 2) {
            return const SizedBox.shrink();
          }
          return Center(
            child: ChronoPageDots(
              controller: controller,
              itemCount: days.length,
              fallbackPage: controller.initialPage,
              pageLabelBuilder: (page, total) =>
                  scheduleDayPageLabel(days[page], page, total),
            ),
          );
        },
      ),
    );
  }
}
