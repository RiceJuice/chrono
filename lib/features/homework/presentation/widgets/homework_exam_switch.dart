import 'dart:math' as math;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Uses the tuning fork's real UIKit tab bar and its draggable glass lens.
class HomeworkExamSwitch extends StatefulWidget {
  const HomeworkExamSwitch({
    super.key,
    required this.index,
    required this.onChanged,
    this.height = 56,
  });

  final int index;
  final ValueChanged<int> onChanged;

  /// Mindesthöhe; entspricht dem Plus-Button im Kopf des Aufgaben-Tabs.
  final double height;

  @override
  State<HomeworkExamSwitch> createState() => _HomeworkExamSwitchState();
}

class _HomeworkExamSwitchState extends State<HomeworkExamSwitch> {
  MethodChannel? _channel;
  Map<String, Object>? _lastParams;

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Hausaufgaben', 'Prüfungen'];
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context);
    if (!kIsWeb &&
        theme.platform == TargetPlatform.iOS &&
        PlatformVersion.shouldUseNativeGlass) {
      // Allow the native text to grow without running into the adjacent cell.
      return LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = scale.scale(14);
          final labelWidth = constraints.maxWidth / 2 - 12;
          final lines = (fontSize * 7.5 / labelWidth).ceil();
          final params = <String, Object>{
            'labels': labels,
            'spokenLabels': labels,
            'selectedIndex': widget.index,
            'textLabels': true,
            'fillHeight': true,
            'fontSize': fontSize,
            'labelWidth': labelWidth,
            'tint': theme.colorScheme.primary.toARGB32(),
            'isDark': theme.brightness == Brightness.dark,
          };
          if (_channel != null && !mapEquals(_lastParams, params)) {
            _channel!.invokeMethod<void>('update', params);
          }
          _lastParams = params;
          return SizedBox(
            height: math.max(widget.height, fontSize * 1.3 * lines + 20),
            child: UiKitView(
              viewType: 'chrono/tuning_note_bar',
              creationParams: params,
              creationParamsCodec: const StandardMessageCodec(),
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  EagerGestureRecognizer.new,
                ),
              },
              onPlatformViewCreated: (id) {
                _channel = MethodChannel('chrono/tuning_note_bar/$id')
                  ..setMethodCallHandler((call) async {
                    if (mounted &&
                        call.method == 'selected' &&
                        call.arguments is int) {
                      final index = call.arguments as int;
                      if (index >= 0 && index < labels.length) {
                        widget.onChanged(index);
                      }
                    }
                  });
              },
            ),
          );
        },
      );
    }
    if (theme.platform == TargetPlatform.iOS ||
        theme.platform == TargetPlatform.macOS) {
      return CupertinoSlidingSegmentedControl<int>(
        groupValue: widget.index,
        children: {
          for (var i = 0; i < labels.length; i++)
            i: ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.height - 4),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Center(
                  child: Text(labels[i], style: theme.textTheme.labelLarge),
                ),
              ),
            ),
        },
        onValueChanged: (value) {
          if (value != null) widget.onChanged(value);
        },
      );
    }
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() > 80) widget.onChanged(velocity > 0 ? 1 : 0);
      },
      child: SegmentedButton<int>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          textStyle: theme.textTheme.labelMedium,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        // SegmentedButton übernimmt minimumSize nicht; die Beschriftung
        // trägt deshalb die Mindesthöhe und wächst bei großer Schrift mit.
        segments: [
          for (var i = 0; i < labels.length; i++)
            ButtonSegment(
              value: i,
              label: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.height),
                child: Center(widthFactor: 1, child: Text(labels[i])),
              ),
            ),
        ],
        selected: {widget.index},
        onSelectionChanged: (selection) => widget.onChanged(selection.first),
      ),
    );
  }
}
