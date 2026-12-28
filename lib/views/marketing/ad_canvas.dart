import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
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

/// Áreas tocáveis na prévia interativa do editor.
enum AdCanvasTapTarget {
  texts,
  weather,
  brand,
  photo,
  secondPhoto,
  extras,
}

/// Callback para gestos diretos de pinça (zoom) e arrasto (enquadramento) na foto.
typedef AdPhotoTransformCallback =
    void Function({
      required bool secondPhoto,
      required double zoom,
      required double alignX,
      required double alignY,
      required bool commit,
    });

/// Renderiza a arte do anúncio em proporção exata (9:16, 4:5 ou 1:1) sobre uma
/// tela lógica fixa de 360×640, 360×450 ou 360×360, escalando perfeitamente
/// tanto para miniaturas quanto para exportação PNG em 1080px.
class AdCanvas extends StatelessWidget {
  const AdCanvas({
    super.key,
    required this.draft,
    required this.brand,
    this.borderRadius = 0,
    this.onTapTarget,
    this.onPhotoTransform,
  });

  final DayAdDraft draft;
  final BrandProfile brand;
  final double borderRadius;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;
  final AdPhotoTransformCallback? onPhotoTransform;

  @override
  Widget build(BuildContext context) {
    final logicalSize = switch (draft.format) {
      AdFormat.story => const Size(360, 640),
      AdFormat.portrait => const Size(360, 450),
      AdFormat.square => const Size(360, 360),
    };

    return AspectRatio(
      aspectRatio: draft.format.aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compactPreview =
              constraints.hasBoundedWidth && constraints.maxWidth < 150;
          Widget art = SizedBox(
            width: logicalSize.width,
            height: logicalSize.height,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.noScaling),
              child: _AdArtworkDispatcher(
                draft: draft,
                brand: brand,
                compactPreview: compactPreview,
                onTapTarget: onTapTarget,
                onPhotoTransform: onPhotoTransform,
              ),
            ),
          );

          art = FittedBox(fit: BoxFit.contain, child: art);

          return ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: art,
          );
        },
      ),
    );
  }
}

class _AdArtworkDispatcher extends StatelessWidget {
  const _AdArtworkDispatcher({
    required this.draft,
    required this.brand,
    this.compactPreview = false,
    this.onTapTarget,
    this.onPhotoTransform,
  });

  final DayAdDraft draft;
  final BrandProfile brand;
  final bool compactPreview;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;
  final AdPhotoTransformCallback? onPhotoTransform;

  @override
  Widget build(BuildContext context) => switch (draft.style) {
    AdStyle.editorial => _EditorialArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.solar => _SolarArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.boutique => _BoutiqueArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.blackGold => _BlackGoldArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.tropical => _TropicalArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.photoDay => _PhotoDayArt(
      draft: draft,
      brand: brand,
      compactPreview: compactPreview,
      onTapTarget: onTapTarget,
      onPhotoTransform: onPhotoTransform,
    ),
    AdStyle.polaroid => _PolaroidArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
      onPhotoTransform: onPhotoTransform,
    ),
    AdStyle.schedule => _ScheduleArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.packages => _PackagesArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.careGuide => _CareGuideArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    AdStyle.testimonial => _TestimonialArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
    _ => _SceneArt(
      draft: draft,
      brand: brand,
      onTapTarget: onTapTarget,
    ),
  };
}

// ---------------------------------------------------------------------------
// Sistema de Paletas e Tipografia
// ---------------------------------------------------------------------------

class _ArtColors {
  const _ArtColors({
    required this.bg,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.pillBg,
    required this.pillFg,
    required this.chipBg,
    required this.chipFg,
    required this.chipBorder,
    required this.barBg,
    required this.barFg,
    required this.barAccent,
    required this.cardBg,
    required this.cardBorder,
    required this.isDark,
  });

  final List<Color> bg;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color pillBg;
  final Color pillFg;
  final Color chipBg;
  final Color chipFg;
  final Color chipBorder;
  final Color barBg;
  final Color barFg;
  final Color barAccent;
  final Color cardBg;
  final Color cardBorder;
  final bool isDark;

  static _ArtColors fromPalette(AdPalette palette, {_ArtColors? fallback}) {
    switch (palette) {
      case AdPalette.auto:
        return fallback ?? champagneTheme;
      case AdPalette.champagne:
        return champagneTheme;
      case AdPalette.blackGold:
        return blackGoldTheme;
      case AdPalette.terracotta:
        return const _ArtColors(
          bg: [Color(0xFF7D3215), Color(0xFFA84D24), Color(0xFF56200B)],
          ink: Color(0xFFFFF8EE),
          muted: Color(0xFFF3DEC8),
          accent: Color(0xFFF6D286),
          pillBg: Color(0xFFF6D286),
          pillFg: Color(0xFF421807),
          chipBg: Color(0x4D2A0D04),
          chipFg: Color(0xFFFFF3DC),
          chipBorder: Color(0x88F6D286),
          barBg: Color(0xFF2B1005),
          barFg: Colors.white,
          barAccent: Color(0xFFF6D286),
          cardBg: Color(0x552E1106),
          cardBorder: Color(0x80F6D286),
          isDark: true,
        );
      case AdPalette.cacao:
        return const _ArtColors(
          bg: [Color(0xFF331B0F), Color(0xFF231108), Color(0xFF140904)],
          ink: Color(0xFFFFF6EA),
          muted: Color(0xFFE0C8B0),
          accent: Color(0xFFE5B869),
          pillBg: Color(0xFFE5B869),
          pillFg: Color(0xFF281308),
          chipBg: Color(0x59140904),
          chipFg: Color(0xFFF6D694),
          chipBorder: Color(0x80C89646),
          barBg: Color(0xFF120804),
          barFg: Color(0xFFFFF6EA),
          barAccent: Color(0xFFE5B869),
          cardBg: Color(0x661C0D06),
          cardBorder: Color(0x75D6A554),
          isDark: true,
        );
      case AdPalette.roseGold:
        return const _ArtColors(
          bg: [Color(0xFFFCF4F1), Color(0xFFF6E4DD), Color(0xFFEBD2C8)],
          ink: Color(0xFF4A1F23),
          muted: Color(0xFF754549),
          accent: Color(0xFFA85D4E),
          pillBg: Color(0xFF4A1F23),
          pillFg: Color(0xFFFFF4F0),
          chipBg: Color(0xCCF5DFD7),
          chipFg: Color(0xFF4A1F23),
          chipBorder: Color(0xFFB97768),
          barBg: Color(0xFF4A1F23),
          barFg: Colors.white,
          barAccent: Color(0xFFF4CBBF),
          cardBg: Color(0xD9FFF9F7),
          cardBorder: Color(0x99C48272),
          isDark: false,
        );
      case AdPalette.resortBlue:
        return const _ArtColors(
          bg: [Color(0xFF0A3746), Color(0xFF105063), Color(0xFF072631)],
          ink: Color(0xFFFFF9EF),
          muted: Color(0xFFD6ECF2),
          accent: Color(0xFFF0C975),
          pillBg: Color(0xFFF0C975),
          pillFg: Color(0xFF072A36),
          chipBg: Color(0x55041B24),
          chipFg: Color(0xFFF7DC9C),
          chipBorder: Color(0x80F0C975),
          barBg: Color(0xFF06212B),
          barFg: Colors.white,
          barAccent: Color(0xFFF0C975),
          cardBg: Color(0x5906222C),
          cardBorder: Color(0x75F0C975),
          isDark: true,
        );
    }
  }

  static const champagneTheme = _ArtColors(
    bg: [Color(0xFFFDF7F0), Color(0xFFF8EDE0), Color(0xFFEEDCC5)],
    ink: Color(0xFF3E190A),
    muted: Color(0xFF6B4631),
    accent: Color(0xFF9F6A1A),
    pillBg: Color(0xFF3E190A),
    pillFg: Color(0xFFFBE7C6),
    chipBg: Color(0xCCEEDAC0),
    chipFg: Color(0xFF3E190A),
    chipBorder: Color(0xFFC9953C),
    barBg: Color(0xFF3E190A),
    barFg: Colors.white,
    barAccent: Color(0xFFF3D18A),
    cardBg: Color(0xE6FFFCF7),
    cardBorder: Color(0x88CFA04E),
    isDark: false,
  );

  static const blackGoldTheme = _ArtColors(
    bg: [Color(0xFF22170F), Color(0xFF0E0B09), Color(0xFF060504)],
    ink: Color(0xFFFFF8EC),
    muted: Color(0xFFD6C3AE),
    accent: Color(0xFFE7C06D),
    pillBg: Color(0xFFE5BA61),
    pillFg: Color(0xFF1D1208),
    chipBg: Color(0xFF251B10),
    chipFg: Color(0xFFF3D282),
    chipBorder: Color(0xFF9C7228),
    barBg: Color(0xFF1A120B),
    barFg: Color(0xFFFFF6E5),
    barAccent: Color(0xFFE7C06D),
    cardBg: Color(0xCC18110B),
    cardBorder: Color(0x999C7228),
    isDark: true,
  );
}

class _ArtFonts {
  const _ArtFonts({
    this.headlineFamily,
    this.brandFamily,
    this.highlightFamily,
    this.headlineWeight = FontWeight.w800,
    this.headlineItalic = false,
  });

  final String? headlineFamily;
  final String? brandFamily;
  final String? highlightFamily;
  final FontWeight headlineWeight;
  final bool headlineItalic;

  static _ArtFonts resolve(
    AdFontPair pair, {
    _ArtFonts fallback = const _ArtFonts(
      headlineFamily: 'EditorialSerif',
      brandFamily: 'EditorialSerif',
      headlineWeight: FontWeight.w700,
    ),
  }) => switch (pair) {
    AdFontPair.auto => fallback,
    AdFontPair.editorial => const _ArtFonts(
      headlineFamily: 'EditorialSerif',
      brandFamily: 'EditorialSerif',
      highlightFamily: 'EditorialSerif',
      headlineWeight: FontWeight.w700,
    ),
    AdFontPair.modern => const _ArtFonts(
      headlineWeight: FontWeight.w900,
    ),
    AdFontPair.signature => const _ArtFonts(
      headlineFamily: 'EditorialSerif',
      brandFamily: 'DancingScript',
      highlightFamily: 'DancingScript',
      headlineWeight: FontWeight.w700,
    ),
  };
}

Alignment _resolveBlockAlignment(
  AdTextPosition pos, {
  Alignment fallback = Alignment.center,
}) => switch (pos) {
  AdTextPosition.auto => fallback,
  AdTextPosition.top => Alignment.topCenter,
  AdTextPosition.center => Alignment.center,
  AdTextPosition.bottom => Alignment.bottomCenter,
};

Widget _tappable(
  Widget child,
  ValueChanged<AdCanvasTapTarget>? onTap,
  AdCanvasTapTarget target,
) {
  if (onTap == null) return child;
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => onTap(target),
    child: child,
  );
}

// ---------------------------------------------------------------------------
// Widgets de texto elásticos (nunca cortam nem partem palavras ao meio)
// ---------------------------------------------------------------------------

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

class _FitBlock extends StatelessWidget {
  const _FitBlock({
    required this.children,
    this.alignment = Alignment.center,
    this.onTap,
  });
  final List<Widget> children;
  final Alignment alignment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget inner = Column(mainAxisSize: MainAxisSize.min, children: children);
    if (onTap != null) {
      inner = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: inner,
        ),
      );
    }
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: LayoutBuilder(
          builder: (_, constraints) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: SizedBox(
              width: constraints.maxWidth,
              child: inner,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Componentes Visuais Compartilhados (Logo, Clima, Preço, Serviços, Foto)
// ---------------------------------------------------------------------------

String _weatherPillLabel(DayAdDraft draft) {
  final day = AdCopyBank.weekdayAbbr(draft.weekday).toUpperCase();
  if (draft.closed) return '$day • FECHADO';
  final temp = draft.temperatureC != null ? ' • ${draft.temperatureC}°C' : '';
  if (draft.isCustom) return '${draft.weather.badgeText.toUpperCase()}$temp';
  return '$day • ${draft.weather.badgeText.toUpperCase()}$temp';
}

Widget _brandLogoImage(BrandProfile brand, {BoxFit fit = BoxFit.cover}) {
  final custom = brand.logoPath;
  if (custom != null && custom.trim().isNotEmpty) {
    final file = File(custom);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: fit,
        errorBuilder: (_, __, ___) => _defaultLogoAsset(fit: fit),
      );
    }
  }
  return _defaultLogoAsset(fit: fit);
}

Widget _defaultLogoAsset({BoxFit fit = BoxFit.cover}) => Image.asset(
  'assets/logo.jpg',
  fit: fit,
  errorBuilder: (_, __, ___) =>
      const Icon(Icons.wb_sunny_rounded, color: Color(0xFF4A1D0B)),
);

Widget _brandMedallion({
  required BrandProfile brand,
  required double size,
  Color borderColor = const Color(0xFFE7C170),
}) => Container(
  width: size,
  height: size,
  padding: EdgeInsets.all(size * 0.07),
  decoration: BoxDecoration(
    color: const Color(0xFFFCF3EA),
    shape: BoxShape.circle,
    border: Border.all(color: borderColor, width: 1.8),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.16),
        blurRadius: 10,
        offset: const Offset(0, 3),
      ),
    ],
  ),
  child: ClipOval(child: _brandLogoImage(brand, fit: BoxFit.contain)),
);

Widget _weatherChip({
  required DayAdDraft draft,
  required Color background,
  required Color foreground,
  Color? borderColor,
  ValueChanged<AdCanvasTapTarget>? onTapTarget,
}) {
  if (!draft.showWeather && !draft.closed) return const SizedBox.shrink();
  return _tappable(
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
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
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: _FitLine(
              _weatherPillLabel(draft),
              style: TextStyle(
                color: foreground,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    ),
    onTapTarget,
    AdCanvasTapTarget.weather,
  );
}

Widget _priceRibbon({
  required String text,
  required Color bg,
  required Color fg,
  required bool compact,
  bool closed = false,
  ValueChanged<AdCanvasTapTarget>? onTapTarget,
}) {
  if (closed || text.trim().isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: EdgeInsets.only(top: compact ? 6 : 10),
    child: _tappable(
      Container(
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [bg, Color.lerp(bg, Colors.white, 0.18)!],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sell_outlined, size: compact ? 13 : 15, color: fg),
            const SizedBox(width: 5),
            Flexible(
              child: _FitLine(
                text.trim().toUpperCase(),
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 12 : 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
      ),
      onTapTarget,
      AdCanvasTapTarget.extras,
    ),
  );
}

Widget _servicesBox({
  required List<String> services,
  required Color bg,
  required Color border,
  required Color starColor,
  required Color textColor,
  bool compact = false,
  bool closed = false,
}) {
  if (closed || services.isEmpty) return const SizedBox.shrink();
  return Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(
      horizontal: 14,
      vertical: compact ? 6 : 8,
    ),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in services.take(compact ? 3 : 4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(Icons.star_rounded, size: 16, color: starColor),
                const SizedBox(width: 8),
                Expanded(
                  child: _FitLine(
                    item,
                    alignment: Alignment.centerLeft,
                    style: TextStyle(
                      color: textColor,
                      fontSize: compact ? 14 : 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

Widget _luxuryContactFooter({
  required DayAdDraft draft,
  required BrandProfile brand,
  required _ArtColors colors,
  required bool compact,
  bool includeMedallion = false,
  ValueChanged<AdCanvasTapTarget>? onTapTarget,
}) {
  if (!draft.showContacts) return const SizedBox.shrink();
  final hasWhatsapp = brand.whatsapp.trim().isNotEmpty;
  final secondary = [
    if (brand.cleanInstagram.isNotEmpty) brand.cleanInstagram,
    if (brand.cta.trim().isNotEmpty) brand.cta.trim(),
  ].join('  •  ');
  if (!hasWhatsapp && secondary.isEmpty && !(includeMedallion && draft.showLogo)) {
    return const SizedBox.shrink();
  }
  return _tappable(
    Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: compact ? 7 : 10,
      ),
      decoration: BoxDecoration(
        color: colors.barBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.barAccent.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (includeMedallion && draft.showLogo) ...[
            _brandMedallion(
              brand: brand,
              size: compact ? 36 : 44,
              borderColor: colors.barAccent,
            ),
            if (hasWhatsapp || secondary.isNotEmpty) const SizedBox(width: 10),
          ],
          if (hasWhatsapp || secondary.isNotEmpty)
            Flexible(
              child: Column(
                crossAxisAlignment: includeMedallion && draft.showLogo
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasWhatsapp)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_rounded,
                          color: colors.barAccent,
                          size: compact ? 16 : 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: _FitLine(
                            brand.whatsapp.trim(),
                            alignment: includeMedallion && draft.showLogo
                                ? Alignment.centerLeft
                                : Alignment.center,
                            style: TextStyle(
                              color: colors.barFg,
                              fontSize: compact ? 16.5 : 19.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (secondary.isNotEmpty) ...[
                    if (hasWhatsapp) const SizedBox(height: 2),
                    _FitLine(
                      secondary,
                      alignment: includeMedallion && draft.showLogo
                          ? Alignment.centerLeft
                          : Alignment.center,
                      style: TextStyle(
                        color: colors.barAccent,
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    ),
    onTapTarget,
    AdCanvasTapTarget.brand,
  );
}

Widget _goldDivider({
  double width = 120,
  Color color = const Color(0xFFE4B95D),
}) => Container(
  width: width,
  height: 1.4,
  decoration: BoxDecoration(
    gradient: LinearGradient(
      colors: [
        Colors.transparent,
        color,
        Color.lerp(color, Colors.black, 0.22)!,
        color,
        Colors.transparent,
      ],
    ),
  ),
);

/// Superfície interativa para arrastar e dar zoom com pinça direto na foto.
class _InteractivePhotoSurface extends StatefulWidget {
  const _InteractivePhotoSurface({
    required this.child,
    required this.secondPhoto,
    required this.zoom,
    required this.alignX,
    required this.alignY,
    required this.target,
    this.onTapTarget,
    this.onPhotoTransform,
  });

  final Widget child;
  final bool secondPhoto;
  final double zoom;
  final double alignX;
  final double alignY;
  final AdCanvasTapTarget target;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;
  final AdPhotoTransformCallback? onPhotoTransform;

  @override
  State<_InteractivePhotoSurface> createState() =>
      _InteractivePhotoSurfaceState();
}

class _InteractivePhotoSurfaceState extends State<_InteractivePhotoSurface> {
  double _startZoom = 1.0;
  double _curZoom = 1.0;
  double _curX = 0.0;
  double _curY = 0.0;
  Offset _lastLocalFocal = Offset.zero;
  bool _dirty = false;

  void _commitIfDirty(AdPhotoTransformCallback transform) {
    if (!_dirty) return;
    _dirty = false;
    transform(
      secondPhoto: widget.secondPhoto,
      zoom: _curZoom,
      alignX: _curX,
      alignY: _curY,
      commit: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final transform = widget.onPhotoTransform;
    if (transform == null) {
      return _tappable(widget.child, widget.onTapTarget, widget.target);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth <= 1 ? 180.0 : constraints.maxWidth;
        final height =
            constraints.maxHeight <= 1 ? 180.0 : constraints.maxHeight;
        return Listener(
          onPointerCancel: (_) => _commitIfDirty(transform),
          child: MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTapTarget == null
                  ? null
                  : () => widget.onTapTarget!(widget.target),
              onDoubleTap: () {
                _dirty = false;
                final hasOffset =
                    widget.zoom > 1.05 ||
                    widget.alignX.abs() > 0.05 ||
                    widget.alignY.abs() > 0.05;
                transform(
                  secondPhoto: widget.secondPhoto,
                  zoom: hasOffset ? 1.0 : 1.45,
                  alignX: 0.0,
                  alignY: 0.0,
                  commit: true,
                );
              },
              onScaleStart: (details) {
                _startZoom = widget.zoom;
                _curZoom = widget.zoom;
                _curX = widget.alignX;
                _curY = widget.alignY;
                _lastLocalFocal = details.localFocalPoint;
                _dirty = false;
              },
              onScaleUpdate: (details) {
                final localDelta = details.localFocalPoint - _lastLocalFocal;
                _lastLocalFocal = details.localFocalPoint;
                final nextZoom = (_startZoom * details.scale).clamp(1.0, 2.6);
                final nextX =
                    (_curX - (localDelta.dx / (width * 0.45)) / nextZoom)
                        .clamp(-1.0, 1.0);
                final nextY =
                    (_curY - (localDelta.dy / (height * 0.45)) / nextZoom)
                        .clamp(-1.0, 1.0);
                if ((nextZoom - _curZoom).abs() > 0.003 ||
                    (nextX - _curX).abs() > 0.003 ||
                    (nextY - _curY).abs() > 0.003) {
                  _curZoom = nextZoom;
                  _curX = nextX;
                  _curY = nextY;
                  _dirty = true;
                  transform(
                    secondPhoto: widget.secondPhoto,
                    zoom: nextZoom,
                    alignX: nextX,
                    alignY: nextY,
                    commit: false,
                  );
                }
              },
              onScaleEnd: (_) => _commitIfDirty(transform),
              child: widget.child,
            ),
          ),
        );
      },
    );
  }
}

/// Fotografia com suporte a zoom, enquadramento (pan), filtro quente dourado e
/// fallback elegante para galeria interna ou gradiente bokeh.
class _FramedPhoto extends StatelessWidget {
  const _FramedPhoto({
    required this.photoPath,
    required this.defaultAsset,
    this.zoom = 1.0,
    this.alignX = 0.0,
    this.alignY = 0.0,
    this.warmth = 0.16,
  });

  final String? photoPath;
  final String defaultAsset;
  final double zoom;
  final double alignX;
  final double alignY;
  final double warmth;

  Widget _fallback() => DecoratedBox(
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

  @override
  Widget build(BuildContext context) {
    final align = Alignment(alignX.clamp(-1.0, 1.0), alignY.clamp(-1.0, 1.0));
    final assetRef = CuratedPhoto.assetPathFromRef(photoPath);
    Widget image;
    if (assetRef != null) {
      image = Image.asset(
        assetRef,
        fit: BoxFit.cover,
        alignment: align,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else if (photoPath != null && photoPath!.trim().isNotEmpty) {
      image = Image.file(
        File(photoPath!),
        fit: BoxFit.cover,
        alignment: align,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else {
      image = Image.asset(
        defaultAsset,
        fit: BoxFit.cover,
        alignment: align,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.scale(
            scale: zoom.clamp(1.0, 2.6),
            alignment: align,
            child: image,
          ),
          if (warmth > 0.01)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFFFFB84D).withValues(alpha: warmth * 0.42),
                    const Color(0xFFC86D1F).withValues(alpha: warmth * 0.34),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. CAPA EDITORIAL (Novo: estilo revista Vogue / serifa de luxo)
// ---------------------------------------------------------------------------
class _EditorialArt extends StatelessWidget {
  const _EditorialArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isSquare = draft.format == AdFormat.square;
    final isStory = draft.format == AdFormat.story;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFFFCF7F0), Color(0xFFF5E9DA), Color(0xFFEAD7BE)],
        ink: Color(0xFF2D140A),
        muted: Color(0xFF664635),
        accent: Color(0xFFA67321),
        pillBg: Color(0xFF2D140A),
        pillFg: Color(0xFFF9E6C3),
        chipBg: Color(0xCCF2E1C9),
        chipFg: Color(0xFF2D140A),
        chipBorder: Color(0xFFC69749),
        barBg: Color(0xFF2D140A),
        barFg: Color(0xFFFFF8EE),
        barAccent: Color(0xFFE8C478),
        cardBg: Color(0xCCFFFCF7),
        cardBorder: Color(0x80C69749),
        isDark: false,
      ),
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        brandFamily: 'EditorialSerif',
        highlightFamily: 'EditorialSerif',
        headlineWeight: FontWeight.w700,
      ),
    );
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _EditorialMagazineFramePainter(colors.accent),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 26,
              vertical: isStory ? 30 : (isSquare ? 16 : 22),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 14 : 6),
                _tappable(
                  Column(
                    children: [
                      if (draft.showLogo) ...[
                        _brandMedallion(
                          brand: brand,
                          size: isStory ? 54 : (isSquare ? 36 : 44),
                          borderColor: colors.accent,
                        ),
                        SizedBox(height: isStory ? 8 : 4),
                      ],
                      _FitLine(
                        brand.brandName.toUpperCase(),
                        style: TextStyle(
                          fontFamily: fonts.brandFamily,
                          color: colors.ink,
                          fontSize: isStory ? 30 : (isSquare ? 21 : 25),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3.0,
                        ),
                      ),
                      if (brand.subtitle.trim().isNotEmpty)
                        _FitLine(
                          brand.subtitle.toUpperCase(),
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: isSquare ? 10.5 : 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.4,
                          ),
                        ),
                    ],
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                SizedBox(height: isStory ? 10 : 5),
                _goldDivider(width: 148, color: colors.accent),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 13.5 : 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                        ),
                      ),
                      SizedBox(height: isStory ? 10 : 4),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory ? 35 : (isSquare ? 23 : 28),
                        height: 1.12,
                        fontWeight: fonts.headlineWeight,
                      ),
                    ),
                    if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 12 : 8),
                      _FitText(
                        draft.subheadline,
                        maxLines: isStory ? 4 : 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 16.5 : 15,
                          height: 1.36,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    _priceRibbon(
                      text: draft.priceTag,
                      bg: colors.accent,
                      fg: colors.isDark ? const Color(0xFF1E1106) : Colors.white,
                      compact: !isStory,
                      closed: draft.closed,
                      onTapTarget: onTapTarget,
                    ),
                    if (services.isNotEmpty && !isSquare) ...[
                      const SizedBox(height: 10),
                      _servicesBox(
                        services: services,
                        bg: colors.cardBg,
                        border: colors.cardBorder,
                        starColor: colors.accent,
                        textColor: colors.ink,
                        compact: !isStory,
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 18 : 8),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: isStory ? 9 : 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.65),
                          ),
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            fontStyle: fonts.highlightFamily == 'EditorialSerif'
                                ? FontStyle.italic
                                : FontStyle.normal,
                            color: colors.pillFg,
                            fontSize: isStory ? 21 : 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  onTapTarget: onTapTarget,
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
// 2. SOLAR DOURADO (Refinado: brilho âmbar, ondas de luz e tipografia forte)
// ---------------------------------------------------------------------------
class _SolarArt extends StatelessWidget {
  const _SolarArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFFDF5B13), Color(0xFFF5931E), Color(0xFFFFCF56)],
        ink: Colors.white,
        muted: Color(0xFF421908),
        accent: Color(0xFF4A1D0B),
        pillBg: Colors.white,
        pillFg: Color(0xFF4A1D0B),
        chipBg: Color(0x383E1807),
        chipFg: Colors.white,
        chipBorder: Color(0x59FFFFFF),
        barBg: Color(0xFF1F0E06),
        barFg: Colors.white,
        barAccent: Color(0xFFF3CF82),
        cardBg: Color(0x33FFFFFF),
        cardBorder: Color(0x66FFFFFF),
        isDark: false,
      ),
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        highlightFamily: 'DancingScript',
        headlineWeight: FontWeight.w900,
      ),
    );
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors.bg,
          stops: const [0.0, 0.54, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _SolarWavesPainter())),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isStory ? 32 : (isSquare ? 16 : 22),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 18 : 8),
                _tappable(
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (draft.showLogo) ...[
                        _brandMedallion(
                          brand: brand,
                          size: isStory ? 62 : 44,
                          borderColor: Colors.white,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Flexible(
                        child: Column(
                          crossAxisAlignment: draft.showLogo
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: [
                            _FitLine(
                              brand.brandName.toUpperCase(),
                              style: TextStyle(
                                fontFamily: fonts.brandFamily,
                                color: colors.ink,
                                fontSize: isStory ? 27 : 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            if (brand.subtitle.trim().isNotEmpty)
                              _FitLine(
                                brand.subtitle,
                                style: TextStyle(
                                  fontFamily:
                                      fonts.highlightFamily ?? 'DancingScript',
                                  color: colors.ink.withValues(alpha: 0.92),
                                  fontSize: isStory ? 23 : 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 14.5 : 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                        ),
                      ),
                      SizedBox(height: isStory ? 9 : 4),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory ? 35 : (isSquare ? 24 : 28),
                        height: 1.12,
                        fontWeight: fonts.headlineWeight,
                        shadows: const [
                          Shadow(
                            color: Color(0x383A1405),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _FitText(
                        draft.subheadline,
                        maxLines: isStory ? 4 : 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 16.5 : 15,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    _priceRibbon(
                      text: draft.priceTag,
                      bg: colors.barBg,
                      fg: colors.barAccent,
                      compact: !isStory,
                      closed: draft.closed,
                      onTapTarget: onTapTarget,
                    ),
                    if (services.isNotEmpty && !isSquare) ...[
                      const SizedBox(height: 10),
                      _servicesBox(
                        services: services,
                        bg: colors.barBg.withValues(alpha: 0.78),
                        border: colors.barAccent.withValues(alpha: 0.45),
                        starColor: colors.barAccent,
                        textColor: Colors.white,
                        compact: !isStory,
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 20 : 9),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: isStory ? 10 : 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x264A1D0B),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            color: colors.pillFg,
                            fontSize: isStory ? 25 : 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  onTapTarget: onTapTarget,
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
// 3. BOUTIQUE CREME (Identidade creme #FCF3EA, cacau e ouro)
// ---------------------------------------------------------------------------
class _BoutiqueArt extends StatelessWidget {
  const _BoutiqueArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: _ArtColors.champagneTheme,
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        highlightFamily: 'DancingScript',
        headlineWeight: FontWeight.w700,
      ),
    );
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BoutiqueFramePainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 28,
              vertical: isStory ? 32 : (isSquare ? 16 : 22),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 12 : 6),
                _tappable(
                  Column(
                    children: [
                      if (draft.showLogo)
                        SizedBox(
                          height: isStory ? 118 : (isSquare ? 68 : 88),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: _brandLogoImage(brand, fit: BoxFit.contain),
                          ),
                        )
                      else
                        _FitLine(
                          brand.brandName.toUpperCase(),
                          style: TextStyle(
                            fontFamily: fonts.brandFamily ?? 'EditorialSerif',
                            color: colors.ink,
                            fontSize: isStory ? 30 : 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.0,
                          ),
                        ),
                    ],
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                SizedBox(height: isStory ? 10 : 4),
                _goldDivider(width: 140, color: colors.accent),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 14 : 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      SizedBox(height: isStory ? 9 : 4),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 4 : 3,
                      style: TextStyle(
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory ? 33 : (isSquare ? 23 : 27),
                        height: 1.14,
                        fontWeight: fonts.headlineWeight,
                      ),
                    ),
                    if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _FitText(
                        draft.subheadline,
                        maxLines: isStory ? 4 : 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 16 : 14.5,
                          height: 1.38,
                        ),
                      ),
                    ],
                    _priceRibbon(
                      text: draft.priceTag,
                      bg: colors.pillBg,
                      fg: colors.pillFg,
                      compact: !isStory,
                      closed: draft.closed,
                      onTapTarget: onTapTarget,
                    ),
                    if (services.isNotEmpty && !isSquare) ...[
                      const SizedBox(height: 10),
                      _servicesBox(
                        services: services,
                        bg: colors.cardBg,
                        border: colors.cardBorder,
                        starColor: colors.accent,
                        textColor: colors.ink,
                        compact: !isStory,
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 16 : 8),
                      _FitLine(
                        draft.highlight,
                        style: TextStyle(
                          fontFamily: fonts.highlightFamily,
                          color: colors.accent,
                          fontSize: isStory ? 29 : 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                if (draft.showContacts) ...[
                  if (brand.whatsapp.trim().isNotEmpty)
                    _tappable(
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: isStory ? 9 : 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.cardBg,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: colors.accent, width: 1.6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_rounded,
                              color: colors.ink,
                              size: 19,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: _FitLine(
                                brand.whatsapp,
                                style: TextStyle(
                                  color: colors.ink,
                                  fontSize: isStory ? 19.5 : 16.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      onTapTarget,
                      AdCanvasTapTarget.brand,
                    ),
                  Builder(
                    builder: (_) {
                      final footer = [
                        if (brand.cleanInstagram.isNotEmpty)
                          brand.cleanInstagram,
                        if (brand.city.trim().isNotEmpty) brand.city.trim(),
                      ].join('  •  ');
                      if (footer.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: EdgeInsets.only(
                          top: brand.whatsapp.trim().isNotEmpty ? 6 : 0,
                        ),
                        child: _FitLine(
                          footer,
                          style: TextStyle(
                            color: colors.muted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      );
                    },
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
// 4. LUXO BLACK & GOLD (Preto ônix, moldura dourada e estrelas de serviços)
// ---------------------------------------------------------------------------
class _BlackGoldArt extends StatelessWidget {
  const _BlackGoldArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: _ArtColors.blackGoldTheme,
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        brandFamily: 'EditorialSerif',
        highlightFamily: 'DancingScript',
        headlineWeight: FontWeight.w700,
      ),
    );
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.25),
          radius: 1.15,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BlackGoldFramePainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 30,
              vertical: isStory ? 28 : (isSquare ? 20 : 24),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 12 : 6),
                _tappable(
                  Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (draft.showLogo && brand.logoPath != null) ...[
                            _brandMedallion(
                              brand: brand,
                              size: isStory ? 38 : 28,
                              borderColor: colors.accent,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: ShaderMask(
                              shaderCallback: (bounds) => LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: colors.isDark
                                    ? const [
                                        Color(0xFFFFF0BE),
                                        Color(0xFFE0B052),
                                        Color(0xFFAE7A23),
                                      ]
                                    : [colors.ink, colors.accent],
                              ).createShader(bounds),
                              child: _FitLine(
                                brand.brandName.toUpperCase(),
                                style: TextStyle(
                                  fontFamily: fonts.brandFamily,
                                  color: Colors.white,
                                  fontSize: isStory ? 33 : 24,
                                  height: 1.08,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.8,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (brand.subtitle.trim().isNotEmpty)
                        _FitLine(
                          brand.subtitle.toUpperCase(),
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2.4,
                          ),
                        ),
                    ],
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                SizedBox(height: isStory ? 8 : 5),
                _goldDivider(width: 150, color: colors.accent),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 14 : 12,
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
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory
                            ? (services.isNotEmpty ? 28 : 31)
                            : (isSquare ? 22 : 26),
                        height: 1.12,
                        fontWeight: fonts.headlineWeight,
                      ),
                    ),
                    _priceRibbon(
                      text: draft.priceTag,
                      bg: colors.pillBg,
                      fg: colors.pillFg,
                      compact: !isStory,
                      closed: draft.closed,
                      onTapTarget: onTapTarget,
                    ),
                    if (services.isNotEmpty && !isSquare) ...[
                      const SizedBox(height: 10),
                      _servicesBox(
                        services: services,
                        bg: colors.cardBg,
                        border: colors.cardBorder,
                        starColor: colors.accent,
                        textColor: colors.ink,
                        compact: !isStory,
                      ),
                    ] else if (!isSquare &&
                        draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _FitText(
                        draft.subheadline,
                        maxLines: isStory ? 4 : 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 16 : 14.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 10 : 6),
                      _FitLine(
                        draft.highlight,
                        style: TextStyle(
                          fontFamily: fonts.highlightFamily,
                          color: colors.accent,
                          fontSize: isStory ? 27 : 21,
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                _goldDivider(width: 110, color: colors.accent),
                if (draft.showContacts) ...[
                  SizedBox(height: isStory ? 7 : 4),
                  if (brand.cleanInstagram.isNotEmpty)
                    _FitLine(
                      brand.cleanInstagram,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: isStory ? 14.5 : 13,
                        letterSpacing: 0.4,
                      ),
                    ),
                  if (brand.whatsapp.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_rounded,
                          size: 18,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: _FitLine(
                            brand.whatsapp,
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: isStory ? 19.5 : 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (brand.cta.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    _FitLine(
                      brand.cta,
                      style: TextStyle(
                        fontFamily: fonts.highlightFamily ?? 'DancingScript',
                        color: colors.ink,
                        fontSize: isStory ? 22 : 16.5,
                        height: 1.12,
                      ),
                    ),
                  ],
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
// 5. TROPICAL PÔR DO SOL (Crepúsculo, sol line-art + moldura dourada)
// ---------------------------------------------------------------------------
class _TropicalArt extends StatelessWidget {
  const _TropicalArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [
          Color(0xFF1A242F),
          Color(0xFF4B2E22),
          Color(0xFFA6602A),
          Color(0xFF211610),
        ],
        ink: Colors.white,
        muted: Color(0xFFF6E8D5),
        accent: Color(0xFFEBD08E),
        pillBg: Color(0xFFEBD08E),
        pillFg: Color(0xFF211610),
        chipBg: Color(0x52000000),
        chipFg: Color(0xFFF4D998),
        chipBorder: Color(0x8CE4C076),
        barBg: Color(0x47000000),
        barFg: Color(0xFFEBD08E),
        barAccent: Color(0xFFE5D2BC),
        cardBg: Color(0x47000000),
        cardBorder: Color(0xFFE7C77E),
        isDark: true,
      ),
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'DancingScript',
        brandFamily: 'EditorialSerif',
        headlineWeight: FontWeight.w700,
      ),
    );
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];
    final tagline = draft.highlight.trim().isNotEmpty
        ? draft.highlight
        : brand.subtitle;
    final taglineStyle = TextStyle(
      color: colors.ink,
      fontSize: isStory ? 22 : 16.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _TropicalSunPainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 26,
              vertical: isStory ? 32 : (isSquare ? 16 : 22),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 20 : 8),
                _tappable(
                  _FitText(
                    brand.brandName.toUpperCase(),
                    maxLines: isStory ? 2 : 1,
                    style: TextStyle(
                      fontFamily: fonts.brandFamily,
                      color: colors.accent,
                      fontSize: isStory ? 38 : (isSquare ? 24 : 29),
                      height: 1.04,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                    ),
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                if (tagline.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  if (isStory)
                    _FitText(tagline, maxLines: 2, style: taglineStyle)
                  else
                    _FitLine(tagline, style: taglineStyle),
                ],
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: isStory ? 18 : 11,
                      ),
                      decoration: BoxDecoration(
                        color: colors.cardBg,
                        border: Border.all(
                          color: colors.cardBorder,
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          if (draft.kicker.trim().isNotEmpty) ...[
                            _FitLine(
                              draft.kicker.toUpperCase(),
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: isStory ? 13 : 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          _FitText(
                            draft.headline,
                            maxLines: isStory ? 4 : 3,
                            style: TextStyle(
                              fontFamily: fonts.headlineFamily,
                              color: colors.ink,
                              fontSize: isStory ? 35 : (isSquare ? 25 : 29),
                              height: 1.12,
                              fontWeight: fonts.headlineWeight,
                            ),
                          ),
                          if (!isSquare &&
                              draft.subheadline.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FitText(
                              draft.subheadline,
                              maxLines: isStory ? 4 : 3,
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: isStory ? 15.5 : 14.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                          _priceRibbon(
                            text: draft.priceTag,
                            bg: colors.pillBg,
                            fg: colors.pillFg,
                            compact: !isStory,
                            closed: draft.closed,
                            onTapTarget: onTapTarget,
                          ),
                          if (services.isNotEmpty && !isSquare) ...[
                            const SizedBox(height: 8),
                            _servicesBox(
                              services: services,
                              bg: colors.barBg.withValues(alpha: 0.65),
                              border: colors.cardBorder.withValues(alpha: 0.55),
                              starColor: colors.accent,
                              textColor: colors.ink,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  includeMedallion: true,
                  onTapTarget: onTapTarget,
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
// 6. FOTO & VIDRO FOSCO (Foto da usuária ou galeria interna + Glassmorphism)
// ---------------------------------------------------------------------------
class _PhotoDayArt extends StatelessWidget {
  const _PhotoDayArt({
    required this.draft,
    required this.brand,
    this.compactPreview = false,
    this.onTapTarget,
    this.onPhotoTransform,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final bool compactPreview;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;
  final AdPhotoTransformCallback? onPhotoTransform;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFF1F1008), Color(0xFF1F1008), Color(0xFF1F1008)],
        ink: Colors.white,
        muted: Color(0xFFEFE0CE),
        accent: Color(0xFFF3CF7E),
        pillBg: Color(0xFFE7BA59),
        pillFg: Color(0xFF2B1105),
        chipBg: Color(0x6B000000),
        chipFg: Colors.white,
        chipBorder: Color(0x59FFFFFF),
        barBg: Color(0xB81C0E07),
        barFg: Colors.white,
        barAccent: Color(0xFFF3CF7E),
        cardBg: Color(0xA61C0E07),
        cardBorder: Color(0x8CEBC97B),
        isDark: true,
      ),
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        headlineWeight: FontWeight.w700,
      ),
    );
    final overlay = draft.photoOverlay;
    final align = _resolveBlockAlignment(
      draft.textPosition,
      fallback: Alignment.bottomCenter,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        _InteractivePhotoSurface(
          secondPhoto: false,
          zoom: draft.photoZoom,
          alignX: draft.photoAlignX,
          alignY: draft.photoAlignY,
          target: AdCanvasTapTarget.photo,
          onTapTarget: onTapTarget,
          onPhotoTransform: onPhotoTransform,
          child: _FramedPhoto(
            photoPath: draft.photoPath,
            defaultAsset: 'assets/ad_backgrounds/luz_dourada.jpg',
            zoom: draft.photoZoom,
            alignX: draft.photoAlignX,
            alignY: draft.photoAlignY,
            warmth: draft.photoWarmth,
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: overlay * 0.85),
                  Colors.black.withValues(alpha: overlay * 0.30),
                  Colors.black.withValues(alpha: (overlay * 1.35).clamp(0, 0.88)),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 20,
            vertical: isStory ? 28 : (isSquare ? 14 : 20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (draft.showLogo) ...[
                    _tappable(
                      _brandMedallion(
                        brand: brand,
                        size: isStory ? 48 : 38,
                        borderColor: colors.accent,
                      ),
                      onTapTarget,
                      AdCanvasTapTarget.brand,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: _tappable(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FitLine(
                            brand.brandName,
                            alignment: Alignment.centerLeft,
                            style: TextStyle(
                              fontFamily: fonts.brandFamily,
                              color: Colors.white,
                              fontSize: isSquare ? 18 : 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (brand.cleanInstagram.isNotEmpty ||
                              brand.subtitle.trim().isNotEmpty)
                            _FitLine(
                              brand.cleanInstagram.isNotEmpty
                                  ? brand.cleanInstagram
                                  : brand.subtitle,
                              alignment: Alignment.centerLeft,
                              style: TextStyle(
                                color: colors.isDark
                                    ? colors.accent
                                    : colors.barAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      onTapTarget,
                      AdCanvasTapTarget.brand,
                    ),
                  ),
                ],
              ),
              if (draft.showWeather || draft.closed) ...[
                SizedBox(height: isSquare ? 6 : 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _weatherChip(
                    draft: draft,
                    background: colors.chipBg,
                    foreground: colors.chipFg,
                    borderColor: colors.chipBorder,
                    onTapTarget: onTapTarget,
                  ),
                ),
              ],
              _FitBlock(
                alignment: align,
                onTap: onTapTarget == null
                    ? null
                    : () => onTapTarget!(AdCanvasTapTarget.texts),
                children: [
                  Builder(
                    builder: (_) {
                      final services =
                          !draft.closed && draft.showExtraServices
                          ? brand.serviceList
                          : const <String>[];
                      final cardBody = Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(isStory ? 18 : 13),
                        decoration: BoxDecoration(
                          color: colors.cardBg,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: colors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (draft.kicker.trim().isNotEmpty) ...[
                              _FitLine(
                                draft.kicker.toUpperCase(),
                                alignment: Alignment.centerLeft,
                                style: TextStyle(
                                  color: colors.accent,
                                  fontSize: isStory ? 13 : 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                            ],
                            _FitText(
                              draft.headline,
                              maxLines: isStory ? 4 : 3,
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontFamily: fonts.headlineFamily,
                                color: colors.ink,
                                fontSize: isStory ? 28 : (isSquare ? 20.5 : 24),
                                height: 1.14,
                                fontWeight: fonts.headlineWeight,
                              ),
                            ),
                            if (!isSquare &&
                                draft.subheadline.trim().isNotEmpty) ...[
                              const SizedBox(height: 7),
                              _FitText(
                                draft.subheadline,
                                textAlign: TextAlign.start,
                                maxLines: isStory ? 4 : 3,
                                style: TextStyle(
                                  color: colors.muted,
                                  fontSize: isStory ? 15.5 : 14.5,
                                  height: 1.32,
                                ),
                              ),
                            ],
                            _priceRibbon(
                              text: draft.priceTag,
                              bg: colors.pillBg,
                              fg: colors.pillFg,
                              compact: !isStory,
                              closed: draft.closed,
                              onTapTarget: onTapTarget,
                            ),
                            if (services.isNotEmpty && !isSquare) ...[
                              const SizedBox(height: 8),
                              _servicesBox(
                                services: services,
                                bg: colors.barBg.withValues(alpha: 0.45),
                                border: colors.cardBorder,
                                starColor: colors.accent,
                                textColor: colors.ink,
                                compact: true,
                              ),
                            ],
                            if (draft.highlight.trim().isNotEmpty) ...[
                              SizedBox(height: isStory ? 10 : 6),
                              _FitLine(
                                draft.highlight,
                                alignment: Alignment.centerLeft,
                                style: TextStyle(
                                  fontFamily: fonts.highlightFamily,
                                  color: colors.accent,
                                  fontSize: isStory ? 18.5 : 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            if (draft.showContacts &&
                                brand.whatsapp.trim().isNotEmpty) ...[
                              SizedBox(height: isStory ? 10 : 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.pillBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.chat_rounded,
                                      size: 15,
                                      color: colors.pillFg,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: _FitLine(
                                        brand.whatsapp,
                                        style: TextStyle(
                                          color: colors.pillFg,
                                          fontSize: 14.5,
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
                      );
                      // Evita camadas caras de BackdropFilter em miniaturas pequenas.
                      if (compactPreview) {
                        return cardBody;
                      }
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: cardBody,
                        ),
                      );
                    },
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
// 7. MOLDURA MARQUINHA / ANTES & DEPOIS (1 ou 2 fotos sem cobrir a pele!)
// ---------------------------------------------------------------------------
class _PolaroidArt extends StatelessWidget {
  const _PolaroidArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
    this.onPhotoTransform,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;
  final AdPhotoTransformCallback? onPhotoTransform;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final hasSecond =
        draft.secondPhotoPath != null &&
        draft.secondPhotoPath!.trim().isNotEmpty;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: _ArtColors.champagneTheme,
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        brandFamily: 'EditorialSerif',
        headlineWeight: FontWeight.w700,
      ),
    );

    Widget photoCard({
      required String? path,
      required String fallbackAsset,
      required double zoom,
      required double ax,
      required double ay,
      required AdCanvasTapTarget target,
      String? badge,
    }) => _InteractivePhotoSurface(
      secondPhoto: target == AdCanvasTapTarget.secondPhoto,
      zoom: zoom,
      alignX: ax,
      alignY: ay,
      target: target,
      onTapTarget: onTapTarget,
      onPhotoTransform: onPhotoTransform,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: colors.isDark ? const Color(0xFF261A11) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.accent.withValues(alpha: 0.65)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _FramedPhoto(
                photoPath: path,
                defaultAsset: fallbackAsset,
                zoom: zoom,
                alignX: ax,
                alignY: ay,
                warmth: draft.photoWarmth,
              ),
              if (badge != null && badge.trim().isNotEmpty)
                Positioned(
                  left: 7,
                  bottom: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      badge.trim().toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final photoHeight = isStory ? 236.0 : (isSquare ? 112.0 : 156.0);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 20,
          vertical: isStory ? 24 : (isSquare ? 12 : 16),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: _tappable(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (draft.showLogo) ...[
                          _brandMedallion(
                            brand: brand,
                            size: isSquare ? 30 : 38,
                            borderColor: colors.accent,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: _FitLine(
                            brand.brandName.toUpperCase(),
                            alignment: Alignment.centerLeft,
                            style: TextStyle(
                              fontFamily: fonts.brandFamily,
                              color: colors.ink,
                              fontSize: isSquare ? 16 : 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    onTapTarget,
                    AdCanvasTapTarget.brand,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: _weatherChip(
                    draft: draft,
                    background: colors.chipBg,
                    foreground: colors.chipFg,
                    borderColor: colors.chipBorder,
                    onTapTarget: onTapTarget,
                  ),
                ),
              ],
            ),
            SizedBox(height: isStory ? 12 : 6),
            SizedBox(
              height: photoHeight,
              child: hasSecond
                  ? Row(
                      children: [
                        Expanded(
                          child: photoCard(
                            path: draft.photoPath,
                            fallbackAsset:
                                'assets/ad_backgrounds/editorial_areia.jpg',
                            zoom: draft.photoZoom,
                            ax: draft.photoAlignX,
                            ay: draft.photoAlignY,
                            target: AdCanvasTapTarget.photo,
                            badge: draft.beforeLabel,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: photoCard(
                            path: draft.secondPhotoPath,
                            fallbackAsset:
                                'assets/ad_backgrounds/marquinha.jpg',
                            zoom: draft.secondPhotoZoom,
                            ax: draft.secondPhotoAlignX,
                            ay: draft.secondPhotoAlignY,
                            target: AdCanvasTapTarget.secondPhoto,
                            badge: draft.afterLabel,
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: photoCard(
                        path: draft.photoPath,
                        fallbackAsset: 'assets/ad_backgrounds/marquinha.jpg',
                        zoom: draft.photoZoom,
                        ax: draft.photoAlignX,
                        ay: draft.photoAlignY,
                        target: AdCanvasTapTarget.photo,
                        badge: !draft.closed &&
                                draft.priceTag.trim().isNotEmpty
                            ? draft.priceTag
                            : null,
                      ),
                    ),
            ),
            _FitBlock(
              alignment: _resolveBlockAlignment(draft.textPosition),
              onTap: onTapTarget == null
                  ? null
                  : () => onTapTarget!(AdCanvasTapTarget.texts),
              children: [
                if (draft.kicker.trim().isNotEmpty) ...[
                  _FitLine(
                    draft.kicker.toUpperCase(),
                    style: TextStyle(
                      color: colors.accent,
                      fontSize: isStory ? 12.5 : 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                _FitText(
                  draft.headline,
                  maxLines: isStory ? 3 : 2,
                  style: TextStyle(
                    fontFamily: fonts.headlineFamily,
                    color: colors.ink,
                    fontSize: isStory ? 27 : (isSquare ? 20.5 : 23),
                    height: 1.12,
                    fontWeight: fonts.headlineWeight,
                  ),
                ),
                if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _FitText(
                    draft.subheadline,
                    maxLines: isStory ? 3 : 2,
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: isStory ? 15 : 14,
                      height: 1.3,
                    ),
                  ),
                ],
                if (draft.highlight.trim().isNotEmpty) ...[
                  SizedBox(height: isStory ? 10 : 5),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: isStory ? 7 : 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.pillBg,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: _FitLine(
                      draft.highlight,
                      style: TextStyle(
                        fontFamily: fonts.highlightFamily,
                        color: colors.pillFg,
                        fontSize: isStory ? 18 : 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            _luxuryContactFooter(
              draft: draft,
              brand: brand,
              colors: colors,
              compact: true,
              onTapTarget: onTapTarget,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 8. QUADRO DE HORÁRIOS (Chips visuais de vagas / agenda aberta)
// ---------------------------------------------------------------------------
class _ScheduleArt extends StatelessWidget {
  const _ScheduleArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFF2B160B), Color(0xFF1A0D06), Color(0xFF100804)],
        ink: Color(0xFFFFF8EE),
        muted: Color(0xFFE0C8B0),
        accent: Color(0xFFE8BE6B),
        pillBg: Color(0xFFE8BE6B),
        pillFg: Color(0xFF241106),
        chipBg: Color(0xFF3A1E10),
        chipFg: Color(0xFFF6D794),
        chipBorder: Color(0xFFAD8036),
        barBg: Color(0xFF381D0F),
        barFg: Colors.white,
        barAccent: Color(0xFFE8BE6B),
        cardBg: Color(0xFF26140A),
        cardBorder: Color(0x99C79746),
        isDark: true,
      ),
    );
    final fonts = _ArtFonts.resolve(draft.fontPair);
    final slots = draft.closed
        ? const <String>[]
        : (draft.parsedInfoList.isNotEmpty
              ? draft.parsedInfoList
              : AdCopyBank.defaultScheduleItems.split('\n'));

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BlackGoldFramePainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isStory ? 28 : (isSquare ? 16 : 20),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 10 : 5),
                _tappable(
                  _FitLine(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      fontFamily: fonts.brandFamily,
                      color: colors.accent,
                      fontSize: isStory ? 26 : 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.2,
                    ),
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 13 : 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 3 : 2,
                      style: TextStyle(
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory ? 30 : (isSquare ? 22 : 25),
                        height: 1.12,
                        fontWeight: fonts.headlineWeight,
                      ),
                    ),
                    if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _FitText(
                        draft.subheadline,
                        maxLines: 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 15.5 : 14.5,
                          height: 1.32,
                        ),
                      ),
                    ],
                    if (slots.isNotEmpty) ...[
                      SizedBox(height: isStory ? 14 : 7),
                      _tappable(
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final slot in slots.take(isSquare ? 4 : 6))
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isSquare ? 10 : 13,
                                  vertical: isSquare ? 4.5 : 7,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: colors.accent,
                                    width: 1.2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: isSquare ? 12 : 14,
                                      color: colors.accent,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      slot,
                                      style: TextStyle(
                                        color: colors.ink,
                                        fontSize: isSquare ? 13 : 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        onTapTarget,
                        AdCanvasTapTarget.extras,
                      ),
                    ],
                    _priceRibbon(
                      text: draft.priceTag,
                      bg: colors.pillBg,
                      fg: colors.pillFg,
                      compact: !isStory,
                      closed: draft.closed,
                      onTapTarget: onTapTarget,
                    ),
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 14 : 7),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: isStory ? 8 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            color: colors.pillFg,
                            fontSize: isStory ? 18.5 : 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  includeMedallion: true,
                  onTapTarget: onTapTarget,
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
// 9. VITRINE DE OFERTAS & PACOTES (Destaque comercial de pacotes e preços)
// ---------------------------------------------------------------------------
class _PackagesArt extends StatelessWidget {
  const _PackagesArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFFFCF5EB), Color(0xFFF3E2C9), Color(0xFFE7CFAF)],
        ink: Color(0xFF3A1708),
        muted: Color(0xFF69432E),
        accent: Color(0xFFA86F1B),
        pillBg: Color(0xFF3A1708),
        pillFg: Color(0xFFFBE7C5),
        chipBg: Color(0xCCECD6B8),
        chipFg: Color(0xFF3A1708),
        chipBorder: Color(0xFFC8933B),
        barBg: Color(0xFF3A1708),
        barFg: Colors.white,
        barAccent: Color(0xFFF3D18A),
        cardBg: Color(0xF0FFFDF9),
        cardBorder: Color(0xFFC8933B),
        isDark: false,
      ),
    );
    final fonts = _ArtFonts.resolve(draft.fontPair);
    final items = draft.closed
        ? const <String>[]
        : (draft.parsedInfoList.isNotEmpty
              ? draft.parsedInfoList
              : (brand.serviceList.isNotEmpty
                    ? brand.serviceList
                    : const [
                        'Montagem personalizada de biquíni',
                        'Ativador solar e hidratação',
                        'Acompanhamento em cada virada',
                      ]));

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BoutiqueFramePainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isStory ? 28 : (isSquare ? 15 : 20),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 10 : 4),
                _tappable(
                  _FitLine(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      fontFamily: fonts.brandFamily,
                      color: colors.ink,
                      fontSize: isStory ? 26 : 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.0,
                    ),
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: isStory ? 18 : 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: colors.cardBorder,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          if (draft.kicker.trim().isNotEmpty) ...[
                            _FitLine(
                              draft.kicker.toUpperCase(),
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: isStory ? 13 : 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                          ],
                          _FitText(
                            draft.headline,
                            maxLines: isStory ? 3 : 2,
                            style: TextStyle(
                              fontFamily: fonts.headlineFamily,
                              color: colors.ink,
                              fontSize: isStory ? 29 : (isSquare ? 21.5 : 24),
                              height: 1.12,
                              fontWeight: fonts.headlineWeight,
                            ),
                          ),
                          if (!isSquare &&
                              draft.subheadline.trim().isNotEmpty) ...[
                            const SizedBox(height: 7),
                            _FitText(
                              draft.subheadline,
                              maxLines: 3,
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: isStory ? 15.5 : 14.5,
                                height: 1.32,
                              ),
                            ),
                          ],
                          _priceRibbon(
                            text: draft.priceTag,
                            bg: colors.pillBg,
                            fg: colors.pillFg,
                            compact: !isStory,
                            closed: draft.closed,
                            onTapTarget: onTapTarget,
                          ),
                          if (items.isNotEmpty && !isSquare) ...[
                            SizedBox(height: isStory ? 12 : 8),
                            _tappable(
                              Column(
                                children: [
                                  for (final item
                                      in items.take(isStory ? 4 : 3))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2.5,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.verified_rounded,
                                            size: 16,
                                            color: colors.accent,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _FitLine(
                                              item,
                                              alignment: Alignment.centerLeft,
                                              style: TextStyle(
                                                color: colors.ink,
                                                fontSize: isStory ? 15 : 13.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              onTapTarget,
                              AdCanvasTapTarget.extras,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 12 : 6),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: isStory ? 8 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            color: colors.pillFg,
                            fontSize: isStory ? 18.5 : 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  includeMedallion: true,
                  onTapTarget: onTapTarget,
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
// 10. GUIA DE CUIDADOS (Checklist numerado pré e pós-bronze)
// ---------------------------------------------------------------------------
class _CareGuideArt extends StatelessWidget {
  const _CareGuideArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFFFDF8F3), Color(0xFFF6EAE0), Color(0xFFECD8C7)],
        ink: Color(0xFF3D1D11),
        muted: Color(0xFF6E4B3B),
        accent: Color(0xFFA66838),
        pillBg: Color(0xFF3D1D11),
        pillFg: Color(0xFFFFF3E6),
        chipBg: Color(0xCCF0DEC9),
        chipFg: Color(0xFF3D1D11),
        chipBorder: Color(0xFFC48C5A),
        barBg: Color(0xFF3D1D11),
        barFg: Colors.white,
        barAccent: Color(0xFFF2CFA4),
        cardBg: Color(0xEBFFFDFA),
        cardBorder: Color(0x99C48C5A),
        isDark: false,
      ),
    );
    final fonts = _ArtFonts.resolve(draft.fontPair);
    final tips = draft.closed
        ? const <String>[]
        : (draft.parsedInfoList.isNotEmpty
              ? draft.parsedInfoList
              : AdCopyBank.defaultCareItems.split('\n'));

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _EditorialMagazineFramePainter(colors.accent),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: isStory ? 28 : (isSquare ? 15 : 20),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 10 : 4),
                _tappable(
                  _FitLine(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      fontFamily: fonts.brandFamily,
                      color: colors.ink,
                      fontSize: isStory ? 24 : 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.2,
                    ),
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    if (draft.kicker.trim().isNotEmpty) ...[
                      _FitLine(
                        draft.kicker.toUpperCase(),
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: isStory ? 12.5 : 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    _FitText(
                      draft.headline,
                      maxLines: isStory ? 3 : 2,
                      style: TextStyle(
                        fontFamily: fonts.headlineFamily,
                        color: colors.ink,
                        fontSize: isStory ? 29 : (isSquare ? 21.5 : 24),
                        height: 1.12,
                        fontWeight: fonts.headlineWeight,
                      ),
                    ),
                    if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 7),
                      _FitText(
                        draft.subheadline,
                        maxLines: 3,
                        style: TextStyle(
                          color: colors.muted,
                          fontSize: isStory ? 15.5 : 14.5,
                          height: 1.32,
                        ),
                      ),
                    ],
                    if (tips.isNotEmpty && !isSquare) ...[
                      SizedBox(height: isStory ? 12 : 8),
                      _tappable(
                        Column(
                          children: [
                            for (final (i, tip)
                                in tips.take(isStory ? 4 : 3).indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: isStory ? 8 : 5.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: colors.cardBorder,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 22,
                                        height: 22,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: colors.pillBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${i + 1}',
                                          style: TextStyle(
                                            color: colors.pillFg,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _FitLine(
                                          tip,
                                          alignment: Alignment.centerLeft,
                                          style: TextStyle(
                                            color: colors.ink,
                                            fontSize: isStory ? 14.5 : 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        onTapTarget,
                        AdCanvasTapTarget.extras,
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 10 : 6),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: isStory ? 7.5 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            color: colors.pillFg,
                            fontSize: isStory ? 18 : 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  includeMedallion: true,
                  onTapTarget: onTapTarget,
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
// 11. DEPOIMENTO 5 ESTRELAS (Prova social elegante)
// ---------------------------------------------------------------------------
class _TestimonialArt extends StatelessWidget {
  const _TestimonialArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: const _ArtColors(
        bg: [Color(0xFF1E140E), Color(0xFF120C08), Color(0xFF090604)],
        ink: Color(0xFFFFF8EC),
        muted: Color(0xFFDCC8B2),
        accent: Color(0xFFEBC26B),
        pillBg: Color(0xFFEBC26B),
        pillFg: Color(0xFF211307),
        chipBg: Color(0xFF2B1D12),
        chipFg: Color(0xFFF3D287),
        chipBorder: Color(0xFF9F752D),
        barBg: Color(0xFF22160D),
        barFg: Colors.white,
        barAccent: Color(0xFFEBC26B),
        cardBg: Color(0xCC1B120B),
        cardBorder: Color(0x99B58636),
        isDark: true,
      ),
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        brandFamily: 'EditorialSerif',
        headlineWeight: FontWeight.w700,
        headlineItalic: true,
      ),
    );
    final author = draft.infoItems.trim().isNotEmpty
        ? draft.infoItems.trim().split('\n').first
        : 'Cliente VIP • 5 Estrelas';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 1.15,
          colors: colors.bg,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _BlackGoldFramePainter(colors.accent)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 26,
              vertical: isStory ? 30 : (isSquare ? 16 : 22),
            ),
            child: Column(
              children: [
                _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
                SizedBox(height: isStory ? 12 : 5),
                _tappable(
                  _FitLine(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      fontFamily: fonts.brandFamily,
                      color: colors.accent,
                      fontSize: isStory ? 26 : 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.4,
                    ),
                  ),
                  onTapTarget,
                  AdCanvasTapTarget.brand,
                ),
                _FitBlock(
                  alignment: _resolveBlockAlignment(draft.textPosition),
                  onTap: onTapTarget == null
                      ? null
                      : () => onTapTarget!(AdCanvasTapTarget.texts),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: isStory ? 20 : 11,
                      ),
                      decoration: BoxDecoration(
                        color: colors.cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: colors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          if (!draft.closed) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0; i < 5; i++)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Icon(
                                      Icons.star_rounded,
                                      size: isSquare ? 16 : 20,
                                      color: colors.accent,
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: isStory ? 8 : 4),
                          ],
                          if (draft.kicker.trim().isNotEmpty) ...[
                            _FitLine(
                              draft.kicker.toUpperCase(),
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: isStory ? 12.5 : 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          _FitText(
                            draft.headline,
                            maxLines: isStory ? 4 : 3,
                            style: TextStyle(
                              fontFamily: fonts.headlineFamily,
                              fontStyle: fonts.headlineItalic
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              color: colors.ink,
                              fontSize: isStory ? 29 : (isSquare ? 21.5 : 25),
                              height: 1.15,
                              fontWeight: fonts.headlineWeight,
                            ),
                          ),
                          if (!isSquare &&
                              draft.subheadline.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _FitText(
                              draft.subheadline,
                              maxLines: 3,
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: isStory ? 15.5 : 14.5,
                                height: 1.34,
                              ),
                            ),
                          ],
                          if (!draft.closed && !isSquare) ...[
                            const SizedBox(height: 10),
                            _goldDivider(width: 90, color: colors.accent),
                            const SizedBox(height: 6),
                            _tappable(
                              _FitLine(
                                author,
                                style: TextStyle(
                                  color: colors.accent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              onTapTarget,
                              AdCanvasTapTarget.extras,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (draft.highlight.trim().isNotEmpty) ...[
                      SizedBox(height: isStory ? 14 : 7),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: isStory ? 8 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.pillBg,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: _FitLine(
                          draft.highlight,
                          style: TextStyle(
                            fontFamily: fonts.highlightFamily,
                            color: colors.pillFg,
                            fontSize: isStory ? 18.5 : 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                _luxuryContactFooter(
                  draft: draft,
                  brand: brand,
                  colors: colors,
                  compact: !isStory,
                  includeMedallion: true,
                  onTapTarget: onTapTarget,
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
// 12–17. CENÁRIOS EM TRAÇO FINO MINIMALISTA (Line-Art Gold / Resort)
// ---------------------------------------------------------------------------

class _SceneLook {
  const _SceneLook({
    required this.defaultColors,
    this.tallPadding = EdgeInsets.zero,
    this.squarePadding = EdgeInsets.zero,
    this.useFrostedCard = false,
  });

  final _ArtColors defaultColors;
  final EdgeInsets tallPadding;
  final EdgeInsets squarePadding;
  final bool useFrostedCard;
}

const _sceneLooks = {
  AdStyle.beach: _SceneLook(
    defaultColors: _ArtColors.champagneTheme,
    tallPadding: EdgeInsets.only(bottom: 74),
    squarePadding: EdgeInsets.only(bottom: 24),
  ),
  AdStyle.pool: _SceneLook(
    defaultColors: _ArtColors(
      bg: [Color(0xFF0B3B49), Color(0xFF115163), Color(0xFF082B36)],
      ink: Color(0xFFFFF9EF),
      muted: Color(0xFFD9EEF4),
      accent: Color(0xFFEFC875),
      pillBg: Color(0xFFEFC875),
      pillFg: Color(0xFF072B36),
      chipBg: Color(0x66051E27),
      chipFg: Color(0xFFF6DC9F),
      chipBorder: Color(0x80EFC875),
      barBg: Color(0xFF06232D),
      barFg: Colors.white,
      barAccent: Color(0xFFEFC875),
      cardBg: Color(0x4D06232D),
      cardBorder: Color(0x70EFC875),
      isDark: true,
    ),
    tallPadding: EdgeInsets.symmetric(horizontal: 10),
  ),
  AdStyle.palms: _SceneLook(
    defaultColors: _ArtColors(
      bg: [Color(0xFF1E1310), Color(0xFF3E2216), Color(0xFF180E0B)],
      ink: Color(0xFFFFF7EA),
      muted: Color(0xFFE5CEB6),
      accent: Color(0xFFECC472),
      pillBg: Color(0xFFECC472),
      pillFg: Color(0xFF21120B),
      chipBg: Color(0x66120A07),
      chipFg: Color(0xFFF4D693),
      chipBorder: Color(0x80ECC472),
      barBg: Color(0xFF140B08),
      barFg: Colors.white,
      barAccent: Color(0xFFECC472),
      cardBg: Color(0x52140B08),
      cardBorder: Color(0x70ECC472),
      isDark: true,
    ),
    tallPadding: EdgeInsets.only(bottom: 78),
    squarePadding: EdgeInsets.only(bottom: 24),
  ),
  AdStyle.bikiniLine: _SceneLook(
    defaultColors: _ArtColors(
      bg: [Color(0xFFFCF5F0), Color(0xFFF6E6DC), Color(0xFFEBD4C6)],
      ink: Color(0xFF471E14),
      muted: Color(0xFF724638),
      accent: Color(0xFFA8664B),
      pillBg: Color(0xFF471E14),
      pillFg: Color(0xFFFFF4EC),
      chipBg: Color(0xCCF3DFD3),
      chipFg: Color(0xFF471E14),
      chipBorder: Color(0xFFC2866B),
      barBg: Color(0xFF471E14),
      barFg: Colors.white,
      barAccent: Color(0xFFF2CBB7),
      cardBg: Color(0xD9FFF9F5),
      cardBorder: Color(0x88C2866B),
      isDark: false,
    ),
    tallPadding: EdgeInsets.only(top: 86),
    squarePadding: EdgeInsets.only(right: 36),
  ),
  AdStyle.mannequin: _SceneLook(
    defaultColors: _ArtColors.champagneTheme,
    tallPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    squarePadding: EdgeInsets.symmetric(horizontal: 14),
  ),
  AdStyle.summer: _SceneLook(
    defaultColors: _ArtColors.champagneTheme,
    tallPadding: EdgeInsets.only(bottom: 72),
    useFrostedCard: true,
  ),
};

class _SceneArt extends StatelessWidget {
  const _SceneArt({
    required this.draft,
    required this.brand,
    this.onTapTarget,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdCanvasTapTarget>? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final isStory = draft.format == AdFormat.story;
    final isSquare = draft.format == AdFormat.square;
    final look = _sceneLooks[draft.style]!;
    final colors = _ArtColors.fromPalette(
      draft.palette,
      fallback: look.defaultColors,
    );
    final fonts = _ArtFonts.resolve(
      draft.fontPair,
      fallback: const _ArtFonts(
        headlineFamily: 'EditorialSerif',
        brandFamily: 'EditorialSerif',
        highlightFamily: 'DancingScript',
        headlineWeight: FontWeight.w700,
      ),
    );
    final space = isSquare ? look.squarePadding : look.tallPadding;
    final services = !draft.closed && draft.showExtraServices
        ? brand.serviceList
        : const <String>[];

    final texts = _FitBlock(
      alignment: _resolveBlockAlignment(draft.textPosition),
      onTap: onTapTarget == null
          ? null
          : () => onTapTarget!(AdCanvasTapTarget.texts),
      children: [
        if (draft.kicker.trim().isNotEmpty) ...[
          _FitLine(
            draft.kicker.toUpperCase(),
            style: TextStyle(
              color: colors.accent,
              fontSize: isStory ? 13.5 : 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          SizedBox(height: isStory ? 8 : 4),
        ],
        _FitText(
          draft.headline,
          maxLines: isStory ? 4 : 3,
          style: TextStyle(
            fontFamily: fonts.headlineFamily,
            color: colors.ink,
            fontSize: isStory ? 33 : (isSquare ? 23.5 : 27),
            height: 1.12,
            fontWeight: fonts.headlineWeight,
          ),
        ),
        if (!isSquare && draft.subheadline.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _FitText(
            draft.subheadline,
            maxLines: isStory ? 4 : 3,
            style: TextStyle(
              color: colors.muted,
              fontSize: isStory ? 16 : 14.5,
              height: 1.34,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        _priceRibbon(
          text: draft.priceTag,
          bg: colors.pillBg,
          fg: colors.pillFg,
          compact: !isStory,
          closed: draft.closed,
          onTapTarget: onTapTarget,
        ),
        if (services.isNotEmpty && !isSquare) ...[
          const SizedBox(height: 8),
          _servicesBox(
            services: services,
            bg: colors.cardBg,
            border: colors.cardBorder,
            starColor: colors.accent,
            textColor: colors.ink,
            compact: !isStory,
          ),
        ],
        if (draft.highlight.trim().isNotEmpty) ...[
          SizedBox(height: isStory ? 14 : 7),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 18,
              vertical: isStory ? 8 : 5,
            ),
            decoration: BoxDecoration(
              color: colors.pillBg,
              borderRadius: BorderRadius.circular(30),
            ),
            child: _FitLine(
              draft.highlight,
              style: TextStyle(
                fontFamily: fonts.highlightFamily,
                color: colors.pillFg,
                fontSize: isStory ? 23 : 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );

    final brandTitle = _tappable(
      _FitLine(
        brand.brandName.toUpperCase(),
        style: TextStyle(
          fontFamily: fonts.brandFamily,
          color: colors.accent,
          fontSize: isStory ? 26 : 20,
          height: 1.1,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.2,
        ),
      ),
      onTapTarget,
      AdCanvasTapTarget.brand,
    );

    final content = Column(
      children: [
        brandTitle,
        SizedBox(height: isStory ? 6 : 2),
        _goldDivider(width: 100, color: colors.accent),
        SizedBox(height: isStory ? 6 : 2),
        texts,
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // Em camada própria, rolar a tela não refaz o desenho.
        RepaintBoundary(
          child: CustomPaint(
            painter: AdScenePainter(draft.style, palette: draft.palette),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isStory ? 24 : 20,
            vertical: isStory ? 26 : (isSquare ? 15 : 20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: _weatherChip(
                  draft: draft,
                  background: colors.chipBg,
                  foreground: colors.chipFg,
                  borderColor: colors.chipBorder,
                  onTapTarget: onTapTarget,
                ),
              ),
              Expanded(
                child: Padding(
                  padding:
                      space + EdgeInsets.symmetric(vertical: isStory ? 8 : 4),
                  child: !look.useFrostedCard
                      ? content
                      : Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isStory ? 16 : 12,
                            vertical: isStory ? 14 : 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.cardBg,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: colors.cardBorder),
                          ),
                          child: content,
                        ),
                ),
              ),
              _luxuryContactFooter(
                draft: draft,
                brand: brand,
                colors: colors,
                compact: !isStory,
                includeMedallion: true,
                onTapTarget: onTapTarget,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// CustomPainters vetoriais para acabamento editorial
// ---------------------------------------------------------------------------

class _EditorialMagazineFramePainter extends CustomPainter {
  const _EditorialMagazineFramePainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final inner = Paint()
      ..color = accent.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    canvas.drawRect(
      Rect.fromLTWH(13, 13, size.width - 26, size.height - 26),
      outer,
    );
    canvas.drawRect(
      Rect.fromLTWH(18, 18, size.width - 36, size.height - 36),
      inner,
    );

    // Ornamentos finos de canto
    final tick = Paint()
      ..color = accent.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const len = 14.0;
    for (final (x, y, dx, dy) in [
      (13.0, 13.0, 1.0, 1.0),
      (size.width - 13.0, 13.0, -1.0, 1.0),
      (13.0, size.height - 13.0, 1.0, -1.0),
      (size.width - 13.0, size.height - 13.0, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * len, y), tick);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * len), tick);
    }
  }

  @override
  bool shouldRepaint(_EditorialMagazineFramePainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _SolarWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.75),
        radius: 0.85,
        colors: [
          Colors.white.withValues(alpha: 0.30),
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
      Paint()..color = const Color(0xFFFFF4D2).withValues(alpha: 0.18),
    );

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      size.width * 0.22,
      ringPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      size.width * 0.32,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BoutiqueFramePainter extends CustomPainter {
  const _BoutiqueFramePainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = accent.withValues(alpha: 0.48)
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
          accent.withValues(alpha: 0.20),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sunHalo);
  }

  @override
  bool shouldRepaint(_BoutiqueFramePainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _BlackGoldFramePainter extends CustomPainter {
  const _BlackGoldFramePainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..color = accent.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final inner = Paint()
      ..color = accent.withValues(alpha: 0.30)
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

    final dotPaint = Paint()..color = accent;
    canvas.drawCircle(Offset(14, size.height / 2), 3, dotPaint);
    canvas.drawCircle(Offset(size.width - 14, size.height / 2), 3, dotPaint);
  }

  @override
  bool shouldRepaint(_BlackGoldFramePainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _TropicalSunPainter extends CustomPainter {
  const _TropicalSunPainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.17);
    final rayPaint = Paint()
      ..color = accent.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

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

    final leafPaint = Paint()
      ..color = const Color(0xFF0E161B).withValues(alpha: 0.28);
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
  bool shouldRepaint(_TropicalSunPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _BokehSunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const specs = [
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
