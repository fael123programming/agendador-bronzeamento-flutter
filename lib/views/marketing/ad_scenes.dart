import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:flutter/material.dart';

/// Cenários ilustrados das artes. Tudo é desenhado em vetor: sai nítido na
/// imagem publicada e não aumenta o tamanho do aplicativo.
class AdScenePainter extends CustomPainter {
  const AdScenePainter(this.style);
  final AdStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (style) {
      case AdStyle.beach:
        _beach(canvas, size);
      case AdStyle.pool:
        _pool(canvas, size);
      case AdStyle.palms:
        _palms(canvas, size);
      case AdStyle.bikiniLine:
        _bikiniLine(canvas, size);
      case AdStyle.mannequin:
        _mannequins(canvas, size);
      case AdStyle.summer:
        _summer(canvas, size);
      case AdStyle.solar ||
          AdStyle.boutique ||
          AdStyle.blackGold ||
          AdStyle.tropical ||
          AdStyle.photoDay:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AdScenePainter oldDelegate) => oldDelegate.style != style;
}

bool _isStory(Size size) => size.height > size.width * 1.2;

// ---------------------------------------------------------------------------
// Cenários
// ---------------------------------------------------------------------------

void _beach(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  final horizon = h * (story ? 0.655 : 0.60);
  final shore = h * (story ? 0.765 : 0.735);
  _gradient(canvas, Rect.fromLTWH(0, 0, w, horizon), const [
    Color(0xFF7FD3E6),
    Color(0xFFCDF0EE),
    Color(0xFFFFF4D9),
  ]);
  _sun(
    canvas,
    Offset(w * 0.915, h * (story ? 0.075 : 0.11)),
    w * 0.085,
    const Color(0xFFFFC93C),
    rays: const Color(0xFFFFDD7A),
  );
  _cloud(
    canvas,
    Offset(w * (story ? 0.30 : 0.10), h * (story ? 0.605 : 0.42)),
    w * 0.13,
  );
  _cloud(
    canvas,
    Offset(w * (story ? 0.70 : 0.90), h * (story ? 0.625 : 0.52)),
    w * 0.13,
  );

  _gradient(canvas, Rect.fromLTWH(0, horizon, w, h - horizon), const [
    Color(0xFF1593AE),
    Color(0xFF35BCC9),
    Color(0xFF7FDCD9),
  ]);
  for (final (x, y, length) in const [
    (0.12, 0.22, 0.16),
    (0.44, 0.38, 0.12),
    (0.78, 0.26, 0.15),
    (0.60, 0.62, 0.18),
    (0.24, 0.66, 0.12),
  ]) {
    final from = Offset(w * x, horizon + (shore - horizon) * y);
    canvas.drawLine(
      from,
      from + Offset(w * length, 0),
      _line(Colors.white.withValues(alpha: 0.55), 1.6),
    );
  }
  if (story) _sailboat(canvas, Offset(w * 0.52, horizon + 3), w * 0.075);

  // Espuma e areia.
  Path sand(double lift) => Path()
    ..moveTo(0, shore - lift)
    ..cubicTo(
      w * 0.22,
      shore - 16 - lift,
      w * 0.36,
      shore + 12 - lift,
      w * 0.56,
      shore - 2 - lift,
    )
    ..cubicTo(
      w * 0.74,
      shore - 14 - lift,
      w * 0.88,
      shore + 6 - lift,
      w,
      shore - 10 - lift,
    )
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(sand(9), _fill(Colors.white.withValues(alpha: 0.85)));
  canvas.drawPath(sand(3), _fill(const Color(0xFFE3BE83)));
  canvas.drawPath(sand(-3), _fill(const Color(0xFFF4D7A1)));
  _speckles(canvas, Rect.fromLTRB(0, shore + 8, w, h), const Color(0xFFD9B274));

  final ground = h * (story ? 0.835 : 0.835);
  _palm(
    canvas,
    base: Offset(w * 0.045, ground + 8),
    crown: Offset(w * (story ? 0.16 : 0.10), h * (story ? 0.695 : 0.615)),
    size: w * (story ? 0.25 : 0.155),
    trunk: const Color(0xFF9A6236),
    leaf: const Color(0xFF1F8A5B),
    backLeaf: const Color(0xFF166B47),
  );
  _umbrella(
    canvas,
    Offset(w * 0.80, h * (story ? 0.70 : 0.635)),
    w * (story ? 0.165 : 0.125),
    tilt: 0.16,
    a: const Color(0xFFF2643D),
    b: const Color(0xFFFFF6E4),
    pole: const Color(0xFF8A5A33),
  );
  _lounger(
    canvas,
    Offset(w * 0.46, ground),
    w * (story ? 0.30 : 0.25),
    cushion: const Color(0xFFFFF6E4),
    stripe: const Color(0xFFF2A33A),
    frame: const Color(0xFF8A5A33),
  );
}

void _pool(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  final edge = h * (story ? 0.80 : 0.785);
  _gradient(canvas, Rect.fromLTWH(0, 0, w, edge), const [
    Color(0xFF0A86A6),
    Color(0xFF0B93B0),
    Color(0xFF17A9C0),
  ]);
  // Reflexos de luz na água.
  final light = _line(Colors.white.withValues(alpha: 0.17), 2.2);
  const cell = 46.0;
  for (var row = 0; row * 30 < edge + 30; row++) {
    for (var x = row.isEven ? -cell : -cell / 2; x < w + cell; x += cell) {
      final y = row * 30.0 + 6 * math.sin(x * 0.05 + row * 1.7);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + cell * 0.25, y + 13, x + cell * 0.5, y + 4)
          ..quadraticBezierTo(x + cell * 0.72, y - 5, x + cell * 0.95, y + 6),
        light,
      );
    }
  }

  // Borda de azulejos e deck.
  canvas.drawRect(
    Rect.fromLTRB(0, edge - 9, w, edge),
    _fill(const Color(0xFF07627C).withValues(alpha: 0.45)),
  );
  const tile = 24.0;
  for (var i = 0; i * tile < w; i++) {
    canvas.drawRect(
      Rect.fromLTWH(i * tile, edge, tile, 15),
      _fill(i.isEven ? const Color(0xFFF7FBFA) : const Color(0xFFBFE6EA)),
    );
  }
  canvas.drawRect(
    Rect.fromLTRB(0, edge + 15, w, h),
    _fill(const Color(0xFFDDA876)),
  );
  for (var y = edge + 15; y < h; y += 15) {
    canvas.drawLine(
      Offset(0, y),
      Offset(w, y),
      _line(const Color(0xFFB67F4E).withValues(alpha: 0.7), 1.6),
    );
  }

  // Escada saindo da água.
  final ladder = Offset(w * 0.12, edge);
  final step = story ? 11.0 : 8.0;
  for (var i = 1; i <= 3; i++) {
    canvas.drawLine(
      ladder + Offset(0, -i * step - 6),
      ladder + Offset(w * 0.10, -i * step - 6),
      _line(Colors.white.withValues(alpha: 0.65), 4),
    );
  }
  for (final dx in [0.0, w * 0.10]) {
    canvas.drawLine(
      ladder + Offset(dx, -step * 4 - 4),
      ladder + Offset(dx, 20),
      _line(const Color(0xFFF1F6F7), 5),
    );
  }

  _floatRing(
    canvas,
    Offset(w * (story ? 0.74 : 0.86), h * (story ? 0.70 : 0.655)),
    w * (story ? 0.135 : 0.085),
    const Color(0xFFFF6F61),
    const Color(0xFFFFF8EC),
  );
  _beachBall(
    canvas,
    Offset(w * (story ? 0.41 : 0.385), h * (story ? 0.725 : 0.705)),
    w * (story ? 0.066 : 0.042),
  );
  _floatRing(
    canvas,
    Offset(w * 0.015, h * (story ? 0.105 : 0.14)),
    w * (story ? 0.15 : 0.11),
    const Color(0xFFFFD23F),
    const Color(0xFFFFF8EC),
  );
  // Folhagem no canto, como se a piscina ficasse num jardim.
  for (final (angle, reach) in const [
    (1.75, 0.30),
    (2.15, 0.36),
    (2.60, 0.34),
    (3.00, 0.28),
  ]) {
    _frond(
      canvas,
      Offset(w * 1.03, -h * 0.015),
      angle,
      w * reach,
      const Color(0xFF14704C),
      droop: 0,
    );
  }
}

void _palms(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  final horizon = h * (story ? 0.755 : 0.72);
  _gradient(
    canvas,
    Rect.fromLTWH(0, 0, w, horizon),
    const [
      Color(0xFF35124A),
      Color(0xFF7A1F5C),
      Color(0xFFD8434E),
      Color(0xFFFFA24A),
    ],
    const [0.0, 0.42, 0.76, 1.0],
  );

  // Sol listrado encostando no mar.
  final center = Offset(w * 0.5, horizon - w * (story ? 0.10 : 0.03));
  final radius = w * (story ? 0.255 : 0.20);
  canvas.save();
  canvas.clipRect(Rect.fromLTRB(0, 0, w, horizon));
  canvas.drawCircle(
    center,
    radius * 1.28,
    _fill(const Color(0xFFFFC76B).withValues(alpha: 0.22)),
  );
  canvas.clipPath(
    Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()
        ..addRect(Rect.fromLTWH(0, center.dy - radius * 0.02, w, radius * 0.05))
        ..addRect(
          Rect.fromLTWH(0, center.dy + radius * 0.17, w, radius * 0.07),
        ),
    ),
  );
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFE58A), Color(0xFFFF9B45)],
      ).createShader(Rect.fromCircle(center: center, radius: radius)),
  );
  canvas.restore();

  _gradient(canvas, Rect.fromLTWH(0, horizon, w, h - horizon), const [
    Color(0xFF9C2F57),
    Color(0xFF431647),
    Color(0xFF260C30),
  ]);
  for (var i = 0; i < 6; i++) {
    final half = w * (0.20 - i * 0.024);
    final y = horizon + 6 + i * (story ? 8.5 : 6);
    canvas.drawLine(
      Offset(w * 0.5 - half + (i.isOdd ? 9 : 0), y),
      Offset(w * 0.5 + half - (i.isEven ? 7 : 0), y),
      _line(const Color(0xFFFFC36B).withValues(alpha: 0.75 - i * 0.09), 2.6),
    );
  }

  const dark = Color(0xFF1C0824);
  canvas.drawPath(
    Path()
      ..moveTo(0, h * 0.86)
      ..quadraticBezierTo(w * 0.20, h * 0.80, w * 0.42, h * 0.885)
      ..quadraticBezierTo(w * 0.72, h * 0.93, w, h * 0.835)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close(),
    _fill(dark),
  );
  for (final (base, crown, reach) in [
    (
      0.10,
      Offset(story ? 0.18 : 0.13, story ? 0.685 : 0.575),
      story ? 0.25 : 0.165,
    ),
    (0.05, Offset(0.045, story ? 0.745 : 0.655), story ? 0.19 : 0.13),
    (
      0.93,
      Offset(story ? 0.845 : 0.89, story ? 0.695 : 0.585),
      story ? 0.245 : 0.165,
    ),
  ]) {
    _palm(
      canvas,
      base: Offset(w * base, h * 0.87),
      crown: Offset(w * crown.dx, h * crown.dy),
      size: w * reach,
      trunk: dark,
      leaf: dark,
      backLeaf: dark,
    );
  }
  for (final (x, y, s) in const [
    (0.46, 0.0, 8.0),
    (0.53, -0.035, 6.5),
    (0.58, 0.01, 6.0),
  ]) {
    _bird(
      canvas,
      center + Offset(w * (x - 0.5), radius * (y * 6 - 0.45)),
      s * (story ? 1 : 0.8),
      dark,
    );
  }
}

void _bikiniLine(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  _gradient(canvas, Offset.zero & size, const [
    Color(0xFFFFF3E4),
    Color(0xFFFFE6D0),
    Color(0xFFFFD3B6),
  ]);
  _sun(
    canvas,
    Offset(w * 0.5, h * (story ? 0.215 : 0.24)),
    w * (story ? 0.22 : 0.17),
    const Color(0xFFFFDC9B),
    rays: const Color(0xFFFFE6B8),
  );
  // Folhagem clara nos cantos de baixo.
  for (final (left, angle, reach) in const [
    (true, -1.35, 0.42),
    (true, -0.85, 0.46),
    (true, -0.40, 0.40),
    (false, -1.80, 0.42),
    (false, -2.30, 0.46),
    (false, -2.75, 0.40),
  ]) {
    _frond(
      canvas,
      Offset(left ? -w * 0.02 : w * 1.02, h * (story ? 0.965 : 1.0)),
      angle,
      w * reach * (story ? 1 : 0.62),
      const Color(0xFFF6BE98),
      droop: 0.05,
    );
  }

  final y = h * (story ? 0.112 : 0.135);
  final sag = story ? 20.0 : 10.0;
  Offset rope(double t) => Offset(w * t, y + sag * 4 * t * (1 - t));
  canvas.drawPath(
    Path()
      ..moveTo(0, y)
      ..quadraticBezierTo(w * 0.5, y + sag * 2, w, y),
    _line(const Color(0xFF9A6236), 2.2),
  );
  final unit = w * (story ? 0.255 : 0.175);
  for (final (t, model) in [
    (story ? 0.185 : 0.17, _BikiniModel.triangle),
    (0.5, _BikiniModel.bandeau),
    (story ? 0.815 : 0.83, _BikiniModel.highWaist),
  ]) {
    _hangingBikini(canvas, rope(t), unit, model, rope);
  }
}

void _mannequins(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  _gradient(canvas, Offset.zero & size, const [
    Color(0xFFFBEBDA),
    Color(0xFFF6DCC2),
    Color(0xFFF0CBA8),
  ]);
  void arch(double x, double top, double width, Color color) =>
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(w * (x - width / 2), h * top, w * (x + width / 2), h),
          topLeft: Radius.circular(w * width / 2),
          topRight: Radius.circular(w * width / 2),
        ),
        _fill(color),
      );
  final floor = h * (story ? 0.875 : 0.80);
  if (story) {
    arch(0.5, 0.555, 0.44, const Color(0xFFE59F78));
    arch(0.5, 0.572, 0.38, const Color(0xFFF7D9BD));
    arch(0.155, 0.625, 0.29, const Color(0xFFEDB48D));
    arch(0.845, 0.625, 0.29, const Color(0xFFEDB48D));
  } else {
    arch(0.815, 0.135, 0.36, const Color(0xFFE59F78));
    arch(0.815, 0.162, 0.306, const Color(0xFFF7D9BD));
  }
  canvas.drawRect(
    Rect.fromLTRB(0, floor, w, h),
    _fill(const Color(0xFFC98457)),
  );
  if (story) {
    _frond(
      canvas,
      Offset(w * 0.02, floor + 4),
      -1.15,
      w * 0.24,
      const Color(0xFF6D8B5A),
      droop: 0.1,
    );
    _mannequin(
      canvas,
      Offset(w * 0.5, h * 0.592),
      h * 0.262,
      _BikiniModel.triangle,
    );
    _mannequin(
      canvas,
      Offset(w * 0.165, h * 0.655),
      h * 0.205,
      _BikiniModel.bandeau,
    );
    _mannequin(
      canvas,
      Offset(w * 0.835, h * 0.655),
      h * 0.205,
      _BikiniModel.highWaist,
    );
  } else {
    _mannequin(
      canvas,
      Offset(w * 0.815, h * 0.205),
      h * 0.545,
      _BikiniModel.triangle,
    );
  }
}

void _summer(Canvas canvas, Size size) {
  final w = size.width, h = size.height, story = _isStory(size);
  _gradient(canvas, Offset.zero & size, const [
    Color(0xFFF8DFAF),
    Color(0xFFF3D29A),
  ]);
  _speckles(canvas, Offset.zero & size, const Color(0xFFDDB173));
  // Marcas do vento na areia.
  for (var i = 0; i < 9; i++) {
    final y = h * (0.06 + i * 0.12);
    canvas.drawPath(
      Path()
        ..moveTo(-10, y)
        ..cubicTo(w * 0.3, y - 16, w * 0.6, y + 18, w + 10, y - 6),
      _line(const Color(0xFFE3BC7F).withValues(alpha: 0.55), 2),
    );
  }

  final k = story ? 1.0 : 0.72;
  for (final angle in const [0.10, 0.50, 0.92, 1.35]) {
    _frond(
      canvas,
      Offset(-w * 0.03, -h * 0.01),
      angle,
      w * 0.36 * k,
      const Color(0xFF2E8B57),
      droop: 0,
    );
  }
  _strawHat(
    canvas,
    Offset(w * 0.93, h * (story ? 0.085 : 0.10)),
    w * 0.175 * k,
  );
  if (story) {
    _flipFlops(canvas, Offset(w * 0.135, h * 0.762), w * 0.185);
    _sunglasses(canvas, Offset(w * 0.405, h * 0.782), w * 0.20);
    _lotion(canvas, Offset(w * 0.645, h * 0.762), w * 0.105);
    _coconut(canvas, Offset(w * 0.865, h * 0.768), w * 0.092);
  } else {
    _flipFlops(canvas, Offset(w * 0.055, h * 0.685), w * 0.088);
    _coconut(canvas, Offset(w * 0.948, h * 0.715), w * 0.042);
  }
  _starfish(
    canvas,
    Offset(w * (story ? 0.055 : 0.045), h * (story ? 0.655 : 0.46)),
    w * 0.052 * (story ? 1 : 0.8),
    0.3,
  );
  _starfish(
    canvas,
    Offset(w * (story ? 0.955 : 0.965), h * (story ? 0.215 : 0.40)),
    w * 0.042 * (story ? 1 : 0.8),
    -0.4,
  );
}

// ---------------------------------------------------------------------------
// Elementos
// ---------------------------------------------------------------------------

Paint _fill(Color color) => Paint()..color = color;

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _gradient(
  Canvas canvas,
  Rect rect,
  List<Color> colors, [
  List<double>? stops,
]) => canvas.drawRect(
  rect,
  Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
      stops: stops,
    ).createShader(rect),
);

void _sun(
  Canvas canvas,
  Offset center,
  double radius,
  Color color, {
  required Color rays,
}) {
  for (var i = 0; i < 16; i++) {
    final direction = Offset.fromDirection(i * math.pi / 8);
    final side = Offset(-direction.dy, direction.dx) * (radius * 0.10);
    final from = center + direction * (radius * 1.16);
    final to = center + direction * (radius * (i.isEven ? 1.62 : 1.42));
    canvas.drawPath(
      Path()..addPolygon([from + side, to, from - side], true),
      _fill(rays),
    );
  }
  canvas.drawCircle(center, radius, _fill(color));
}

void _cloud(Canvas canvas, Offset at, double width) {
  final paint = _fill(Colors.white.withValues(alpha: 0.75));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: at, width: width, height: width * 0.24),
      Radius.circular(width * 0.12),
    ),
    paint,
  );
  canvas.drawCircle(
    at + Offset(-width * 0.14, -width * 0.09),
    width * 0.16,
    paint,
  );
  canvas.drawCircle(
    at + Offset(width * 0.10, -width * 0.13),
    width * 0.20,
    paint,
  );
}

void _bird(Canvas canvas, Offset at, double size, Color color) =>
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - size, at.dy - size * 0.35)
        ..quadraticBezierTo(
          at.dx - size * 0.4,
          at.dy - size * 0.6,
          at.dx,
          at.dy,
        )
        ..quadraticBezierTo(
          at.dx + size * 0.4,
          at.dy - size * 0.6,
          at.dx + size,
          at.dy - size * 0.35,
        ),
      _line(color, 1.8),
    );

void _sailboat(Canvas canvas, Offset at, double size) {
  canvas.drawPath(
    Path()..addPolygon([
      at + Offset(-size * 0.06, -size * 1.15),
      at + Offset(-size * 0.06, -size * 0.18),
      at + Offset(-size * 0.62, -size * 0.18),
    ], true),
    _fill(Colors.white),
  );
  canvas.drawPath(
    Path()..addPolygon([
      at + Offset(size * 0.05, -size * 0.95),
      at + Offset(size * 0.05, -size * 0.18),
      at + Offset(size * 0.50, -size * 0.18),
    ], true),
    _fill(const Color(0xFFFFB347)),
  );
  canvas.drawPath(
    Path()
      ..moveTo(at.dx - size * 0.62, at.dy - size * 0.10)
      ..lineTo(at.dx + size * 0.60, at.dy - size * 0.10)
      ..quadraticBezierTo(
        at.dx + size * 0.40,
        at.dy + size * 0.16,
        at.dx,
        at.dy + size * 0.16,
      )
      ..quadraticBezierTo(
        at.dx - size * 0.42,
        at.dy + size * 0.16,
        at.dx - size * 0.62,
        at.dy - size * 0.10,
      )
      ..close(),
    _fill(const Color(0xFF8C3B1E)),
  );
}

/// Pontinhos de areia, sempre nas mesmas posições.
void _speckles(Canvas canvas, Rect area, Color color) {
  final random = math.Random(7);
  final paint = _fill(color.withValues(alpha: 0.55));
  for (var i = 0; i < area.width * area.height / 700; i++) {
    canvas.drawCircle(
      area.topLeft +
          Offset(
            random.nextDouble() * area.width,
            random.nextDouble() * area.height,
          ),
      0.6 + random.nextDouble() * 0.8,
      paint,
    );
  }
}

/// Folha de coqueiro que nasce em [from] e aponta para [angle].
void _frond(
  Canvas canvas,
  Offset from,
  double angle,
  double length,
  Color color, {
  double droop = 0.42,
}) {
  final direction = Offset.fromDirection(angle);
  final control =
      from + direction * (length * 0.55) - Offset(0, length * droop * 0.35);
  final tip = from + direction * length + Offset(0, length * droop);
  Offset at(double t) =>
      from * ((1 - t) * (1 - t)) + control * (2 * t * (1 - t)) + tip * (t * t);
  Offset tangent(double t) =>
      (control - from) * (2 * (1 - t)) + (tip - control) * (2 * t);

  final leaflets = Path();
  const count = 17;
  for (var i = 0; i <= count; i++) {
    final t = 0.10 + 0.90 * i / count;
    final base = at(t);
    final size = length * 0.34 * math.sin(math.pi * (0.20 + 0.70 * t));
    for (final side in const [-1, 1]) {
      var heading =
          Offset.fromDirection(
            tangent(t).direction + side * (1.10 - 0.62 * t),
          ) +
          Offset(0, droop * 0.9);
      heading /= heading.distance;
      final end = base + heading * size;
      final belly = Offset(-heading.dy, heading.dx) * (size * 0.15);
      final middle = Offset.lerp(base, end, 0.45)!;
      leaflets
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(
          middle.dx + belly.dx,
          middle.dy + belly.dy,
          end.dx,
          end.dy,
        )
        ..quadraticBezierTo(
          middle.dx - belly.dx,
          middle.dy - belly.dy,
          base.dx,
          base.dy,
        )
        ..close();
    }
  }
  canvas.drawPath(leaflets, _fill(color));
  canvas.drawPath(
    Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(control.dx, control.dy, tip.dx, tip.dy),
    _line(color, length * 0.026),
  );
}

void _palm(
  Canvas canvas, {
  required Offset base,
  required Offset crown,
  required double size,
  required Color trunk,
  required Color leaf,
  required Color backLeaf,
}) {
  for (final degrees in const [-158, -118, -72, -28]) {
    _frond(canvas, crown, degrees * math.pi / 180, size * 0.92, backLeaf);
  }
  final control = Offset(
    crown.dx + (base.dx - crown.dx) * 0.15,
    crown.dy + (base.dy - crown.dy) * 0.55,
  );
  Offset at(double t) =>
      base * ((1 - t) * (1 - t)) +
      control * (2 * t * (1 - t)) +
      crown * (t * t);
  final left = <Offset>[], right = <Offset>[];
  for (var i = 0; i <= 14; i++) {
    final t = i / 14;
    final half = size * (0.062 - 0.030 * t);
    left.add(at(t) - Offset(half, 0));
    right.add(at(t) + Offset(half, 0));
  }
  canvas.drawPath(
    Path()..addPolygon([...left, ...right.reversed], true),
    _fill(trunk),
  );
  if (trunk != leaf) {
    for (var i = 1; i < 14; i++) {
      canvas.drawLine(
        left[i] + const Offset(1, 0),
        right[i] - const Offset(1, 1.5),
        _line(Colors.black.withValues(alpha: 0.16), 1.2),
      );
    }
  }
  for (final offset in const [
    Offset(-0.06, 0.055),
    Offset(0.06, 0.06),
    Offset(0, 0.09),
  ]) {
    canvas.drawCircle(
      crown + offset * size,
      size * 0.055,
      _fill(trunk == leaf ? trunk : const Color(0xFF6B3F1D)),
    );
  }
  for (final degrees in const [-184, -138, -95, -48, -2]) {
    _frond(canvas, crown, degrees * math.pi / 180, size, leaf);
  }
}

/// Guarda-sol visto de lado. [top] é a ponta da cobertura.
void _umbrella(
  Canvas canvas,
  Offset top,
  double radius, {
  required double tilt,
  required Color a,
  required Color b,
  required Color pole,
}) {
  canvas.save();
  canvas.translate(top.dx, top.dy);
  canvas.rotate(tilt);
  final height = radius * 0.78;
  canvas.drawLine(
    Offset(0, -radius * 0.08),
    Offset(0, radius * 2.05),
    _line(pole, radius * 0.07),
  );
  final dome = Rect.fromCenter(
    center: Offset(0, height),
    width: radius * 2,
    height: height * 2,
  );
  final outline = Path()
    ..moveTo(-radius, height)
    ..arcTo(dome, math.pi, math.pi, false);
  // Barra ondulada.
  const scallops = 5;
  for (var i = 0; i < scallops; i++) {
    final step = radius * 2 / scallops;
    final x = radius - i * step;
    outline.quadraticBezierTo(
      x - step / 2,
      height + radius * 0.14,
      x - step,
      height,
    );
  }
  outline.close();
  canvas.clipPath(outline);
  final body = Rect.fromLTRB(-radius, 0, radius, height * 1.3);
  canvas.drawRect(body, _fill(a));
  for (final (width, color) in [(0.62, b), (0.22, a)]) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, height * 1.12),
        width: radius * 2 * width,
        height: height * 2.24,
      ),
      _fill(color),
    );
  }
  canvas.restore();
}

/// Espreguiçadeira de perfil, apoiada no chão em [foot].
void _lounger(
  Canvas canvas,
  Offset foot,
  double length, {
  required Color cushion,
  required Color stripe,
  required Color frame,
}) {
  final seat = foot + Offset(0, -length * 0.20);
  final hinge = seat + Offset(length * 0.62, 0);
  final head = seat + Offset(length * 0.97, -length * 0.30);
  canvas.drawOval(
    Rect.fromCenter(
      center: foot + Offset(length * 0.45, 1),
      width: length * 1.05,
      height: length * 0.10,
    ),
    _fill(Colors.black.withValues(alpha: 0.12)),
  );
  final legs = _line(frame, length * 0.045);
  for (final (x, lean) in const [(0.10, -0.03), (0.55, 0.03), (0.72, 0.04)]) {
    canvas.drawLine(
      seat + Offset(length * x, 0),
      foot + Offset(length * (x + lean), 0),
      legs,
    );
  }
  canvas.drawLine(
    Offset.lerp(hinge, head, 0.62)!,
    foot + Offset(length * 0.76, 0),
    legs,
  );
  final mat = Path()
    ..moveTo(seat.dx, seat.dy)
    ..lineTo(hinge.dx, hinge.dy)
    ..lineTo(head.dx, head.dy);
  canvas.drawPath(
    mat.shift(Offset(0, length * 0.035)),
    _line(frame, length * 0.06),
  );
  canvas.drawPath(
    mat.shift(Offset(0, -length * 0.025)),
    _line(cushion, length * 0.10),
  );
  final band = _line(stripe, length * 0.035)..strokeCap = StrokeCap.butt;
  for (final t in const [0.14, 0.34, 0.54, 0.74]) {
    final at = Offset.lerp(seat, hinge, t)! + Offset(0, -length * 0.025);
    canvas.drawLine(
      at - Offset(0, length * 0.05),
      at + Offset(0, length * 0.05),
      band,
    );
  }
}

void _floatRing(Canvas canvas, Offset center, double radius, Color a, Color b) {
  final thickness = radius * 0.62;
  final middle = Rect.fromCircle(
    center: center,
    radius: radius - thickness / 2,
  );
  canvas.drawCircle(
    center + Offset(radius * 0.10, radius * 0.16),
    radius - thickness / 2,
    _line(const Color(0xFF064457).withValues(alpha: 0.30), thickness),
  );
  for (var i = 0; i < 8; i++) {
    canvas.drawArc(
      middle,
      i * math.pi / 4 + 0.2,
      math.pi / 4 + 0.01,
      false,
      _line(i.isEven ? a : b, thickness)..strokeCap = StrokeCap.butt,
    );
  }
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: radius - thickness * 0.30),
    -2.7,
    1.0,
    false,
    _line(Colors.white.withValues(alpha: 0.55), thickness * 0.13),
  );
}

void _beachBall(Canvas canvas, Offset center, double radius) {
  canvas.drawCircle(
    center + Offset(radius * 0.18, radius * 0.24),
    radius,
    _fill(const Color(0xFF064457).withValues(alpha: 0.30)),
  );
  const colors = [
    Color(0xFFFFF8EC),
    Color(0xFFFF6F61),
    Color(0xFFFFF8EC),
    Color(0xFFFFD23F),
    Color(0xFFFFF8EC),
    Color(0xFF2E8B57),
  ];
  for (var i = 0; i < 6; i++) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      i * math.pi / 3 - 0.4,
      math.pi / 3 + 0.02,
      true,
      _fill(colors[i]),
    );
  }
  canvas.drawCircle(center, radius * 0.20, _fill(Colors.white));
}

// ---------------------------------------------------------------------------
// Biquínis: só as peças, no varal ou num manequim de costura
// ---------------------------------------------------------------------------

enum _BikiniModel {
  triangle(Color(0xFFE4573D), Color(0xFFFFE3B0)),
  bandeau(Color(0xFF12909B), Color(0xFFD9F5F0)),
  highWaist(Color(0xFFF0A02E), Color(0xFFFFF3D6));

  const _BikiniModel(this.color, this.detail);
  final Color color;
  final Color detail;
}

/// Parte de cima, com a base das taças centrada na origem e largura [w].
Path _bikiniTop(_BikiniModel model, double w) {
  if (model == _BikiniModel.bandeau) {
    return Path()
      ..moveTo(-w * 0.50, -w * 0.25)
      ..quadraticBezierTo(-w * 0.25, -w * 0.33, 0, -w * 0.22)
      ..quadraticBezierTo(w * 0.25, -w * 0.33, w * 0.50, -w * 0.25)
      ..lineTo(w * 0.50, -w * 0.02)
      ..quadraticBezierTo(w * 0.25, w * 0.06, 0, -w * 0.05)
      ..quadraticBezierTo(-w * 0.25, w * 0.06, -w * 0.50, -w * 0.02)
      ..close();
  }
  final cups = Path();
  for (final side in const [-1.0, 1.0]) {
    cups
      ..moveTo(side * w * 0.03, 0)
      ..quadraticBezierTo(
        side * w * 0.10,
        -w * 0.24,
        side * w * 0.25,
        -w * 0.38,
      )
      ..quadraticBezierTo(side * w * 0.42, -w * 0.22, side * w * 0.48, 0)
      ..quadraticBezierTo(side * w * 0.25, w * 0.06, side * w * 0.03, 0)
      ..close();
  }
  return cups;
}

/// Parte de baixo, com o meio da cintura na origem e largura [w].
Path _bikiniBottom(_BikiniModel model, double w) {
  final rise = model == _BikiniModel.highWaist ? w * 0.22 : 0.0;
  final side = model == _BikiniModel.triangle ? w * 0.07 : w * 0.15;
  return Path()
    ..moveTo(-w * 0.50 + rise * 0.25, -rise)
    ..quadraticBezierTo(0, -rise + w * 0.06, w * 0.50 - rise * 0.25, -rise)
    ..lineTo(w * 0.50, side)
    ..quadraticBezierTo(w * 0.22, w * 0.20, w * 0.11, w * 0.46)
    ..quadraticBezierTo(0, w * 0.50, -w * 0.11, w * 0.46)
    ..quadraticBezierTo(-w * 0.22, w * 0.20, -w * 0.50, side)
    ..close();
}

/// Preenche a peça com a estampa do modelo.
void _fabric(Canvas canvas, Path piece, _BikiniModel model, double w) {
  canvas.save();
  canvas.clipPath(piece);
  final area = piece.getBounds();
  canvas.drawRect(area, _fill(model.color));
  final detail = _fill(model.detail);
  switch (model) {
    case _BikiniModel.triangle:
      final step = w * 0.115;
      for (var row = 0; row * step < area.height + step; row++) {
        for (
          var x = area.left + (row.isEven ? 0 : step / 2);
          x < area.right + step;
          x += step
        ) {
          canvas.drawCircle(
            Offset(x, area.top + row * step),
            w * 0.021,
            detail,
          );
        }
      }
    case _BikiniModel.bandeau:
      for (var x = area.left; x < area.right; x += w * 0.13) {
        canvas.drawRect(
          Rect.fromLTWH(x, area.top, w * 0.045, area.height),
          detail,
        );
      }
    case _BikiniModel.highWaist:
      for (var y = area.top + w * 0.06; y < area.bottom; y += w * 0.12) {
        canvas.drawPath(
          Path()
            ..moveTo(area.left, y)
            ..cubicTo(
              area.left + area.width * 0.3,
              y - w * 0.07,
              area.left + area.width * 0.6,
              y + w * 0.07,
              area.right,
              y,
            ),
          _line(model.detail, w * 0.024),
        );
      }
  }
  canvas.restore();
  canvas.drawPath(
    piece,
    _line(Color.lerp(model.color, Colors.black, 0.18)!, w * 0.018),
  );
}

void _bow(Canvas canvas, Offset at, double size, Color color) {
  final paint = _line(color, size * 0.20);
  for (final side in const [-1.0, 1.0]) {
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy)
        ..quadraticBezierTo(
          at.dx + side * size,
          at.dy - size * 0.75,
          at.dx + side * size * 0.95,
          at.dy,
        )
        ..quadraticBezierTo(
          at.dx + side * size * 0.6,
          at.dy + size * 0.3,
          at.dx,
          at.dy,
        ),
      paint,
    );
    canvas.drawLine(at, at + Offset(side * size * 0.45, size * 1.05), paint);
  }
}

/// Conjunto pendurado: a parte de cima e, logo abaixo, a de baixo.
void _hangingBikini(
  Canvas canvas,
  Offset middle,
  double w,
  _BikiniModel model,
  Offset Function(double t) rope,
) {
  final cord = _line(Color.lerp(model.color, Colors.black, 0.12)!, w * 0.030);
  final bandeau = model == _BikiniModel.bandeau;
  final top = middle + Offset(0, w * (bandeau ? 0.44 : 0.58));
  final reach = bandeau ? 0.44 : 0.25;
  final bottom =
      top + Offset(0, w * (model == _BikiniModel.highWaist ? 0.42 : 0.24));
  // Um cordão de cada lado prende as duas peças ao varal.
  final pegs = [
    for (final side in const [-1.0, 1.0])
      Offset(middle.dx + side * w * reach, middle.dy),
  ];
  for (final (i, side) in const [-1.0, 1.0].indexed) {
    canvas.drawLine(
      pegs[i],
      top + Offset(side * w * reach, -w * (bandeau ? 0.26 : 0.36)),
      cord,
    );
    canvas.drawLine(
      top + Offset(side * w * 0.46, -w * 0.01),
      bottom + Offset(side * w * 0.46, 0),
      _line(cord.color.withValues(alpha: 0.45), w * 0.016),
    );
  }
  canvas.save();
  canvas.translate(top.dx, top.dy);
  if (!bandeau) {
    canvas.drawLine(Offset(-w * 0.49, 0), Offset(w * 0.49, 0), cord);
  }
  _fabric(canvas, _bikiniTop(model, w), model, w);
  if (bandeau) _bow(canvas, Offset(0, -w * 0.13), w * 0.10, model.detail);
  canvas.restore();
  canvas.save();
  canvas.translate(bottom.dx, bottom.dy);
  _fabric(canvas, _bikiniBottom(model, w), model, w);
  if (model == _BikiniModel.triangle) {
    for (final side in const [-1.0, 1.0]) {
      _bow(canvas, Offset(side * w * 0.49, w * 0.03), w * 0.085, cord.color);
    }
  }
  canvas.restore();
  for (final peg in pegs) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: peg, width: w * 0.075, height: w * 0.22),
        Radius.circular(w * 0.03),
      ),
      _fill(const Color(0xFFC98E52)),
    );
    canvas.drawLine(
      peg - Offset(w * 0.035, 0),
      peg + Offset(w * 0.035, 0),
      _line(const Color(0xFF7A4B22), w * 0.02),
    );
  }
}

/// Manequim de costura, sem cabeça nem braços. [neck] é o topo do pescoço.
void _mannequin(Canvas canvas, Offset neck, double height, _BikiniModel model) {
  final h = height;
  canvas.save();
  canvas.translate(neck.dx, neck.dy);

  const wood = Color(0xFF7A4B26);
  canvas.drawLine(
    Offset(0, h * 0.70),
    Offset(0, h * 1.06),
    _line(wood, h * 0.030),
  );
  canvas.drawLine(
    Offset(-h * 0.13, h * 1.07),
    Offset(h * 0.13, h * 1.07),
    _line(wood, h * 0.032),
  );

  // Meia largura do corpo em cada altura, de cima para baixo.
  final body = Path()..moveTo(-h * 0.058, h * 0.02);
  void half(double side) {
    double x(double value) => side * h * value;
    if (side < 0) {
      body
        ..cubicTo(x(0.060), h * 0.09, x(0.095), h * 0.105, x(0.185), h * 0.140)
        ..cubicTo(x(0.210), h * 0.155, x(0.195), h * 0.215, x(0.175), h * 0.265)
        ..cubicTo(x(0.174), h * 0.35, x(0.151), h * 0.40, x(0.149), h * 0.47)
        ..cubicTo(x(0.149), h * 0.55, x(0.180), h * 0.60, x(0.180), h * 0.70)
        ..cubicTo(x(0.179), h * 0.76, x(0.172), h * 0.80, x(0.165), h * 0.84);
    } else {
      body
        ..cubicTo(x(0.172), h * 0.80, x(0.179), h * 0.76, x(0.180), h * 0.70)
        ..cubicTo(x(0.180), h * 0.60, x(0.149), h * 0.55, x(0.149), h * 0.47)
        ..cubicTo(x(0.151), h * 0.40, x(0.174), h * 0.35, x(0.175), h * 0.265)
        ..cubicTo(x(0.195), h * 0.215, x(0.210), h * 0.155, x(0.185), h * 0.140)
        ..cubicTo(x(0.095), h * 0.105, x(0.060), h * 0.09, x(0.058), h * 0.02);
    }
  }

  half(-1);
  body.quadraticBezierTo(0, h * 0.875, h * 0.165, h * 0.84);
  half(1);
  body.close();
  canvas.drawPath(body, _fill(const Color(0xFFC07F4E)));

  canvas.save();
  canvas.clipPath(body);
  // Sombra de um lado e costura central, para ler como manequim.
  canvas.drawPath(
    body.shift(Offset(h * 0.10, 0)),
    _fill(const Color(0xFF8E5226).withValues(alpha: 0.28)),
  );
  canvas.drawLine(
    Offset(0, h * 0.04),
    Offset(0, h * 0.86),
    _line(const Color(0xFF8E5226).withValues(alpha: 0.45), h * 0.006),
  );

  final w = h * 0.365;
  final cord = _line(Color.lerp(model.color, Colors.black, 0.12)!, h * 0.012);
  final bust = Offset(0, h * 0.335);
  if (model != _BikiniModel.bandeau) {
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        bust + Offset(side * w * 0.25, -w * 0.36),
        Offset(side * h * 0.058, h * 0.08),
        cord,
      );
    }
    canvas.drawLine(bust - Offset(w * 0.6, 0), bust + Offset(w * 0.6, 0), cord);
  }
  canvas.save();
  canvas.translate(bust.dx, bust.dy);
  _fabric(canvas, _bikiniTop(model, w), model, w);
  if (model == _BikiniModel.bandeau) {
    _bow(canvas, Offset(0, -w * 0.13), w * 0.09, model.detail);
  }
  canvas.restore();

  canvas.save();
  canvas.translate(0, h * 0.665);
  _fabric(canvas, _bikiniBottom(model, h * 0.40), model, h * 0.40);
  canvas.restore();
  canvas.restore();

  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(0, h * 0.02),
      width: h * 0.125,
      height: h * 0.038,
    ),
    _fill(wood),
  );
  canvas.drawCircle(Offset(0, -h * 0.012), h * 0.020, _fill(wood));
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Objetos vistos de cima, sobre a areia
// ---------------------------------------------------------------------------

Paint get _dropShadow => _fill(const Color(0xFF7A4B22).withValues(alpha: 0.22));

void _strawHat(Canvas canvas, Offset center, double radius) {
  canvas.drawCircle(
    center + Offset(radius * 0.07, radius * 0.10),
    radius,
    _dropShadow,
  );
  canvas.drawCircle(center, radius, _fill(const Color(0xFFE9BE6B)));
  for (var r = 0.94; r > 0.55; r -= 0.09) {
    canvas.drawCircle(
      center,
      radius * r,
      _line(const Color(0xFFC9943F).withValues(alpha: 0.65), radius * 0.022),
    );
  }
  canvas.drawCircle(center, radius * 0.56, _fill(const Color(0xFFD9532F)));
  canvas.drawCircle(center, radius * 0.47, _fill(const Color(0xFFF1CB7E)));
  for (final r in const [0.36, 0.24, 0.12]) {
    canvas.drawCircle(
      center,
      radius * r,
      _line(const Color(0xFFC9943F).withValues(alpha: 0.65), radius * 0.022),
    );
  }
}

void _flipFlops(Canvas canvas, Offset center, double size) {
  for (final (dx, turn) in const [(-0.27, -0.14), (0.27, 0.12)]) {
    canvas.save();
    canvas.translate(center.dx + size * dx, center.dy);
    canvas.rotate(turn);
    final sole = Path()
      ..moveTo(0, -size * 0.62)
      ..cubicTo(
        size * 0.30,
        -size * 0.62,
        size * 0.27,
        -size * 0.12,
        size * 0.17,
        size * 0.12,
      )
      ..cubicTo(
        size * 0.21,
        size * 0.50,
        size * 0.15,
        size * 0.62,
        0,
        size * 0.62,
      )
      ..cubicTo(
        -size * 0.15,
        size * 0.62,
        -size * 0.21,
        size * 0.50,
        -size * 0.17,
        size * 0.12,
      )
      ..cubicTo(
        -size * 0.27,
        -size * 0.12,
        -size * 0.30,
        -size * 0.62,
        0,
        -size * 0.62,
      )
      ..close();
    canvas.drawPath(sole.shift(Offset(size * 0.05, size * 0.06)), _dropShadow);
    canvas.drawPath(sole, _fill(const Color(0xFF12909B)));
    canvas.drawPath(sole, _line(const Color(0xFFD9F5F0), size * 0.045));
    canvas.drawPath(
      Path()
        ..moveTo(-size * 0.18, size * 0.06)
        ..quadraticBezierTo(-size * 0.10, -size * 0.26, 0, -size * 0.36)
        ..quadraticBezierTo(
          size * 0.10,
          -size * 0.26,
          size * 0.18,
          size * 0.06,
        ),
      _line(const Color(0xFFFFD23F), size * 0.075),
    );
    canvas.restore();
  }
}

void _sunglasses(Canvas canvas, Offset center, double width) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(-0.12);
  const frame = Color(0xFF4A1D0B);
  final w = width;
  for (final shadow in const [true, false]) {
    final shift = shadow ? Offset(w * 0.03, w * 0.05) : Offset.zero;
    for (final side in const [-1.0, 1.0]) {
      final lens = Path()
        ..moveTo(side * w * 0.07, -w * 0.12)
        ..lineTo(side * w * 0.50, -w * 0.15)
        ..cubicTo(
          side * w * 0.52,
          w * 0.12,
          side * w * 0.40,
          w * 0.20,
          side * w * 0.28,
          w * 0.20,
        )
        ..cubicTo(
          side * w * 0.13,
          w * 0.20,
          side * w * 0.06,
          w * 0.06,
          side * w * 0.07,
          -w * 0.12,
        )
        ..close();
      if (shadow) {
        canvas.drawPath(lens.shift(shift), _dropShadow);
        continue;
      }
      canvas.drawPath(lens, _fill(const Color(0xFF6B3A22)));
      canvas.drawLine(
        Offset(side * w * 0.28 - w * 0.10, w * 0.06),
        Offset(side * w * 0.28 + w * 0.02, -w * 0.07),
        _line(Colors.white.withValues(alpha: 0.40), w * 0.035),
      );
      canvas.drawPath(lens, _line(frame, w * 0.045));
    }
    if (!shadow) {
      canvas.drawPath(
        Path()
          ..moveTo(-w * 0.08, -w * 0.07)
          ..quadraticBezierTo(0, -w * 0.13, w * 0.08, -w * 0.07),
        _line(frame, w * 0.05),
      );
    }
  }
  canvas.restore();
}

/// Frasco de bronzeador.
void _lotion(Canvas canvas, Offset center, double width) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(0.14);
  final w = width;
  final bottle = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset(0, w * 0.18), width: w, height: w * 1.55),
    Radius.circular(w * 0.24),
  );
  canvas.drawRRect(bottle.shift(Offset(w * 0.09, w * 0.10)), _dropShadow);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, -w * 0.78),
        width: w * 0.48,
        height: w * 0.42,
      ),
      Radius.circular(w * 0.08),
    ),
    _fill(const Color(0xFFFFF6E4)),
  );
  canvas.drawRRect(bottle, _fill(const Color(0xFFE8792B)));
  canvas.drawRect(
    Rect.fromCenter(center: Offset(0, w * 0.20), width: w, height: w * 0.86),
    _fill(const Color(0xFFFFF6E4)),
  );
  _sun(
    canvas,
    Offset(0, w * 0.20),
    w * 0.17,
    const Color(0xFFF0A02E),
    rays: const Color(0xFFF0A02E),
  );
  canvas.restore();
}

/// Coco verde aberto, com canudo.
void _coconut(Canvas canvas, Offset center, double radius) {
  canvas.drawCircle(
    center + Offset(radius * 0.10, radius * 0.14),
    radius,
    _dropShadow,
  );
  canvas.drawCircle(center, radius, _fill(const Color(0xFF4F9A4B)));
  canvas.drawCircle(center, radius * 0.72, _fill(const Color(0xFFFFFDF4)));
  canvas.drawCircle(center, radius * 0.50, _fill(const Color(0xFFDCEFE2)));
  canvas.drawLine(
    center + Offset(radius * 0.05, radius * 0.05),
    center + Offset(radius * 0.62, -radius * 1.30),
    _line(const Color(0xFFE4573D), radius * 0.17),
  );
  canvas.drawLine(
    center + Offset(radius * 0.62, -radius * 1.30),
    center + Offset(radius * 1.02, -radius * 1.36),
    _line(const Color(0xFFE4573D), radius * 0.17),
  );
}

void _starfish(Canvas canvas, Offset center, double radius, double turn) {
  final points = [
    for (var i = 0; i < 10; i++)
      center +
          Offset.fromDirection(
            turn - math.pi / 2 + i * math.pi / 5,
            radius * (i.isEven ? 1 : 0.42),
          ),
  ];
  final star = Path()..addPolygon(points, true);
  final round = _line(const Color(0xFFE8704A), radius * 0.26);
  canvas.drawPath(
    star.shift(Offset(radius * 0.10, radius * 0.14)),
    _dropShadow,
  );
  canvas.drawPath(star, _fill(round.color));
  canvas.drawPath(star, round);
  for (var i = 0; i < 10; i += 2) {
    for (final t in const [0.35, 0.65]) {
      canvas.drawCircle(
        Offset.lerp(center, points[i], t)!,
        radius * 0.06,
        _fill(const Color(0xFFFFD9B8)),
      );
    }
  }
}
