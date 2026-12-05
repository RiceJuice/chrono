import 'dart:math' as math;

import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_shape.dart';
import 'package:flutter_test/flutter_test.dart';

const _maxDisplacement = TuningForkShape.maxTipDisplacement;
const _last = TuningForkShape.segments;

void main() {
  group('Auslenkung des Zinkens', () {
    test('steht an der Wurzel fest und gerade', () {
      expect(tuningForkProngDeflection(0), closeTo(0, 1e-12));
      expect(tuningForkProngSlope(0), closeTo(0, 1e-12));
    });

    test('erreicht an der Spitze die volle Auslenkung', () {
      expect(tuningForkProngDeflection(1), closeTo(1, 1e-12));
      // Bekannter Wert der ersten Biegeschwingung eines Balkens.
      expect(tuningForkProngSlope(1), closeTo(1.3765, 1e-3));
    });

    test('entspricht der ersten Biegeschwingung eines Balkens', () {
      expect(tuningForkProngDeflection(0.5), closeTo(0.3397, 2e-3));
    });

    test('biegt sich zur Spitze hin immer stärker', () {
      var deflection = 0.0;
      var slope = 0.0;
      for (var i = 1; i <= 50; i++) {
        final s = i / 50;
        expect(tuningForkProngDeflection(s), greaterThan(deflection));
        expect(tuningForkProngSlope(s), greaterThan(slope));
        deflection = tuningForkProngDeflection(s);
        slope = tuningForkProngSlope(s);
      }
    });

    test('begrenzt Werte außerhalb des Zinkens', () {
      expect(tuningForkProngDeflection(-0.5), 0);
      expect(tuningForkProngDeflection(1.5), closeTo(1, 1e-12));
    });
  });

  group('Mittellinie eines Zinkens', () {
    test('ohne Auslenkung ist der Zinken gerade', () {
      final points = tuningForkProngCenterline(0);

      expect(points, hasLength(_last + 1));
      for (var i = 0; i <= _last; i++) {
        expect(points[i].lateral, 0);
        expect(points[i].angle, 0);
        expect(
          points[i].along,
          closeTo(TuningForkShape.prongLength * i / _last, 1e-9),
        );
      }
    });

    test('die Wurzel steht fest', () {
      final first = tuningForkProngCenterline(_maxDisplacement).first;

      expect(first.lateral, 0);
      expect(first.along, 0);
      expect(first.angle, 0);
    });

    test('die Spitze folgt der Auslenkung', () {
      for (final displacement in [4.0, 10.0, _maxDisplacement]) {
        final tip = tuningForkProngCenterline(displacement).last;

        expect(tip.lateral, closeTo(displacement, displacement * 0.03));
      }
    });

    test('der Zinken bleibt beim Biegen genau so lang', () {
      for (final displacement in [-_maxDisplacement, 8.0, _maxDisplacement]) {
        final points = tuningForkProngCenterline(displacement);
        var length = 0.0;
        for (var i = 1; i < points.length; i++) {
          length += math.sqrt(
            math.pow(points[i].lateral - points[i - 1].lateral, 2) +
                math.pow(points[i].along - points[i - 1].along, 2),
          );
        }

        expect(length, closeTo(TuningForkShape.prongLength, 1e-9));
        // Die Spitze sinkt dabei ein wenig, aber nur ein wenig.
        expect(
          points.last.along,
          inExclusiveRange(
            TuningForkShape.prongLength * 0.99,
            TuningForkShape.prongLength,
          ),
        );
      }
    });

    test('nach außen biegt sich der Zinken spiegelbildlich', () {
      final inward = tuningForkProngCenterline(12);
      final outward = tuningForkProngCenterline(-12);

      for (var i = 0; i <= _last; i++) {
        expect(outward[i].lateral, closeTo(-inward[i].lateral, 1e-12));
        expect(outward[i].along, closeTo(inward[i].along, 1e-12));
        expect(outward[i].angle, closeTo(-inward[i].angle, 1e-12));
      }
    });

    test('die Neigung wächst zur Spitze hin', () {
      final points = tuningForkProngCenterline(_maxDisplacement);

      for (var i = 1; i <= _last; i++) {
        expect(points[i].angle, greaterThan(points[i - 1].angle));
      }
      // Auch bei voller Auslenkung bleibt der Zinken flach geneigt.
      expect(points.last.angle, lessThan(0.25));
    });
  });

  group('Zinken', () {
    test('die Kanten liegen eine Zinkendicke auseinander', () {
      for (final side in [-1, 1]) {
        final prong = tuningForkProng(side: side, displacement: 15);

        for (var i = 0; i <= _last; i++) {
          expect(
            (prong.outer[i] - prong.inner[i]).distance,
            closeTo(TuningForkShape.prongWidth, 1e-9),
          );
        }
      }
    });

    test('die Wurzeln stehen in Ruhe wie in Bewegung gleich', () {
      for (final displacement in [-_maxDisplacement, 0.0, _maxDisplacement]) {
        final right = tuningForkProng(side: 1, displacement: displacement);

        expect(
          right.outer.first.dx,
          closeTo(TuningForkShape.outerHalfWidth, 1e-9),
        );
        expect(right.inner.first.dx, closeTo(TuningForkShape.halfGap, 1e-9));
        expect(right.center.first.dy, TuningForkShape.rootY);
      }
    });

    test('linker und rechter Zinken sind Spiegelbilder', () {
      final left = tuningForkProng(side: -1, displacement: 13);
      final right = tuningForkProng(side: 1, displacement: 13);

      for (var i = 0; i <= _last; i++) {
        expect(left.center[i].dx, closeTo(-right.center[i].dx, 1e-9));
        expect(left.center[i].dy, closeTo(right.center[i].dy, 1e-9));
        expect(left.outer[i].dx, closeTo(-right.outer[i].dx, 1e-9));
        expect(left.inner[i].dx, closeTo(-right.inner[i].dx, 1e-9));
      }
    });

    test('bei voller Auslenkung berühren sich die Zinken nicht', () {
      final left = tuningForkProng(side: -1, displacement: _maxDisplacement);
      final right = tuningForkProng(side: 1, displacement: _maxDisplacement);

      var narrowest = double.infinity;
      for (var i = 0; i <= _last; i++) {
        narrowest = math.min(narrowest, right.inner[i].dx - left.inner[i].dx);
      }
      expect(narrowest, greaterThan(3));
    });

    test('die Spitze liegt oben, an der Außenkante des rechten Zinkens', () {
      final point = tuningForkStrikePoint(0);

      expect(point.dx, closeTo(TuningForkShape.outerHalfWidth, 1e-9));
      expect(
        point.dy,
        inExclusiveRange(TuningForkShape.tipY, TuningForkShape.tipY + 40),
      );
    });

    test('die Neigung der Quernormalen zeigt nach links', () {
      final prong = tuningForkProng(side: 1, displacement: 10);

      for (final normal in prong.leftNormals) {
        expect(normal.dx, lessThan(0));
        expect(normal.distance, closeTo(1, 1e-12));
      }
    });
  });

  group('Umriss', () {
    test('die ruhende Gabel füllt die vorgesehene Fläche', () {
      final bounds = tuningForkSilhouette(0).getBounds();

      expect(bounds.left, closeTo(TuningForkShape.bounds.left, 0.01));
      expect(bounds.right, closeTo(TuningForkShape.bounds.right, 0.01));
      expect(bounds.top, closeTo(TuningForkShape.bounds.top, 0.01));
      expect(bounds.bottom, closeTo(TuningForkShape.bounds.bottom, 0.01));
    });

    test('ist ein einziger geschlossener Umriss', () {
      for (final displacement in [-_maxDisplacement, 0.0, _maxDisplacement]) {
        final metrics = tuningForkSilhouette(
          displacement,
        ).computeMetrics().toList();

        expect(metrics, hasLength(1));
        expect(metrics.single.isClosed, isTrue);
      }
    });

    test('bleibt bei jeder Auslenkung symmetrisch zur Mitte', () {
      for (final displacement in [
        -_maxDisplacement,
        -7.0,
        0.0,
        7.0,
        _maxDisplacement,
      ]) {
        final bounds = tuningForkSilhouette(displacement).getBounds();

        expect(bounds.left, closeTo(-bounds.right, 1e-6));
      }
    });

    test('besteht aus Zinken, U und Stiel', () {
      final path = tuningForkSilhouette(0);

      expect(path.contains(const Offset(-36, -100)), isTrue);
      expect(path.contains(const Offset(36, -100)), isTrue);
      expect(path.contains(const Offset(0, 90)), isTrue);
      expect(path.contains(const Offset(0, 40)), isTrue);
      // Zwischen den Zinken und neben dem Stiel ist Luft.
      expect(path.contains(const Offset(0, -100)), isFalse);
      expect(path.contains(const Offset(0, 0)), isFalse);
      expect(path.contains(const Offset(30, 90)), isFalse);
    });

    test('die Spitzen folgen der Auslenkung', () {
      final inward = tuningForkSilhouette(_maxDisplacement);
      final outward = tuningForkSilhouette(-_maxDisplacement);

      // Mitte des rechten Zinkens kurz unter der Spitze.
      const rest = Offset(36, -128);
      expect(inward.contains(rest), isFalse);
      expect(
        inward.contains(rest - const Offset(_maxDisplacement - 2, 0)),
        isTrue,
      );
      expect(
        outward.contains(rest + const Offset(_maxDisplacement - 2, 0)),
        isTrue,
      );
      // Die Zinken ragen nach außen über den ruhenden Umriss hinaus.
      expect(
        outward.getBounds().right,
        greaterThan(TuningForkShape.outerHalfWidth + 12),
      );
      // Nach innen schlagen sie nie über die Mitte.
      expect(inward.contains(const Offset(0, -128)), isFalse);
    });

    test('die Höhe der Gabel bleibt in Bewegung nahezu gleich', () {
      final rest = tuningForkSilhouette(0).getBounds();
      final moving = tuningForkSilhouette(_maxDisplacement).getBounds();

      expect(moving.top, closeTo(rest.top, 2));
      expect(moving.bottom, rest.bottom);
    });

    test('die Glanzlichter liegen im Umriss der Gabel', () {
      for (final displacement in [-_maxDisplacement, 0.0, _maxDisplacement]) {
        final silhouette = tuningForkSilhouette(displacement);
        final highlights = tuningForkHighlights(displacement).getBounds();

        expect(highlights.isEmpty, isFalse);
        expect(
          highlights.left,
          greaterThanOrEqualTo(silhouette.getBounds().left),
        );
        expect(
          highlights.right,
          lessThanOrEqualTo(silhouette.getBounds().right),
        );
        expect(
          highlights.top,
          greaterThanOrEqualTo(silhouette.getBounds().top),
        );
        expect(
          highlights.bottom,
          lessThanOrEqualTo(silhouette.getBounds().bottom),
        );
      }
    });
  });
}
