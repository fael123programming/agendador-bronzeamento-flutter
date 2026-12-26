import 'dart:io';
import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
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

String _weatherPillLabel(DayAdDraft draft) {
  final day = AdCopyBank.weekdayAbbr(draft.weekday).toUpperCase();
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
      Icon(weatherMoodIcon(draft.weather), size: 13, color: foreground),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          _weatherPillLabel(draft),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: foreground,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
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
                          Text(
                            brand.brandName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isStory ? 24 : 19,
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
                          Text(
                            brand.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'DancingScript',
                              color: const Color(0xFFFFF8E8),
                              fontSize: isStory ? 22 : 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (draft.kicker.trim().isNotEmpty) ...[
                  Text(
                    draft.kicker.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF4A1D0B),
                      fontSize: isStory ? 12 : 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                  SizedBox(height: isStory ? 10 : 4),
                ],
                Text(
                  draft.headline,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isStory ? 31 : 21,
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
                  Text(
                    draft.subheadline,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF421908),
                      fontSize: 14.5,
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
                    child: Text(
                      draft.highlight,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'DancingScript',
                        color: const Color(0xFF4A1D0B),
                        fontSize: isStory ? 23 : 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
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
                                  size: 17,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    brand.whatsapp,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isStory ? 18 : 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (secondary.isNotEmpty) ...[
                            if (hasWhatsapp) const SizedBox(height: 3),
                            Text(
                              secondary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFF3CF82),
                                fontSize: 11,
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
                const Spacer(),
                if (draft.kicker.trim().isNotEmpty) ...[
                  Text(
                    draft.kicker.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF9F6818),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.8,
                    ),
                  ),
                  SizedBox(height: isStory ? 10 : 4),
                ],
                Text(
                  draft.headline,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF4A1D0B),
                    fontSize: isStory ? 28 : 19,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    draft.subheadline,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF6E4730),
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
                if (draft.highlight.trim().isNotEmpty) ...[
                  SizedBox(height: isStory ? 20 : 8),
                  Text(
                    draft.highlight,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'DancingScript',
                      color: const Color(0xFF9F6818),
                      fontSize: isStory ? 26 : 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const Spacer(),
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
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            brand.whatsapp,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF4A1D0B),
                              fontSize: isStory ? 17 : 14,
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
                      child: Text(
                        footer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6E4730),
                          fontSize: 10.5,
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
    final services = draft.showExtraServices ? brand.serviceList : const <String>[];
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
              vertical: isStory ? 28 : 16,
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
                  child: Text(
                    brand.brandName.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isStory ? 30 : 22,
                      height: 1.08,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.8,
                    ),
                  ),
                ),
                Text(
                  brand.subtitle.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFD8B268),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 3.0,
                  ),
                ),
                SizedBox(height: isStory ? 8 : 5),
                _goldDivider(width: 150),
                const Spacer(),
                if (draft.kicker.trim().isNotEmpty) ...[
                  Text(
                    draft.kicker.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE8C474),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.0,
                    ),
                  ),
                  SizedBox(height: isStory ? 6 : 3),
                ],
                Text(
                  draft.headline,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFFFF8EC),
                    fontSize: isStory ? (services.isNotEmpty ? 22 : 24) : 17,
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
                      color: const Color(0xFF1A130C).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF8F6722).withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in services.take(4))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: Color(0xFFE7BF6A),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFFF5E2),
                                      fontSize: 12.5,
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
                ] else if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    draft.subheadline,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFD0BEAA),
                      fontSize: 13.5,
                      height: 1.38,
                    ),
                  ),
                ],
                if (draft.highlight.trim().isNotEmpty) ...[
                  SizedBox(height: isStory ? 10 : 6),
                  Text(
                    draft.highlight,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'DancingScript',
                      color: const Color(0xFFF2CF7F),
                      fontSize: isStory ? 23 : 18,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const Spacer(),
                _goldDivider(width: 110),
                SizedBox(height: isStory ? 7 : 4),
                if (brand.cleanInstagram.isNotEmpty)
                  Text(
                    brand.cleanInstagram,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFFF3DD),
                      fontSize: 12,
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
                        size: 15,
                        color: Color(0xFFE7BF6A),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          brand.whatsapp,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFFF3D282),
                            fontSize: isStory ? 16 : 13.5,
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
                  Text(
                    brand.cta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'DancingScript',
                      color: Colors.white,
                      fontSize: isStory ? 20 : 15,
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
                Text(
                  brand.brandName.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: isStory ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFEBD08E),
                    fontSize: isStory ? 38 : 23,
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
                Text(
                  draft.highlight.trim().isNotEmpty
                      ? draft.highlight
                      : brand.subtitle,
                  textAlign: TextAlign.center,
                  maxLines: isStory ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isStory ? 21 : 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                const Spacer(),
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
                        Text(
                          draft.kicker.toUpperCase(),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFF2D48E),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        draft.headline,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'DancingScript',
                          color: Colors.white,
                          fontSize: isStory ? 31 : 22,
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          draft.subheadline,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFF6E8D5),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Spacer(),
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
                                        child: Text(
                                          brand.whatsapp,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: const Color(0xFFEBD08E),
                                            fontSize: isStory ? 17 : 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (hasInsta)
                                  Text(
                                    brand.cleanInstagram,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFE5D2BC),
                                      fontSize: 11,
                                    ),
                                  )
                                else if (!hasWhatsapp && hasCta)
                                  Text(
                                    brand.cta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFE5D2BC),
                                      fontSize: 12,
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
                        Text(
                          brand.brandName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          brand.cleanInstagram.isNotEmpty
                              ? brand.cleanInstagram
                              : brand.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFF6DFB3),
                            fontSize: 11,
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
              const Spacer(),
              Container(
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
                      Text(
                        draft.kicker.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFF2CE7A),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      draft.headline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isStory ? 24 : 17,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isStory && draft.subheadline.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        draft.subheadline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFEBD9C5),
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (draft.highlight.trim().isNotEmpty ||
                        brand.whatsapp.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (draft.highlight.trim().isNotEmpty)
                            Expanded(
                              child: Text(
                                draft.highlight,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFF7DA95),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (brand.whatsapp.trim().isNotEmpty) ...[
                            if (draft.highlight.trim().isNotEmpty)
                              const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: draft.highlight.trim().isNotEmpty
                                    ? 175
                                    : 276,
                              ),
                              child: Container(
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
                                      size: 13,
                                      color: Color(0xFF331406),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        brand.whatsapp,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF331406),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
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
      ..quadraticBezierTo(size.width * 0.28, size.height * 0.04, size.width * 0.36, size.height * 0.14)
      ..quadraticBezierTo(size.width * 0.16, size.height * 0.12, 0, size.height * 0.22)
      ..close();
    final rightFrond = Path()
      ..moveTo(size.width, 0)
      ..quadraticBezierTo(size.width * 0.72, size.height * 0.04, size.width * 0.64, size.height * 0.14)
      ..quadraticBezierTo(size.width * 0.84, size.height * 0.12, size.width, size.height * 0.22)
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
