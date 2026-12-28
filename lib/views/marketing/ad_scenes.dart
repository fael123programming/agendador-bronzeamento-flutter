import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:flutter/material.dart';

/// Paleta harmônica para os cenários em traço fino (line-art de resort/grife).
class AdScenePalette {
  const AdScenePalette({
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.linePrimary,
    required this.lineSecondary,
    required this.accentFill,
    required this.halo,
  });

  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color linePrimary;
  final Color lineSecondary;
  final Color accentFill;
  final Color halo;

  static AdScenePalette resolve(AdStyle style, AdPalette palette) {
    switch (palette) {
      case AdPalette.champagne:
        return const AdScenePalette(
          bgTop: Color(0xFFFDF8F1),
          bgMid: Color(0xFFF7ECDD),
          bgBottom: Color(0xFFEEDCC4),
          linePrimary: Color(0xFFB88430),
          lineSecondary: Color(0xFFD6B06A),
          accentFill: Color(0xFFE9D2B0),
          halo: Color(0xFFE8C478),
        );
      case AdPalette.blackGold:
        return const AdScenePalette(
          bgTop: Color(0xFF19130E),
          bgMid: Color(0xFF100C09),
          bgBottom: Color(0xFF080605),
          linePrimary: Color(0xFFDDB25B),
          lineSecondary: Color(0xFF8F6B29),
          accentFill: Color(0xFF281E13),
          halo: Color(0xFFDDB25B),
        );
      case AdPalette.terracotta:
        return const AdScenePalette(
          bgTop: Color(0xFF7D3316),
          bgMid: Color(0xFF9C4620),
          bgBottom: Color(0xFF5D230D),
          linePrimary: Color(0xFFF3CE85),
          lineSecondary: Color(0xFFD59B56),
          accentFill: Color(0xFF6B2A11),
          halo: Color(0xFFF6D692),
        );
      case AdPalette.cacao:
        return const AdScenePalette(
          bgTop: Color(0xFF331A0E),
          bgMid: Color(0xFF241209),
          bgBottom: Color(0xFF170B05),
          linePrimary: Color(0xFFE2B467),
          lineSecondary: Color(0xFF9E7237),
          accentFill: Color(0xFF3E2113),
          halo: Color(0xFFE5BA70),
        );
      case AdPalette.roseGold:
        return const AdScenePalette(
          bgTop: Color(0xFFFCF3F0),
          bgMid: Color(0xFFF5E3DC),
          bgBottom: Color(0xFFEAD0C6),
          linePrimary: Color(0xFFB36B58),
          lineSecondary: Color(0xFFD49C8B),
          accentFill: Color(0xFFE5C2B5),
          halo: Color(0xFFDCA38F),
        );
      case AdPalette.resortBlue:
        return const AdScenePalette(
          bgTop: Color(0xFF0B3847),
          bgMid: Color(0xFF104C5E),
          bgBottom: Color(0xFF072733),
          linePrimary: Color(0xFFECC675),
          lineSecondary: Color(0xFF7FB3C2),
          accentFill: Color(0xFF155B70),
          halo: Color(0xFFF2D28B),
        );
      case AdPalette.auto:
        return switch (style) {
          AdStyle.beach => const AdScenePalette(
            bgTop: Color(0xFFFDF8F1),
            bgMid: Color(0xFFF6EBDC),
            bgBottom: Color(0xFFECD9BF),
            linePrimary: Color(0xFFB27E2E),
            lineSecondary: Color(0xFFCFA766),
            accentFill: Color(0xFFE5CEAE),
            halo: Color(0xFFE8C274),
          ),
          AdStyle.pool => const AdScenePalette(
            bgTop: Color(0xFF0B3B49),
            bgMid: Color(0xFF115163),
            bgBottom: Color(0xFF082B36),
            linePrimary: Color(0xFFEBC574),
            lineSecondary: Color(0xFF76B2C2),
            accentFill: Color(0xFF166175),
            halo: Color(0xFFF3D58D),
          ),
          AdStyle.palms => const AdScenePalette(
            bgTop: Color(0xFF1E1310),
            bgMid: Color(0xFF3E2216),
            bgBottom: Color(0xFF180E0B),
            linePrimary: Color(0xFFE9C272),
            lineSecondary: Color(0xFFA87B3B),
            accentFill: Color(0xFF2D1911),
            halo: Color(0xFFF2CD80),
          ),
          AdStyle.bikiniLine => const AdScenePalette(
            bgTop: Color(0xFFFCF5F0),
            bgMid: Color(0xFFF6E6DC),
            bgBottom: Color(0xFFEBD4C6),
            linePrimary: Color(0xFFA8664B),
            lineSecondary: Color(0xFFD19C82),
            accentFill: Color(0xFFE5C5B3),
            halo: Color(0xFFE2AD8E),
          ),
          AdStyle.mannequin => const AdScenePalette(
            bgTop: Color(0xFFFCF6EE),
            bgMid: Color(0xFFF4E6D4),
            bgBottom: Color(0xFFE8D3B9),
            linePrimary: Color(0xFF9F6E2A),
            lineSecondary: Color(0xFFC9A165),
            accentFill: Color(0xFFE2C7A6),
            halo: Color(0xFFE3BE7A),
          ),
          AdStyle.summer => const AdScenePalette(
            bgTop: Color(0xFFFCF6EC),
            bgMid: Color(0xFFF5E7D0),
            bgBottom: Color(0xFFEBD5B3),
            linePrimary: Color(0xFFA97224),
            lineSecondary: Color(0xFFD0A562),
            accentFill: Color(0xFFE4CAA2),
            halo: Color(0xFFE9C170),
          ),
          _ => const AdScenePalette(
            bgTop: Color(0xFFFDF8F1),
            bgMid: Color(0xFFF6EBDC),
            bgBottom: Color(0xFFECD9BF),
            linePrimary: Color(0xFFB27E2E),
            lineSecondary: Color(0xFFCFA766),
            accentFill: Color(0xFFE5CEAE),
            halo: Color(0xFFE8C274),
          ),
        };
    }
  }
}

/// Cenários ilustrados em estética fine-line gold / resort minimalista.
/// Desenhados em vetor puro para nitidez máxima em 1080px sem pesar o APK.
class AdScenePainter extends CustomPainter {
  const AdScenePainter(this.style, {this.palette = AdPalette.auto});
  final AdStyle style;
  final AdPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final p = AdScenePalette.resolve(style, palette);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _backdrop(canvas, size, p);
    _editorialArchFrame(canvas, size, p);
    switch (style) {
      case AdStyle.beach:
        _beachFineLine(canvas, size, p);
      case AdStyle.pool:
        _poolFineLine(canvas, size, p);
      case AdStyle.palms:
        _palmsFineLine(canvas, size, p);
      case AdStyle.bikiniLine:
        _bikiniAtelierFineLine(canvas, size, p);
      case AdStyle.mannequin:
        _boutiqueArchesFineLine(canvas, size, p);
      case AdStyle.summer:
        _summerEssenceFineLine(canvas, size, p);
      default:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AdScenePainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.palette != palette;
}

bool _isTall(Size size) => size.height > size.width * 1.15;

Paint _stroke(Color color, [double width = 1.2]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

void _backdrop(Canvas canvas, Size size, AdScenePalette p) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [p.bgTop, p.bgMid, p.bgBottom],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.45),
        radius: 0.78,
        colors: [
          p.halo.withValues(alpha: 0.20),
          p.halo.withValues(alpha: 0.0),
        ],
      ).createShader(rect),
  );
}

void _editorialArchFrame(Canvas canvas, Size size, AdScenePalette p) {
  final outer = RRect.fromRectAndRadius(
    Rect.fromLTWH(12, 12, size.width - 24, size.height - 24),
    const Radius.circular(20),
  );
  final inner = RRect.fromRectAndRadius(
    Rect.fromLTWH(17, 17, size.width - 34, size.height - 34),
    const Radius.circular(16),
  );
  canvas.drawRRect(
    outer,
    _stroke(p.linePrimary.withValues(alpha: 0.45), 1.1),
  );
  canvas.drawRRect(
    inner,
    _stroke(p.lineSecondary.withValues(alpha: 0.28), 0.7),
  );
}

/// Estrela editorial de 4 pontas (✦).
void _sparkle(Canvas canvas, Offset c, double r, Color color) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, _fill(color));
}

/// Sol celestial minimalista em linhas finas concêntricas e raios delicados.
void _celestialSun(
  Canvas canvas,
  Offset center,
  double radius,
  AdScenePalette p, {
  bool halfOnly = false,
}) {
  canvas.save();
  if (halfOnly) {
    canvas.clipRect(
      Rect.fromLTRB(
        center.dx - radius * 2.5,
        center.dy - radius * 2.5,
        center.dx + radius * 2.5,
        center.dy,
      ),
    );
  }
  canvas.drawCircle(
    center,
    radius,
    _fill(p.halo.withValues(alpha: 0.22)),
  );
  canvas.drawCircle(
    center,
    radius,
    _stroke(p.linePrimary.withValues(alpha: 0.72), 1.2),
  );
  canvas.drawCircle(
    center,
    radius * 1.24,
    _stroke(p.lineSecondary.withValues(alpha: 0.35), 0.8),
  );
  const rays = 16;
  for (var i = 0; i < rays; i++) {
    final angle = (2 * math.pi * i) / rays;
    if (halfOnly && math.sin(angle) > 0.02) continue;
    final dir = Offset(math.cos(angle), math.sin(angle));
    final inner = radius * 1.34;
    final outer = radius * (i.isEven ? 1.78 : 1.54);
    canvas.drawLine(
      center + dir * inner,
      center + dir * outer,
      _stroke(
        p.linePrimary.withValues(alpha: i.isEven ? 0.58 : 0.34),
        i.isEven ? 1.0 : 0.75,
      ),
    );
  }
  canvas.restore();
}

/// Folha botânica de palmeira desenhada em traço fino elegante.
void _fineBotanicalFrond(
  Canvas canvas, {
  required Offset origin,
  required double angle,
  required double length,
  required Color color,
  double curve = 0.26,
}) {
  final dir = Offset.fromDirection(angle);
  final normal = Offset(-dir.dy, dir.dx);
  final ctrl = origin + dir * (length * 0.54) + normal * (length * curve);
  final tip = origin + dir * length + normal * (length * curve * 0.55);

  Offset pointAt(double t) =>
      origin * ((1 - t) * (1 - t)) +
      ctrl * (2 * t * (1 - t)) +
      tip * (t * t);

  Offset tangentAt(double t) =>
      (ctrl - origin) * (2 * (1 - t)) + (tip - ctrl) * (2 * t);

  final spine = Path()
    ..moveTo(origin.dx, origin.dy)
    ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy);
  canvas.drawPath(spine, _stroke(color, 1.15));

  const count = 13;
  final bladePaint = _stroke(color.withValues(alpha: 0.78), 0.9);
  for (var i = 1; i <= count; i++) {
    final t = i / (count + 1);
    final base = pointAt(t);
    final tanAngle = tangentAt(t).direction;
    final bladeLen = length * 0.24 * math.sin(math.pi * (0.15 + 0.75 * t));
    for (final side in const [-1.0, 1.0]) {
      final leafAngle = tanAngle + side * (0.95 - 0.35 * t);
      final leafEnd = base + Offset.fromDirection(leafAngle, bladeLen);
      final leafMid =
          Offset.lerp(base, leafEnd, 0.5)! +
          Offset.fromDirection(tanAngle, bladeLen * 0.16);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(leafMid.dx, leafMid.dy, leafEnd.dx, leafEnd.dy),
        bladePaint,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// 1. BRISA DO MAR (Praia em traço fino dourado: horizonte, ondas, guarda-sol)
// ---------------------------------------------------------------------------
void _beachFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);
  final horizon = h * (tall ? 0.76 : 0.73);

  // Duna suave em aquarela translúcida na base
  final dune = Path()
    ..moveTo(0, horizon + 18)
    ..cubicTo(
      w * 0.28,
      horizon + 4,
      w * 0.65,
      horizon + 28,
      w,
      horizon + 10,
    )
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(dune, _fill(p.accentFill.withValues(alpha: 0.38)));

  // Sol nascente sobre a linha do horizonte
  _celestialSun(
    canvas,
    Offset(w * 0.5, horizon),
    w * (tall ? 0.14 : 0.11),
    p,
    halfOnly: true,
  );

  // Linha do horizonte e reflexos finos do mar
  canvas.drawLine(
    Offset(24, horizon),
    Offset(w - 24, horizon),
    _stroke(p.linePrimary.withValues(alpha: 0.62), 1.1),
  );
  for (var i = 1; i <= 4; i++) {
    final y = horizon + i * (tall ? 8.0 : 6.0);
    final half = w * (0.28 - i * 0.045);
    canvas.drawLine(
      Offset(w * 0.5 - half, y),
      Offset(w * 0.5 + half, y),
      _stroke(p.linePrimary.withValues(alpha: 0.45 - i * 0.07), 0.9),
    );
  }

  // Folhagens botânicas finas nos cantos superiores
  _fineBotanicalFrond(
    canvas,
    origin: const Offset(14, 24),
    angle: 0.52,
    length: w * (tall ? 0.27 : 0.21),
    color: p.linePrimary.withValues(alpha: 0.62),
    curve: -0.18,
  );
  _fineBotanicalFrond(
    canvas,
    origin: Offset(w - 14, 24),
    angle: math.pi - 0.52,
    length: w * (tall ? 0.25 : 0.19),
    color: p.linePrimary.withValues(alpha: 0.55),
    curve: 0.18,
  );

  // Guarda-sol de resort e espreguiçadeira minimalista em traço fino
  if (tall) {
    final umbrellaTop = Offset(w * 0.78, horizon - 40);
    final r = w * 0.115;
    canvas.save();
    canvas.translate(umbrellaTop.dx, umbrellaTop.dy);
    canvas.rotate(0.12);
    final dome = Path()
      ..moveTo(-r, r * 0.52)
      ..quadraticBezierTo(0, -r * 0.22, r, r * 0.52);
    for (var i = 0; i < 4; i++) {
      final x1 = r - i * (r * 0.5);
      final x2 = x1 - r * 0.5;
      dome.quadraticBezierTo((x1 + x2) / 2, r * 0.64, x2, r * 0.52);
    }
    canvas.drawPath(dome, _stroke(p.linePrimary.withValues(alpha: 0.78), 1.15));
    canvas.drawLine(
      Offset(0, r * 0.14),
      Offset(0, r * 1.48),
      _stroke(p.linePrimary.withValues(alpha: 0.68), 1.1),
    );
    canvas.restore();

    // Espreguiçadeira minimalista
    final lx = w * 0.20, ly = horizon + 26, lw = w * 0.26;
    final lounger = Path()
      ..moveTo(lx, ly)
      ..lineTo(lx + lw * 0.66, ly)
      ..lineTo(lx + lw, ly - lw * 0.26);
    canvas.drawPath(
      lounger,
      _stroke(p.linePrimary.withValues(alpha: 0.75), 1.25),
    );
    canvas.drawLine(
      Offset(lx + lw * 0.12, ly),
      Offset(lx + lw * 0.05, ly + 10),
      _stroke(p.linePrimary.withValues(alpha: 0.65), 1.0),
    );
    canvas.drawLine(
      Offset(lx + lw * 0.74, ly - lw * 0.05),
      Offset(lx + lw * 0.80, ly + 10),
      _stroke(p.linePrimary.withValues(alpha: 0.65), 1.0),
    );
  }

  _sparkle(canvas, Offset(w * 0.18, h * 0.16), 5.5, p.linePrimary.withValues(alpha: 0.55));
  _sparkle(canvas, Offset(w * 0.83, h * 0.20), 4.5, p.linePrimary.withValues(alpha: 0.48));
}

// ---------------------------------------------------------------------------
// 2. RESORT & PISCINA (Ondas cáusticas douradas e linhas arquitetônicas)
// ---------------------------------------------------------------------------
void _poolFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);

  // Reflexos suaves de água em curvas orgânicas finas
  final wavePaint = _stroke(p.lineSecondary.withValues(alpha: 0.20), 1.0);
  for (var row = 0; row < (tall ? 8 : 5); row++) {
    final baseY = h * (0.14 + row * (tall ? 0.105 : 0.16));
    final path = Path()..moveTo(18, baseY);
    for (var seg = 0; seg < 4; seg++) {
      final x0 = 18 + seg * ((w - 36) / 4);
      final x1 = x0 + ((w - 36) / 4);
      final lift = (seg.isEven ? -1 : 1) * (6.0 + (row % 2) * 3.0);
      path.quadraticBezierTo((x0 + x1) / 2, baseY + lift, x1, baseY);
    }
    canvas.drawPath(path, wavePaint);
  }

  // Arco arquitetônico de borda infinita
  final archRect = Rect.fromLTWH(
    28,
    tall ? 38 : 26,
    w - 56,
    h - (tall ? 76 : 52),
  );
  canvas.drawRRect(
    RRect.fromRectAndCorners(
      archRect,
      topLeft: Radius.circular(w * 0.36),
      topRight: Radius.circular(w * 0.36),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    ),
    _stroke(p.linePrimary.withValues(alpha: 0.42), 1.1),
  );

  // Escada minimalista de piscina em ouro fino no rodapé lateral
  if (tall) {
    final sx = w * 0.80, sy = h * 0.78;
    for (final dx in [0.0, 22.0]) {
      final rail = Path()
        ..moveTo(sx + dx, sy + 28)
        ..lineTo(sx + dx, sy - 14)
        ..arcToPoint(
          Offset(sx + dx + 10, sy - 24),
          radius: const Radius.circular(10),
        );
      canvas.drawPath(
        rail,
        _stroke(p.linePrimary.withValues(alpha: 0.55), 1.15),
      );
    }
    for (var step = 0; step < 3; step++) {
      final y = sy - 2 + step * 10.0;
      canvas.drawLine(
        Offset(sx, y),
        Offset(sx + 22, y),
        _stroke(p.linePrimary.withValues(alpha: 0.50), 1.0),
      );
    }
  }

  // Folhagens tropicais finas no topo
  _fineBotanicalFrond(
    canvas,
    origin: Offset(w - 16, 18),
    angle: 2.35,
    length: w * (tall ? 0.30 : 0.22),
    color: p.linePrimary.withValues(alpha: 0.60),
    curve: 0.20,
  );
  _sparkle(canvas, Offset(w * 0.20, h * 0.14), 5.0, p.linePrimary.withValues(alpha: 0.65));
  _sparkle(canvas, Offset(w * 0.78, h * 0.18), 4.0, p.linePrimary.withValues(alpha: 0.50));
}

// ---------------------------------------------------------------------------
// 3. PALMEIRAS IMPERIAIS (Crepúsculo celestial e palmeiras em traço dourado)
// ---------------------------------------------------------------------------
void _palmsFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);
  final horizon = h * (tall ? 0.79 : 0.76);

  _celestialSun(
    canvas,
    Offset(w * 0.5, horizon - (tall ? 14 : 6)),
    w * (tall ? 0.19 : 0.14),
    p,
    halfOnly: true,
  );

  canvas.drawLine(
    Offset(22, horizon),
    Offset(w - 22, horizon),
    _stroke(p.linePrimary.withValues(alpha: 0.55), 1.0),
  );

  // Palmeiras botânicas em traço fino dourado nos dois lados
  void drawFinePalm(Offset base, Offset crown, double reach, double bend) {
    final ctrl = Offset(
      Offset.lerp(base, crown, 0.5)!.dx + bend,
      Offset.lerp(base, crown, 0.5)!.dy,
    );
    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, crown.dx, crown.dy),
      _stroke(p.linePrimary.withValues(alpha: 0.72), 1.5),
    );
    for (final deg in const [-162, -124, -84, -42, -8]) {
      _fineBotanicalFrond(
        canvas,
        origin: crown,
        angle: deg * math.pi / 180,
        length: reach,
        color: p.linePrimary.withValues(alpha: 0.72),
        curve: deg < -90 ? -0.22 : 0.22,
      );
    }
  }

  drawFinePalm(
    Offset(w * 0.08, h - 18),
    Offset(w * (tall ? 0.16 : 0.12), h * (tall ? 0.69 : 0.62)),
    w * (tall ? 0.20 : 0.14),
    10,
  );
  drawFinePalm(
    Offset(w * 0.92, h - 18),
    Offset(w * (tall ? 0.84 : 0.88), h * (tall ? 0.70 : 0.63)),
    w * (tall ? 0.19 : 0.135),
    -10,
  );

  _sparkle(canvas, Offset(w * 0.22, h * 0.13), 5.0, p.linePrimary.withValues(alpha: 0.65));
  _sparkle(canvas, Offset(w * 0.79, h * 0.11), 6.0, p.linePrimary.withValues(alpha: 0.70));
  _sparkle(canvas, Offset(w * 0.50, h * 0.08), 4.0, p.linePrimary.withValues(alpha: 0.50));
}

// ---------------------------------------------------------------------------
// 4. ATELIER DE BIQUÍNIS (Silhueta minimalista de alta-costura em line-art)
// ---------------------------------------------------------------------------
void _bikiniAtelierFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);

  // Moldura oval/arco sutil no fundo
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.5),
      width: w * 0.84,
      height: h * 0.82,
    ),
    _stroke(p.lineSecondary.withValues(alpha: 0.24), 0.9),
  );

  // Desenho fine-line minimalista de biquíni cortininha de fita no topo/base
  void drawFineBikini(Offset center, double scale) {
    final stroke = _stroke(p.linePrimary.withValues(alpha: 0.68), 1.15);
    // Laços superiores
    for (final side in const [-1.0, 1.0]) {
      final cup = Path()
        ..moveTo(center.dx + side * 3 * scale, center.dy)
        ..quadraticBezierTo(
          center.dx + side * 12 * scale,
          center.dy - 22 * scale,
          center.dx + side * 18 * scale,
          center.dy - 28 * scale,
        )
        ..quadraticBezierTo(
          center.dx + side * 27 * scale,
          center.dy - 14 * scale,
          center.dx + side * 30 * scale,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx + side * 16 * scale,
          center.dy + 4 * scale,
          center.dx + side * 3 * scale,
          center.dy,
        );
      canvas.drawPath(cup, stroke);
      // Alça fina do pescoço
      canvas.drawLine(
        Offset(center.dx + side * 18 * scale, center.dy - 28 * scale),
        Offset(center.dx + side * 11 * scale, center.dy - 42 * scale),
        _stroke(p.linePrimary.withValues(alpha: 0.52), 0.9),
      );
    }
    // Cordão horizontal delicado
    canvas.drawLine(
      Offset(center.dx - 38 * scale, center.dy + 0.5 * scale),
      Offset(center.dx + 38 * scale, center.dy + 0.5 * scale),
      _stroke(p.linePrimary.withValues(alpha: 0.55), 0.95),
    );
    // Parte inferior minimalista (marquinha de fita)
    final y2 = center.dy + 16 * scale;
    final bottom = Path()
      ..moveTo(center.dx - 26 * scale, y2)
      ..quadraticBezierTo(center.dx, y2 + 5 * scale, center.dx + 26 * scale, y2)
      ..quadraticBezierTo(
        center.dx + 10 * scale,
        y2 + 15 * scale,
        center.dx,
        y2 + 28 * scale,
      )
      ..quadraticBezierTo(
        center.dx - 10 * scale,
        y2 + 15 * scale,
        center.dx - 26 * scale,
        y2,
      );
    canvas.drawPath(bottom, stroke);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(center.dx + side * 30 * scale, y2 + 1 * scale),
          width: 8 * scale,
          height: 5 * scale,
        ),
        0,
        math.pi * 1.7,
        false,
        _stroke(p.linePrimary.withValues(alpha: 0.55), 0.85),
      );
    }
  }

  if (tall) {
    drawFineBikini(Offset(w * 0.5, h * 0.175), 1.05);
    _fineBotanicalFrond(
      canvas,
      origin: Offset(16, h - 22),
      angle: -0.95,
      length: w * 0.26,
      color: p.linePrimary.withValues(alpha: 0.52),
      curve: 0.16,
    );
    _fineBotanicalFrond(
      canvas,
      origin: Offset(w - 16, h - 22),
      angle: -math.pi + 0.95,
      length: w * 0.26,
      color: p.linePrimary.withValues(alpha: 0.52),
      curve: -0.16,
    );
  } else {
    drawFineBikini(Offset(w * 0.86, h * 0.24), 0.62);
    _fineBotanicalFrond(
      canvas,
      origin: Offset(16, h - 16),
      angle: -0.85,
      length: w * 0.20,
      color: p.linePrimary.withValues(alpha: 0.45),
      curve: 0.16,
    );
  }

  _sparkle(canvas, Offset(w * 0.22, h * 0.15), 5.0, p.linePrimary.withValues(alpha: 0.55));
  _sparkle(canvas, Offset(w * 0.78, h * 0.15), 4.5, p.linePrimary.withValues(alpha: 0.55));
}

// ---------------------------------------------------------------------------
// 5. ARCOS BOUTIQUE (Arquitetura mediterrânea e silhueta atelier em traço fino)
// ---------------------------------------------------------------------------
void _boutiqueArchesFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);

  // Arcos arquitetônicos concêntricos estilo boutique/spa europeu
  for (final (inset, alpha, width) in const [
    (28.0, 0.22, 0.0),
    (34.0, 0.55, 1.15),
    (41.0, 0.30, 0.75),
  ]) {
    final rect = Rect.fromLTWH(
      inset,
      tall ? inset + 12 : inset - 2,
      w - inset * 2,
      h - inset * 2 - (tall ? 16 : -4),
    );
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(rect.width / 2),
      topRight: Radius.circular(rect.width / 2),
      bottomLeft: const Radius.circular(14),
      bottomRight: const Radius.circular(14),
    );
    if (width == 0) {
      canvas.drawRRect(rrect, _fill(p.accentFill.withValues(alpha: alpha)));
    } else {
      canvas.drawRRect(
        rrect,
        _stroke(p.linePrimary.withValues(alpha: alpha), width),
      );
    }
  }

  // Emblema solar no vértice do arco
  final apex = Offset(w * 0.5, tall ? 46 : 26);
  _sparkle(canvas, apex, 7.0, p.linePrimary.withValues(alpha: 0.75));
  canvas.drawCircle(
    apex,
    13,
    _stroke(p.linePrimary.withValues(alpha: 0.38), 0.8),
  );

  // Silhueta contínua minimalista (one-line art) discreta no canto inferior
  if (tall) {
    final sx = w * 0.5, sy = h * 0.755, sh = h * 0.11;
    final bustLine = Path()
      ..moveTo(sx - sh * 0.42, sy + sh * 0.55)
      ..cubicTo(
        sx - sh * 0.34,
        sy + sh * 0.18,
        sx - sh * 0.44,
        sy - sh * 0.12,
        sx - sh * 0.18,
        sy - sh * 0.28,
      )
      ..quadraticBezierTo(sx, sy - sh * 0.36, sx + sh * 0.18, sy - sh * 0.28)
      ..cubicTo(
        sx + sh * 0.44,
        sy - sh * 0.12,
        sx + sh * 0.34,
        sy + sh * 0.18,
        sx + sh * 0.42,
        sy + sh * 0.55,
      );
    canvas.drawPath(
      bustLine,
      _stroke(p.linePrimary.withValues(alpha: 0.38), 1.05),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. ESSÊNCIA SOLAR (Chapéu de palha, óculos e sol em line-art minimalista)
// ---------------------------------------------------------------------------
void _summerEssenceFineLine(Canvas canvas, Size size, AdScenePalette p) {
  final w = size.width, h = size.height, tall = _isTall(size);

  // Sol radiante minimalista no topo
  _celestialSun(
    canvas,
    Offset(w * 0.86, h * (tall ? 0.11 : 0.14)),
    w * 0.065,
    p,
  );

  // Folhagem fina no canto superior esquerdo
  _fineBotanicalFrond(
    canvas,
    origin: const Offset(14, 20),
    angle: 0.62,
    length: w * (tall ? 0.28 : 0.20),
    color: p.linePrimary.withValues(alpha: 0.58),
    curve: -0.18,
  );

  if (tall) {
    // Chapéu de resort visto de cima em traço fino concêntrico
    final hatCenter = Offset(w * 0.23, h * 0.785);
    final hr = w * 0.105;
    canvas.drawCircle(
      hatCenter,
      hr,
      _fill(p.accentFill.withValues(alpha: 0.30)),
    );
    for (final factor in const [1.0, 0.82, 0.54, 0.46]) {
      canvas.drawCircle(
        hatCenter,
        hr * factor,
        _stroke(
          p.linePrimary.withValues(alpha: factor == 0.54 ? 0.78 : 0.50),
          factor == 0.54 ? 1.4 : 0.9,
        ),
      );
    }
    // Laço da fita do chapéu
    canvas.drawLine(
      hatCenter + Offset(hr * 0.38, hr * 0.36),
      hatCenter + Offset(hr * 0.78, hr * 0.66),
      _stroke(p.linePrimary.withValues(alpha: 0.65), 1.1),
    );
    canvas.drawLine(
      hatCenter + Offset(hr * 0.30, hr * 0.44),
      hatCenter + Offset(hr * 0.62, hr * 0.80),
      _stroke(p.linePrimary.withValues(alpha: 0.65), 1.1),
    );

    // Óculos de sol cat-eye em arame dourado fino
    final gx = w * 0.54, gy = h * 0.79, gw = w * 0.19;
    canvas.save();
    canvas.translate(gx, gy);
    canvas.rotate(-0.10);
    final frameStroke = _stroke(p.linePrimary.withValues(alpha: 0.72), 1.15);
    for (final side in const [-1.0, 1.0]) {
      final lens = Path()
        ..moveTo(side * gw * 0.06, -gw * 0.08)
        ..lineTo(side * gw * 0.48, -gw * 0.16)
        ..quadraticBezierTo(
          side * gw * 0.46,
          gw * 0.16,
          side * gw * 0.24,
          gw * 0.16,
        )
        ..quadraticBezierTo(
          side * gw * 0.06,
          gw * 0.14,
          side * gw * 0.06,
          -gw * 0.08,
        );
      canvas.drawPath(lens, frameStroke);
    }
    canvas.drawPath(
      Path()
        ..moveTo(-gw * 0.06, -gw * 0.06)
        ..quadraticBezierTo(0, -gw * 0.12, gw * 0.06, -gw * 0.06),
      frameStroke,
    );
    canvas.restore();

    // Frasco minimalista de elixir bronzeador
    final bx = w * 0.80, by = h * 0.785, bw = w * 0.075;
    canvas.save();
    canvas.translate(bx, by);
    canvas.rotate(0.10);
    final bottleStroke = _stroke(p.linePrimary.withValues(alpha: 0.68), 1.1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, bw * 0.12),
          width: bw,
          height: bw * 1.42,
        ),
        Radius.circular(bw * 0.24),
      ),
      bottleStroke,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(0, -bw * 0.72),
        width: bw * 0.42,
        height: bw * 0.26,
      ),
      bottleStroke,
    );
    _sparkle(canvas, Offset(0, bw * 0.12), bw * 0.22, p.linePrimary.withValues(alpha: 0.65));
    canvas.restore();
  }

  _sparkle(canvas, Offset(w * 0.16, h * 0.66), 4.5, p.linePrimary.withValues(alpha: 0.48));
  _sparkle(canvas, Offset(w * 0.86, h * 0.68), 5.0, p.linePrimary.withValues(alpha: 0.52));
}
