import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:flutter/material.dart';

/// Gezeichnetes Vorzeichen (B, Auflösungszeichen oder Kreuz).
class TuningAccidentalMark extends StatelessWidget {
  const TuningAccidentalMark(this.accidental, {super.key, this.color});

  final TuningAccidental accidental;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(14, 22),
      painter: _AccidentalPainter(
        accidental,
        color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _AccidentalPainter extends CustomPainter {
  const _AccidentalPainter(this.accidental, this.color);

  final TuningAccidental accidental;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    switch (accidental) {
      case TuningAccidental.flat:
        path
          ..moveTo(4, 2)
          ..lineTo(4, 20)
          ..cubicTo(16, 14, 10, 8, 4, 12);
      case TuningAccidental.natural:
        path
          ..moveTo(4, 2)
          ..lineTo(4, 15)
          ..lineTo(10, 13)
          ..moveTo(4, 9)
          ..lineTo(10, 7)
          ..lineTo(10, 20);
      case TuningAccidental.sharp:
        path
          ..moveTo(5, 3)
          ..lineTo(4, 20)
          ..moveTo(10, 2)
          ..lineTo(9, 19)
          ..moveTo(2, 10)
          ..lineTo(12, 7)
          ..moveTo(2, 15)
          ..lineTo(12, 12);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _AccidentalPainter oldDelegate) =>
      oldDelegate.accidental != accidental || oldDelegate.color != color;
}
