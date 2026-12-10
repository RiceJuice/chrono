import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:chronoapp/features/homework/presentation/widgets/swipe_to_delete_row.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

/// Shares the task list's swipe row and native Apple context menu.
class ExamActions extends StatefulWidget {
  const ExamActions({
    super.key,
    required this.title,
    required this.child,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final Widget child;
  final VoidCallback onEdit;
  final Future<bool> Function() onDelete;

  @override
  State<ExamActions> createState() => _ExamActionsState();
}

class _ExamActionsState extends State<ExamActions> {
  MethodChannel? _channel;

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _perform(String? action) async {
    if (!mounted) return;
    if (action == 'edit') widget.onEdit();
    if (action == 'delete') await widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final native = !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS;
    final scheme = Theme.of(context).colorScheme;
    final tile = native
        ? Stack(
            children: [
              widget.child,
              Positioned.fill(
                child: UiKitView(
                  key: ValueKey(widget.title),
                  viewType: 'chrono/homework_context_menu',
                  creationParams: {'title': widget.title, 'examOnly': true},
                  creationParamsCodec: const StandardMessageCodec(),
                  gestureRecognizers: {
                    Factory<LongPressGestureRecognizer>(
                      LongPressGestureRecognizer.new,
                    ),
                  },
                  onPlatformViewCreated: (id) {
                    _channel?.setMethodCallHandler(null);
                    _channel = MethodChannel('chrono/homework_context_menu/$id')
                      ..setMethodCallHandler((call) async {
                        if (call.method == 'action') {
                          await _perform(call.arguments as String?);
                        }
                      });
                  },
                ),
              ),
            ],
          )
        : Semantics(
            customSemanticsActions: {
              const CustomSemanticsAction(label: 'Bearbeiten'): widget.onEdit,
              const CustomSemanticsAction(label: 'Löschen'): () {
                widget.onDelete();
              },
            },
            child: GestureDetector(
              onLongPressStart: (details) async {
                final overlay =
                    Overlay.of(context).context.findRenderObject()!
                        as RenderBox;
                final action = await showMenu<String>(
                  context: context,
                  position: RelativeRect.fromSize(
                    Rect.fromLTWH(
                      details.globalPosition.dx,
                      details.globalPosition.dy,
                      0,
                      0,
                    ),
                    overlay.size,
                  ),
                  items: [
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Bearbeiten'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(
                          Icons.delete_outline,
                          color: scheme.destructive,
                        ),
                        title: Text(
                          'Löschen',
                          style: TextStyle(color: scheme.destructive),
                        ),
                      ),
                    ),
                  ],
                );
                await _perform(action);
              },
              child: widget.child,
            ),
          );
    return SwipeToDeleteRow(onDelete: widget.onDelete, child: tile);
  }
}
