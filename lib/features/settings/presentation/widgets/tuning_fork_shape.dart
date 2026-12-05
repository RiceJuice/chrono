import 'dart:math' as math;
import 'dart:ui';

/// Maße der Stimmgabel in Zeichnungseinheiten.
///
/// Der Ursprung liegt in der Mitte der Gabel, die y-Achse zeigt nach unten.
abstract final class TuningForkShape {
  /// Obere Kante der Zinken.
  static const tipY = -140.0;

  /// Höhe, auf der die Zinken im festen U der Gabel eingespannt sind.
  static const rootY = 4.0;

  /// Unteres Ende des Stiels.
  static const bottomY = 140.0;

  /// Halber Abstand zwischen den Zinken in Ruhe.
  static const halfGap = 23.0;

  /// Dicke eines Zinkens in Schwingungsrichtung.
  static const prongWidth = 26.0;
  static const outerHalfWidth = halfGap + prongWidth;
  static const stemHalfWidth = 11.0;

  /// Länge der frei schwingenden Zinken.
  static const prongLength = rootY - tipY;
  static const height = bottomY - tipY;

  /// Größter Ausschlag einer Zinkenspitze. Er ist weit größer als bei einer
  /// echten Gabel, damit man die Schwingung gut sieht, bleibt aber so weit
  /// unter dem Abstand der Zinken, dass sie sich nie berühren.
  static const maxTipDisplacement = 19.0;

  /// Anzahl der Abschnitte, in die ein Zinken für die Zeichnung zerlegt wird.
  static const segments = 24;

  /// Rundung der Zinkenspitzen.
  static const tipRadius = prongLength / segments;

  /// Abstand der Zinkenmitte zur Mitte der Gabel.
  static const prongCenterX = halfGap + prongWidth / 2;

  /// Umriss der ruhenden Gabel.
  static const bounds = Rect.fromLTRB(
    -outerHalfWidth,
    tipY,
    outerHalfWidth,
    bottomY,
  );
}

const _beta = 1.8751040687119611;
final _sigma =
    (_cosh(_beta) + math.cos(_beta)) / (_sinh(_beta) + math.sin(_beta));
final _tipShape = _rawShape(1);

double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

double _rawShape(double s) {
  final x = _beta * s;
  return _cosh(x) - math.cos(x) - _sigma * (_sinh(x) - math.sin(x));
}

double _rawSlope(double s) {
  final x = _beta * s;
  return _beta * (_sinh(x) + math.sin(x) - _sigma * (_cosh(x) - math.cos(x)));
}

/// Verlauf der Auslenkung entlang eines Zinkens, von 0 an der Wurzel bis 1 an
/// der Spitze. [s] ist die Lage auf dem Zinken von 0 bis 1.
///
/// Der Zinken schwingt wie ein einseitig eingespannter Balken in seiner
/// ersten Biegeschwingung: An der Wurzel steht er fest und gerade, nach oben
/// biegt er sich immer stärker.
double tuningForkProngDeflection(double s) =>
    _rawShape(s.clamp(0.0, 1.0)) / _tipShape;

/// Steigung der Auslenkung nach [s], also wie stark der Zinken an dieser
/// Stelle geneigt ist.
double tuningForkProngSlope(double s) =>
    _rawSlope(s.clamp(0.0, 1.0)) / _tipShape;

/// Ein Punkt der Mittellinie eines Zinkens.
typedef TuningForkProngPoint = ({double lateral, double along, double angle});

/// Mittellinie eines Zinkens, von der Wurzel bis zur Spitze.
///
/// [tipDisplacement] ist die Auslenkung der Spitze, positiv zur anderen Seite
/// der Gabel hin. `lateral` misst die Auslenkung quer, `along` den Weg entlang
/// des Zinkens und `angle` seine Neigung. Der Zinken bleibt beim Biegen genau
/// so lang wie in Ruhe: Wer sich nach der Seite biegt, verliert an Höhe.
List<TuningForkProngPoint> tuningForkProngCenterline(double tipDisplacement) {
  const count = TuningForkShape.segments;
  const step = TuningForkShape.prongLength / count;

  double angleAt(double s) => math.atan(
    tipDisplacement * tuningForkProngSlope(s) / TuningForkShape.prongLength,
  );

  final points = <TuningForkProngPoint>[(lateral: 0, along: 0, angle: 0)];
  var lateral = 0.0;
  var along = 0.0;
  for (var i = 0; i < count; i++) {
    // Die Neigung in der Mitte des Abschnitts bestimmt, wohin er führt.
    final middle = angleAt((i + 0.5) / count);
    lateral += math.sin(middle) * step;
    along += math.cos(middle) * step;
    points.add((
      lateral: lateral,
      along: along,
      angle: angleAt((i + 1) / count),
    ));
  }
  return points;
}

/// Ein Zinken mit seinen beiden Kanten.
class TuningForkProng {
  const TuningForkProng({
    required this.center,
    required this.outer,
    required this.inner,
    required this.leftNormals,
  });

  /// Die Mittellinie von der Wurzel zur Spitze.
  final List<Offset> center;

  /// Die zur Außenseite der Gabel zeigende Kante.
  final List<Offset> outer;

  /// Die zur anderen Zinke zeigende Kante.
  final List<Offset> inner;

  /// Pro Punkt der Mittellinie die Richtung quer zum Zinken nach links.
  final List<Offset> leftNormals;
}

/// Berechnet einen Zinken. [side] ist -1 für den linken und 1 für den
/// rechten. [displacement] ist die Auslenkung der Spitze, positiv zur Mitte
/// der Gabel hin.
TuningForkProng tuningForkProng({
  required int side,
  required double displacement,
}) {
  final sign = side.sign.toDouble();
  const half = TuningForkShape.prongWidth / 2;
  final center = <Offset>[];
  final outer = <Offset>[];
  final inner = <Offset>[];
  final leftNormals = <Offset>[];
  for (final point in tuningForkProngCenterline(displacement)) {
    final middle = Offset(
      sign * (TuningForkShape.prongCenterX - point.lateral),
      TuningForkShape.rootY - point.along,
    );
    final cosine = math.cos(point.angle);
    final sine = math.sin(point.angle);
    // Nach außen zeigt die Quernormale des Zinkens.
    final outward = Offset(sign * cosine, -sine);
    center.add(middle);
    outer.add(middle + outward * half);
    inner.add(middle - outward * half);
    leftNormals.add(Offset(-cosine, sign * sine));
  }
  return TuningForkProng(
    center: center,
    outer: outer,
    inner: inner,
    leftNormals: leftNormals,
  );
}

/// Stelle am rechten Zinken, an der die Gabel angeschlagen wird.
Offset tuningForkStrikePoint(double displacement) {
  final prong = tuningForkProng(side: 1, displacement: displacement);
  return prong.outer[TuningForkShape.segments - 3];
}

/// Umriss der Gabel, bei der die Spitzen der Zinken um [displacement] zur
/// Mitte hin (positiv) oder von ihr weg (negativ) ausgelenkt sind.
Path tuningForkSilhouette(double displacement) {
  const last = TuningForkShape.segments;
  const radius = TuningForkShape.tipRadius / TuningForkShape.prongWidth;
  final left = tuningForkProng(side: -1, displacement: displacement);
  final right = tuningForkProng(side: 1, displacement: displacement);

  // Die Spitze mit gerundeten Ecken, von [from] nach [to].
  void cap(Path path, List<Offset> from, List<Offset> to) {
    final entry = Offset.lerp(from[last], to[last], radius)!;
    final exit = Offset.lerp(to[last], from[last], radius)!;
    path
      ..quadraticBezierTo(from[last].dx, from[last].dy, entry.dx, entry.dy)
      ..lineTo(exit.dx, exit.dy)
      ..quadraticBezierTo(
        to[last].dx,
        to[last].dy,
        to[last - 1].dx,
        to[last - 1].dy,
      );
  }

  const stem = TuningForkShape.stemHalfWidth;
  const outerEdge = TuningForkShape.outerHalfWidth;
  const root = TuningForkShape.rootY;
  const bottom = TuningForkShape.bottomY;

  final path = Path()..moveTo(left.outer[0].dx, left.outer[0].dy);
  // Linke Schulter des U und Stiel nach unten.
  path
    ..cubicTo(-outerEdge, root + 26, -34, root + 42, -17, root + 46)
    ..quadraticBezierTo(-stem, root + 47.5, -stem, root + 54)
    ..lineTo(-stem, bottom - 6)
    ..quadraticBezierTo(-stem, bottom, -stem + 6, bottom)
    ..lineTo(stem - 6, bottom)
    ..quadraticBezierTo(stem, bottom, stem, bottom - 6)
    ..lineTo(stem, root + 54)
    ..quadraticBezierTo(stem, root + 47.5, 17, root + 46)
    ..cubicTo(34, root + 42, outerEdge, root + 26, outerEdge, root);

  // Rechter Zinken: außen hinauf, über die Spitze, innen hinunter.
  for (var i = 1; i < last; i++) {
    path.lineTo(right.outer[i].dx, right.outer[i].dy);
  }
  cap(path, right.outer, right.inner);
  for (var i = last - 2; i >= 0; i--) {
    path.lineTo(right.inner[i].dx, right.inner[i].dy);
  }

  // Das U zwischen den Zinken.
  path.arcToPoint(
    Offset(left.inner[0].dx, left.inner[0].dy),
    radius: const Radius.circular(TuningForkShape.halfGap),
  );

  // Linker Zinken: innen hinauf, über die Spitze, außen hinunter.
  for (var i = 1; i < last; i++) {
    path.lineTo(left.inner[i].dx, left.inner[i].dy);
  }
  cap(path, left.inner, left.outer);
  for (var i = last - 2; i >= 1; i--) {
    path.lineTo(left.outer[i].dx, left.outer[i].dy);
  }
  return path..close();
}

/// Glanzlichter auf der linken Seite der Zinken und des Stiels.
Path tuningForkHighlights(double displacement) {
  const last = TuningForkShape.segments;
  const offset = TuningForkShape.prongWidth / 2 * 0.5;
  final path = Path();
  for (final side in const [-1, 1]) {
    final prong = tuningForkProng(side: side, displacement: displacement);
    for (var i = 2; i <= last - 2; i++) {
      final point = prong.center[i] + prong.leftNormals[i] * offset;
      if (i == 2) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
  }
  const root = TuningForkShape.rootY;
  return path
    ..moveTo(-43, root + 8)
    ..quadraticBezierTo(-43, root + 32, -22, root + 41)
    ..moveTo(-5, root + 60)
    ..lineTo(-5, TuningForkShape.bottomY - 12);
}
