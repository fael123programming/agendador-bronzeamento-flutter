import 'dart:io';
import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_scenes.dart';
import 'package:flutter/material.dart';

IconData weatherMoodIcon(WeatherMood mood) => switch (mood) {
  WeatherMood.strongSun => Icons.wb_sunny_rounded,
  WeatherMood.sunny => Icons.light_mode_rounded,
  WeatherMood.partlyCloudy => Icons.wb_cloudy_rounded,
  WeatherMood.hotDay => Icons.local_fire_department_rounded,
  WeatherMood.weekendSun => Icons.beach_access_rounded,
};

/// Renderiza a arte do anúncio em proporção exata (9:16 ou 1:1) sobre uma
/// tela lógica fixa de 360×640 ou 360×360, escalando perfeitamente tanto para
/// miniaturas quanto para exportação PNG em 1080px.
class AdCanvas extends StatelessWidget {
  const AdCanvas({
    super.key,
    required this.draft,
    required this.brand,
    this.borderRadius = 0,
  });

  final DayAdDraft draft;
  final BrandProfile brand;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final logicalSize = isStory ? const Size(360, 640) : const Size(360, 360);

    Widget art = SizedBox(
      width: logicalSize.width,
      height: logicalSize.height,
      child: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.noScaling),
        child: switch (draft.style) {
          AdStyle.solar => _SolarArt(draft: draft, brand: brand),
          AdStyle.boutique => _BoutiqueArt(draft: draft, brand: brand),
          AdStyle.blackGold => _BlackGoldArt(draft: draft, brand: brand),
          AdStyle.tropical => _TropicalArt(draft: draft, brand: brand),
          AdStyle.photoDay => _PhotoDayArt(draft: draft, brand: brand),
          _ => _SceneArt(
            draft: draft,
            brand: brand,
            look: _sceneLooks[draft.style]!,
          ),
        },
      ),
    );

    art = FittedBox(fit: BoxFit.contain, child: art);

    return AspectRatio(
      aspectRatio: draft.format.aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: art,
      ),
    );
  }
}

/// Texto de uma linha que diminui para caber, em vez de terminar em
/// reticências. A arte é publicada como imagem: o que for cortado se perde.
class _FitLine extends StatelessWidget {
  const _FitLine(
    this.text, {
    required this.style,
    this.alignment = Alignment.center,
  });
  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, maxLines: 1, softWrap: false, style: style),
  );
}

/// Texto de até [maxLines] linhas que diminui para caber inteiro. Equilibra as
/// linhas para não sobrar uma palavra sozinha no fim, sem partir nenhuma.
class _FitText extends StatelessWidget {
  const _FitText(
    this.text, {
    required this.style,
    this.maxLines = 3,
    this.textAlign = TextAlign.center,
  });
  final String text;
  final TextStyle style;
  final int maxLines;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final base = DefaultTextStyle.of(context).style.merge(style);
      // Com mais quebras digitadas do que linhas, letra menor não resolve.
      final text = this.text.trim().split('\n').length > maxLines
          ? this.text.trim().split(RegExp(r'\s*\n\s*')).join(' ')
          : this.text;
      var size = base.fontSize!;
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
      );
      for (; size > 10; size -= 0.5) {
        painter
          ..text = TextSpan(
            text: text,
            style: base.copyWith(fontSize: size),
          )
          ..layout(maxWidth: constraints.maxWidth);
        if (!painter.didExceedMaxLines &&
            painter.minIntrinsicWidth <= constraints.maxWidth) {
          break;
        }
      }
      var width = constraints.maxWidth;
      final height = painter.height;
      final narrowest = math.max(
        constraints.maxWidth / 2,
        painter.minIntrinsicWidth.ceilToDouble(),
      );
      while (width - 4 >= narrowest) {
        painter.layout(maxWidth: width - 4);
        if (painter.didExceedMaxLines || painter.height > height) break;
        width -= 4;
      }
      painter.dispose();
      return SizedBox(
        width: width,
        child: Text(
          text,
          textAlign: textAlign,
          maxLines: maxLines,
          style: base.copyWith(fontSize: size),
        ),
      );
    },
  );
}

/// Textos do meio da arte, centrados no espaço que sobra. Se a altura não
/// bastar, o bloco inteiro diminui por igual.
class _FitBlock extends StatelessWidget {
  const _FitBlock({required this.children, this.alignment = Alignment.center});
  final List<Widget> children;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (_, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    ),
  );
}

String _weatherPillLabel(DayAdDraft draft) {
  final day = AdCopyBank.weekdayAbbr(draft.weekday).toUpperCase();
  if (draft.closed) return '$day • FECHADO';
  final temp = draft.temperatureC != null ? ' • ${draft.temperatureC}°C' : '';
  return '$day • ${draft.weather.badgeText.toUpperCase()}$temp';
}

Widget _brandMedallion({
  required double size,
  Color borderColor = const Color(0xFFE7C170),
}) => Container(
  width: size,
  height: size,
  padding: EdgeInsets.all(size * 0.08),
  decoration: BoxDecoration(
    color: const Color(0xFFFCF3EA),
    shape: BoxShape.circle,
    border: Border.all(color: borderColor, width: 2),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.18),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  ),
  child: ClipOval(
    child: Image.asset(
      'assets/logo.jpg',
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.wb_sunny_rounded, color: Color(0xFF4A1D0B)),
    ),
  ),
);

Widget _weatherChip({
  required DayAdDraft draft,
  required Color background,
  required Color foreground,
  Color? borderColor,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  decoration: BoxDecoration(
    color: background,
    borderRadius: BorderRadius.circular(20),
    border: borderColor == null ? null : Border.all(color: borderColor),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        draft.closed
            ? Icons.event_busy_rounded
            : weatherMoodIcon(draft.weather),
        size: 15,
        color: foreground,
      ),
      const SizedBox(width: 5),
      Flexible(
        child: _FitLine(
          _weatherPillLabel(draft),
          style: TextStyle(
            color: foreground,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ),
    ],
  ),
);

// ---------------------------------------------------------------------------
// 1. SOLAR DOURADO (vibrante, ensolarado, faixa branca + barra de contato)
// ---------------------------------------------------------------------------
class _SolarArt extends StatelessWidget {
  const _SolarArt({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF6D1B), Color(0xFFFF9E22), Color(0xFFFFD35C)],
          stops: [0.0, 0.54, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _SolarWavesPainter())),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isStory ? 34 : 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _weatherChip(
                  draft: draft,
                  background: const Color(0xFF3E1807).withValues(alpha: 0.22),
                  foreground: Colors.white,
                  borderColor: Colors.white.withValues(alpha: 0.35),
                ),
                SizedBox(height: isStory ? 22 : 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _brandMedallion(
                      size: isStory ? 66 : 48,
                      borderColor: Colors.white,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FitLine(
                            brand.brandName.toUpperCase(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isStory ? 28 : 21,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              shadows: const [
                                Shadow(
                                  color: Color(0x40000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          _FitLine(
                            brand.subtitle,
                            style: TextStyle(
                              fontFamily: 'DancingScript',
                              color: const Color(0xFFFFF8E8),
                              fontSize: isStory ? 25 : 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _FitBlock(
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: const Color(0xFF4A1D0B),
                          fontSize: isStory ? 15 : 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: isStory ? 10 : 4),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isStory ? 36 : 25,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                        shadows: const [
                          Shadow(
                            color: Color(0x454A1D0B),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                    if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _FitText(
                        draft.subheadline,
                        maxLines: 4,
                        style: const TextStyle(
                          color: Color(0xFF421908),
                          fontSize: 17,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 24 : 10),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: isStory ? 11 : 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x284A1D0B),
                              blurRadius: 14,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: 'DancingScript',
                            color: const Color(0xFF4A1D0B),
                            fontSize: isStory ? 27 : 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Builder(
                  builder: (_) {
                    final hasWhatsapp = brand.whatsapp.trim().isNotEmpty;
                    final secondary = [
                      if (brand.cleanInstagram.isNotEmpty) brand.cleanInstagram,
                      if (brand.cta.trim().isNotEmpty) brand.cta.trim(),
                    ].join('  •  ');
                    if (!hasWhatsapp && secondary.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: isStory ? 14 : 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F0E06),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          if (hasWhatsapp)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.chat_rounded,
                                  color: Color(0xFF4ADE80),
                                  size: 20,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: _FitLine(
                                    brand.whatsapp,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isStory ? 21 : 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (secondary.isNotEmpty) ...[
                            if (hasWhatsapp) const SizedBox(height: 3),
                            _FitLine(
                              secondary,
                              style: const TextStyle(
                                color: Color(0xFFF3CF82),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. BOUTIQUE CREME (identidade nova da logo: creme #FCF3EA, cacau e ouro)
// ---------------------------------------------------------------------------
class _BoutiqueArt extends StatelessWidget {
  const _BoutiqueArt({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFCF3EA), Color(0xFFFAF0E4), Color(0xFFF3E2CC)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _BoutiqueFramePainter())),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 28,
              vertical: isStory ? 34 : 18,
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: const Color(0xFFEED8B8),
                  foreground: const Color(0xFF4A1D0B),
                  borderColor: const Color(0xFFD29B3F),
                ),
                SizedBox(height: isStory ? 14 : 6),
                SizedBox(
                  height: isStory ? 132 : 84,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/logo.jpg',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Text(
                        brand.brandName,
                        style: const TextStyle(
                          color: Color(0xFF4A1D0B),
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isStory ? 12 : 4),
                _goldDivider(width: 140),
                _FitBlock(
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: const Color(0xFF9F6818),
                          fontSize: isStory ? 14.5 : 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                        ),
                      ),
                      SizedBox(height: isStory ? 10 : 4),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        color: const Color(0xFF4A1D0B),
                        fontSize: isStory ? 33 : 23,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _FitText(
                        draft.subheadline,
                        maxLines: 4,
                        style: const TextStyle(
                          color: Color(0xFF6E4730),
                          fontSize: 16.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 20 : 8),
                      _FitLine(
                        draft.highlight,
                        style: TextStyle(
                          fontFamily: 'DancingScript',
                          color: const Color(0xFF9F6818),
                          fontSize: isStory ? 30 : 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                if (brand.whatsapp.trim().isNotEmpty)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: isStory ? 10 : 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFAF3),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: const Color(0xFFD29B3F),
                        width: 1.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.chat_rounded,
                          color: Color(0xFF4A1D0B),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: _FitLine(
                            brand.whatsapp,
                            style: TextStyle(
                              color: const Color(0xFF4A1D0B),
                              fontSize: isStory ? 20 : 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Builder(
                  builder: (_) {
                    final footer = [
                      if (brand.cleanInstagram.isNotEmpty) brand.cleanInstagram,
                      if (brand.city.trim().isNotEmpty) brand.city.trim(),
                    ].join('  •  ');
                    if (footer.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: EdgeInsets.only(
                        top: brand.whatsapp.trim().isNotEmpty ? 8 : 0,
                      ),
                      child: _FitLine(
                        footer,
                        style: const TextStyle(
                          color: Color(0xFF6E4730),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. LUXO BLACK & GOLD (preto ônix, moldura dourada e estrelas de serviços)
// ---------------------------------------------------------------------------
class _BlackGoldArt extends StatelessWidget {
  const _BlackGoldArt({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final services = draft.showExtraServices
        ? brand.serviceList
        : const <String>[];
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.15,
          colors: [Color(0xFF23180F), Color(0xFF0E0B09), Color(0xFF060504)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BlackGoldFramePainter()),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 30,
              vertical: isStory ? 28 : 24,
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: const Color(0xFF281D11),
                  foreground: const Color(0xFFF3D282),
                  borderColor: const Color(0xFF9C7228),
                ),
                SizedBox(height: isStory ? 12 : 6),
                ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFFF0BE),
                      Color(0xFFE0B052),
                      Color(0xFFAE7A23),
                    ],
                  ).createShader(bounds),
                  child: _FitLine(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isStory ? 34 : 25,
                      height: 1.08,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.8,
                    ),
                  ),
                ),
                _FitLine(
                  brand.subtitle.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFFD8B268),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2.4,
                  ),
                ),
                SizedBox(height: isStory ? 8 : 5),
                _goldDivider(width: 150),
                _FitBlock(
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: const Color(0xFFE8C474),
                          fontSize: isStory ? 14.5 : 12.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                      SizedBox(height: isStory ? 6 : 3),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        color: const Color(0xFFFFF8EC),
                        fontSize: isStory
                            ? (services.isNotEmpty ? 28 : 31)
                            : 22,
                        height: 1.12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (services.isNotEmpty && isStory) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF1A130C,
                          ).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(
                              0xFF8F6722,
                            ).withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final item in services.take(4))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 16,
                                      color: Color(0xFFE7BF6A),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _FitLine(
                                        item,
                                        alignment: Alignment.centerLeft,
                                        style: const TextStyle(
                                          color: Color(0xFFFFF5E2),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else if (isStory &&
                        draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _FitText(
                        draft.subheadline,
                        maxLines: 4,
                        style: const TextStyle(
                          color: Color(0xFFD0BEAA),
                          fontSize: 16.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 10 : 6),
                      _FitLine(
                        draft.highlight,
                        style: TextStyle(
                          fontFamily: 'DancingScript',
                          color: const Color(0xFFF2CF7F),
                          fontSize: isStory ? 28 : 21,
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                _goldDivider(width: 110),
                SizedBox(height: isStory ? 7 : 4),
                if (brand.cleanInstagram.isNotEmpty)
                  _FitLine(
                    brand.cleanInstagram,
                    style: TextStyle(
                      color: const Color(0xFFFFF3DD),
                      fontSize: isStory ? 15 : 13.5,
                      letterSpacing: 0.4,
                    ),
                  ),
                if (brand.whatsapp.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.chat_rounded,
                        size: 18,
                        color: Color(0xFFE7BF6A),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: _FitLine(
                          brand.whatsapp,
                          style: TextStyle(
                            color: const Color(0xFFF3D282),
                            fontSize: isStory ? 20 : 16.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (brand.cta.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  _FitLine(
                    brand.cta,
                    style: TextStyle(
                      fontFamily: 'DancingScript',
                      color: Colors.white,
                      fontSize: isStory ? 23 : 17,
                      height: 1.12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. TROPICAL PÔR DO SOL (crepúsculo, folhagens, sol line-art + caixa cursiva)
// ---------------------------------------------------------------------------
class _TropicalArt extends StatelessWidget {
  const _TropicalArt({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final tagline = draft.highlight.trim().isNotEmpty
        ? draft.highlight
        : brand.subtitle;
    final taglineStyle = TextStyle(
      color: Colors.white,
      fontSize: isStory ? 24 : 17,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.3,
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1A242F),
            Color(0xFF4B2E22),
            Color(0xFFA6602A),
            Color(0xFF211610),
          ],
          stops: [0.0, 0.36, 0.72, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _TropicalSunPainter())),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 26,
              vertical: isStory ? 34 : 18,
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: Colors.black.withValues(alpha: 0.32),
                  foreground: const Color(0xFFF4D998),
                  borderColor: const Color(0xFFE4C076).withValues(alpha: 0.55),
                ),
                SizedBox(height: isStory ? 24 : 8),
                _FitText(
                  brand.brandName.toUpperCase(),
                  maxLines: isStory ? 2 : 1,
                  style: TextStyle(
                    color: const Color(0xFFEBD08E),
                    fontSize: isStory ? 41 : 26,
                    height: 1.0,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                    shadows: const [
                      Shadow(
                        color: Color(0x70000000),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (isStory)
                  _FitText(tagline, maxLines: 2, style: taglineStyle)
                else
                  _FitLine(tagline, style: taglineStyle),
                _FitBlock(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: isStory ? 20 : 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        border: Border.all(
                          color: const Color(0xFFE7C77E),
                          width: 1.8,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          if (draft.kicker.trim().isNotEmpty) ...[
                            _FitLine(
                              draft.kicker.toUpperCase(),
                              style: TextStyle(
                                color: const Color(0xFFF2D48E),
                                fontSize: isStory ? 13.5 : 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          _FitText(
                            draft.headline,
                            maxLines: isStory ? 4 : 3,
                            style: TextStyle(
                              fontFamily: 'DancingScript',
                              color: Colors.white,
                              fontSize: isStory ? 37 : 26,
                              height: 1.12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (isStory &&
                              draft.subheadline.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FitText(
                              draft.subheadline,
                              maxLines: 4,
                              style: const TextStyle(
                                color: Color(0xFFF6E8D5),
                                fontSize: 16,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                Builder(
                  builder: (_) {
                    final hasWhatsapp = brand.whatsapp.trim().isNotEmpty;
                    final hasInsta = brand.cleanInstagram.isNotEmpty;
                    final hasCta = brand.cta.trim().isNotEmpty;
                    final hasText = hasWhatsapp || hasInsta || hasCta;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _brandMedallion(size: isStory ? 44 : 34),
                        if (hasText) ...[
                          const SizedBox(width: 10),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (hasWhatsapp)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF25D366),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.chat_rounded,
                                          color: Colors.white,
                                          size: 13,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: _FitLine(
                                          brand.whatsapp,
                                          style: TextStyle(
                                            color: const Color(0xFFEBD08E),
                                            fontSize: isStory ? 20 : 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (hasInsta)
                                  _FitLine(
                                    brand.cleanInstagram,
                                    style: const TextStyle(
                                      color: Color(0xFFE5D2BC),
                                      fontSize: 13.5,
                                    ),
                                  )
                                else if (!hasWhatsapp && hasCta)
                                  _FitLine(
                                    brand.cta,
                                    style: const TextStyle(
                                      color: Color(0xFFE5D2BC),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. FOTO DO DIA (foto real da galeria/câmera ou fundo solar editorial glass)
// ---------------------------------------------------------------------------
class _PhotoDayArt extends StatelessWidget {
  const _PhotoDayArt({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final path = draft.photoPath;
    final photoFile = path == null ? null : File(path);
    final hasPhoto = photoFile != null && photoFile.existsSync();

    Widget fallbackBackground() => DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF5D2A11),
            Color(0xFFB56625),
            Color(0xFFE8A955),
            Color(0xFF3A1A0A),
          ],
        ),
      ),
      child: CustomPaint(painter: _BokehSunPainter()),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasPhoto)
          Image.file(
            photoFile,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallbackBackground(),
          )
        else
          fallbackBackground(),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: hasPhoto ? 0.45 : 0.18),
                Colors.black.withValues(alpha: hasPhoto ? 0.18 : 0.08),
                Colors.black.withValues(alpha: hasPhoto ? 0.72 : 0.55),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 22,
            vertical: isStory ? 32 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _brandMedallion(size: isStory ? 50 : 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FitLine(
                          brand.brandName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        _FitLine(
                          brand.cleanInstagram.isNotEmpty
                              ? brand.cleanInstagram
                              : brand.subtitle,
                          style: const TextStyle(
                            color: Color(0xFFF6DFB3),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _weatherChip(
                  draft: draft,
                  background: Colors.black.withValues(alpha: 0.42),
                  foreground: Colors.white,
                  borderColor: Colors.white.withValues(alpha: 0.35),
                ),
              ),
              _FitBlock(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(isStory ? 20 : 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1008).withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: const Color(0xFFEBC97B).withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (draft.kicker.trim().isNotEmpty) ...[
                          _FitLine(
                            draft.kicker.toUpperCase(),
                            style: TextStyle(
                              color: const Color(0xFFF2CE7A),
                              fontSize: isStory ? 13.5 : 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        _FitText(
                          draft.headline,
                          maxLines: isStory ? 4 : 3,
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isStory ? 29 : 21,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _FitText(
                            draft.subheadline,
                            textAlign: TextAlign.start,
                            maxLines: 4,
                            style: const TextStyle(
                              color: Color(0xFFEBD9C5),
                              fontSize: 15.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                        if (draft.highlight.trim().isNotEmpty) ...[
                          SizedBox(height: isStory ? 12 : 8),
                          _FitLine(
                            draft.highlight,
                            alignment: Alignment.centerLeft,
                            style: TextStyle(
                              color: const Color(0xFFF7DA95),
                              fontSize: isStory ? 17.5 : 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if (brand.whatsapp.trim().isNotEmpty) ...[
                          SizedBox(height: isStory ? 12 : 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7BA59),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.chat_rounded,
                                  size: 16,
                                  color: Color(0xFF331406),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: _FitLine(
                                    brand.whatsapp,
                                    style: const TextStyle(
                                      color: Color(0xFF331406),
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 6. ILUSTRADAS (praia, piscina, coqueiros, biquínis e itens de verão)
// ---------------------------------------------------------------------------

/// Cores e espaços de uma arte ilustrada. As margens abrem lugar para os
/// desenhos de [AdScenePainter] ficarem livres de texto.
class _SceneLook {
  const _SceneLook({
    required this.title,
    required this.kicker,
    required this.ink,
    required this.soft,
    required this.pill,
    required this.onPill,
    required this.chip,
    required this.onChip,
    required this.bar,
    this.card,
    this.story = EdgeInsets.zero,
    this.square = EdgeInsets.zero,
  });

  final Color title, kicker, ink, soft, pill, onPill, chip, onChip, bar;

  /// Cartão atrás dos textos, quando o desenho ocupa o fundo todo.
  final Color? card;
  final EdgeInsets story, square;
}

const _sceneLooks = {
  AdStyle.beach: _SceneLook(
    title: Color(0xFF9A3412),
    kicker: Color(0xFF9A3412),
    ink: Color(0xFF0B3C49),
    soft: Color(0xFF174D5A),
    pill: Color(0xFF0B3C49),
    onPill: Color(0xFFFFE9B8),
    chip: Color(0xCCFFFFFF),
    onChip: Color(0xFF0B3C49),
    bar: Color(0xFF0B3C49),
    story: EdgeInsets.only(bottom: 150),
    square: EdgeInsets.only(bottom: 80),
  ),
  AdStyle.pool: _SceneLook(
    title: Color(0xFFFFE27A),
    kicker: Color(0xFFFFE27A),
    ink: Colors.white,
    soft: Color(0xFFEFFCFF),
    pill: Color(0xFFFFE27A),
    onPill: Color(0xFF064457),
    chip: Color(0xCC064457),
    onChip: Colors.white,
    bar: Color(0xFF064457),
    story: EdgeInsets.only(bottom: 128),
    square: EdgeInsets.only(bottom: 66),
  ),
  AdStyle.palms: _SceneLook(
    title: Color(0xFFFFD37A),
    kicker: Color(0xFFFFD37A),
    ink: Color(0xFFFFF6E6),
    soft: Color(0xFFFFE9D6),
    pill: Color(0xFFFFD37A),
    onPill: Color(0xFF35124A),
    chip: Color(0x66000000),
    onChip: Color(0xFFFFE9C2),
    bar: Color(0xFF35124A),
    story: EdgeInsets.only(bottom: 172),
    square: EdgeInsets.only(bottom: 82),
  ),
  AdStyle.bikiniLine: _SceneLook(
    title: Color(0xFFB23A1E),
    kicker: Color(0xFFB23A1E),
    ink: Color(0xFF5A2310),
    soft: Color(0xFF6E3A24),
    pill: Color(0xFFC4452A),
    onPill: Colors.white,
    chip: Color(0xFF5A2310),
    onChip: Color(0xFFFFE9D2),
    bar: Color(0xFF5A2310),
    story: EdgeInsets.only(top: 160),
    square: EdgeInsets.only(top: 82),
  ),
  AdStyle.mannequin: _SceneLook(
    title: Color(0xFF9F4A1D),
    kicker: Color(0xFF9F4A1D),
    ink: Color(0xFF4A1D0B),
    soft: Color(0xFF6A3A22),
    pill: Color(0xFF4A1D0B),
    onPill: Color(0xFFFBE3C6),
    chip: Color(0xFFFFF8EF),
    onChip: Color(0xFF4A1D0B),
    bar: Color(0xFF4A1D0B),
    story: EdgeInsets.only(bottom: 178),
    square: EdgeInsets.only(right: 122),
  ),
  AdStyle.summer: _SceneLook(
    title: Color(0xFFB4470F),
    kicker: Color(0xFFB4470F),
    ink: Color(0xFF4A1D0B),
    soft: Color(0xFF6A3A22),
    pill: Color(0xFFF2A93B),
    onPill: Color(0xFF4A1D0B),
    chip: Color(0xFF4A1D0B),
    onChip: Color(0xFFFFE9C2),
    bar: Color(0xFF4A1D0B),
    card: Color(0xF2FFFCF4),
    story: EdgeInsets.only(top: 14, bottom: 92),
    square: EdgeInsets.only(top: 6, bottom: 12, left: 22, right: 22),
  ),
};

class _SceneArt extends StatelessWidget {
  const _SceneArt({
    required this.draft,
    required this.brand,
    required this.look,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final _SceneLook look;

  Widget _contactBar(bool isStory) {
    final hasWhatsapp = brand.whatsapp.trim().isNotEmpty;
    final secondary = brand.cleanInstagram.isNotEmpty
        ? brand.cleanInstagram
        : brand.cta.trim();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: isStory ? 9 : 6),
      decoration: BoxDecoration(
        color: look.bar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _brandMedallion(size: isStory ? 48 : 38),
          if (hasWhatsapp || secondary.isNotEmpty) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasWhatsapp)
                    _FitLine(
                      brand.whatsapp.trim(),
                      alignment: Alignment.centerLeft,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isStory ? 21 : 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  if (secondary.isNotEmpty)
                    _FitLine(
                      secondary,
                      alignment: Alignment.centerLeft,
                      style: TextStyle(
                        color: const Color(0xFFFFE3AE),
                        fontSize: isStory ? 14.5 : 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final space = isStory ? look.story : look.square;
    final narrow = space.horizontal > 100;
    final highlightStyle = TextStyle(
      fontFamily: 'DancingScript',
      color: look.onPill,
      fontSize: isStory ? 26 : 21,
      height: narrow ? 1.1 : null,
      fontWeight: FontWeight.w700,
    );
    final texts = _FitBlock(
      children: [
        if (draft.kicker.trim().isNotEmpty) ...[
          _FitText(
            draft.kicker.toUpperCase(),
            maxLines: narrow ? 2 : 1,
            style: TextStyle(
              color: look.kicker,
              fontSize: isStory ? 15 : 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          SizedBox(height: isStory ? 8 : 4),
        ],
        _FitText(
          draft.headline,
          maxLines: isStory || narrow ? 4 : 3,
          style: TextStyle(
            color: look.ink,
            fontSize: isStory ? 35 : 26,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (isStory && draft.subheadline.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _FitText(
            draft.subheadline,
            maxLines: 4,
            style: TextStyle(
              color: look.soft,
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (draft.highlight.trim().isNotEmpty) ...[
          SizedBox(height: isStory ? 16 : 9),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 18,
              vertical: isStory ? 8 : 5,
            ),
            decoration: BoxDecoration(
              color: look.pill,
              borderRadius: BorderRadius.circular(narrow ? 20 : 30),
            ),
            child: narrow
                ? _FitText(draft.highlight, maxLines: 2, style: highlightStyle)
                : _FitLine(draft.highlight, style: highlightStyle),
          ),
        ],
      ],
    );
    final brandName = _FitLine(
      brand.brandName,
      style: TextStyle(
        fontFamily: 'DancingScript',
        color: look.title,
        fontSize: isStory ? 36 : 26,
        height: 1.1,
        fontWeight: FontWeight.w700,
      ),
    );
    final content = Column(
      children: [
        brandName,
        SizedBox(height: isStory ? 6 : 2),
        texts,
      ],
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // Em camada própria, rolar a tela não refaz o desenho.
        RepaintBoundary(
          child: CustomPaint(painter: AdScenePainter(draft.style)),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isStory ? 22 : 18,
            vertical: isStory ? 26 : 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: _weatherChip(
                  draft: draft,
                  background: look.chip,
                  foreground: look.onChip,
                ),
              ),
              Expanded(
                child: Padding(
                  padding:
                      space + EdgeInsets.symmetric(vertical: isStory ? 10 : 5),
                  child: look.card == null
                      ? content
                      : Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isStory ? 18 : 14,
                            vertical: isStory ? 16 : 8,
                          ),
                          decoration: BoxDecoration(
                            color: look.card,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: content,
                        ),
                ),
              ),
              _contactBar(isStory),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _goldDivider({double width = 120}) => Container(
  width: width,
  height: 1.5,
  decoration: const BoxDecoration(
    gradient: LinearGradient(
      colors: [
        Colors.transparent,
        Color(0xFFE4B95D),
        Color(0xFFAE7A23),
        Color(0xFFE4B95D),
        Colors.transparent,
      ],
    ),
  ),
);

// ---------------------------------------------------------------------------
// CustomPainters vetoriais para acabamento editorial
// ---------------------------------------------------------------------------
class _SolarWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.75),
        radius: 0.85,
        colors: [
          Colors.white.withValues(alpha: 0.32),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glowPaint);

    final wave1 = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.64,
        size.width * 0.68,
        size.height * 0.75,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.81,
        size.width,
        size.height * 0.74,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      wave1,
      Paint()..color = const Color(0xFFFFF4D2).withValues(alpha: 0.22),
    );

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      size.width * 0.24,
      ringPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      size.width * 0.34,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BoutiqueFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = const Color(0xFFD29B3F).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(14, 14, size.width - 28, size.height - 28),
      const Radius.circular(24),
    );
    canvas.drawRRect(rect, borderPaint);

    final sunHalo = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.55),
        radius: 0.65,
        colors: [
          const Color(0xFFE7C170).withValues(alpha: 0.25),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sunHalo);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BlackGoldFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..color = const Color(0xFFD29E40).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final inner = Paint()
      ..color = const Color(0xFFD29E40).withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(14, 14, size.width - 28, size.height - 28),
        const Radius.circular(18),
      ),
      outer,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(20, 20, size.width - 40, size.height - 40),
        const Radius.circular(14),
      ),
      inner,
    );

    final dotPaint = Paint()..color = const Color(0xFFE7C170);
    canvas.drawCircle(Offset(14, size.height / 2), 3, dotPaint);
    canvas.drawCircle(Offset(size.width - 14, size.height / 2), 3, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TropicalSunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.17);
    final rayPaint = Paint()
      ..color = const Color(0xFFF3D48B).withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const rayCount = 16;
    for (var i = 0; i < rayCount; i++) {
      final angle = -math.pi + (math.pi * i / (rayCount - 1));
      final innerR = size.width * 0.14;
      final outerR = size.width * (i.isEven ? 0.32 : 0.24);
      canvas.drawLine(
        center + Offset(math.cos(angle) * innerR, math.sin(angle) * innerR),
        center + Offset(math.cos(angle) * outerR, math.sin(angle) * outerR),
        rayPaint,
      );
    }

    // Silhuetas tropicais sutis nos cantos superiores.
    final leafPaint = Paint()
      ..color = const Color(0xFF0E161B).withValues(alpha: 0.32);
    final leftFrond = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.04,
        size.width * 0.36,
        size.height * 0.14,
      )
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height * 0.12,
        0,
        size.height * 0.22,
      )
      ..close();
    final rightFrond = Path()
      ..moveTo(size.width, 0)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.04,
        size.width * 0.64,
        size.height * 0.14,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.12,
        size.width,
        size.height * 0.22,
      )
      ..close();
    canvas.drawPath(leftFrond, leafPaint);
    canvas.drawPath(rightFrond, leafPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BokehSunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final specs = [
      (0.18, 0.24, 0.22, 0.16),
      (0.82, 0.20, 0.28, 0.18),
      (0.75, 0.56, 0.18, 0.12),
      (0.24, 0.64, 0.26, 0.10),
    ];
    for (final (x, y, r, alpha) in specs) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        size.width * r,
        Paint()..color = const Color(0xFFFFE5A3).withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
