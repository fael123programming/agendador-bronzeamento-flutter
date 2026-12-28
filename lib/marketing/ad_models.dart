import 'dart:convert';

enum AdCategory {
  luxury('luxury', 'Luxo & Editorial'),
  photo('photo', 'Com Foto'),
  commercial('commercial', 'Comerciais'),
  minimal('minimal', 'Traço Fino');

  const AdCategory(this.id, this.label);
  final String id;
  final String label;
}

enum AdStyle {
  editorial(
    'editorial',
    'Capa Editorial',
    'Serifa de revista e moldura champagne',
    AdCategory.luxury,
  ),
  boutique(
    'boutique',
    'Boutique Creme',
    'Clean refinado com a logo da marca',
    AdCategory.luxury,
  ),
  blackGold(
    'black_gold',
    'Luxo Black & Gold',
    'Preto ônix e ouro sofisticado',
    AdCategory.luxury,
  ),
  solar(
    'solar',
    'Solar Dourado',
    'Luz dourada vibrante e elegante',
    AdCategory.luxury,
  ),
  tropical(
    'tropical',
    'Pôr do Sol',
    'Crepúsculo quente com moldura dourada',
    AdCategory.luxury,
  ),
  photoDay(
    'photo_day',
    'Foto & Vidro',
    'Fotografia com cartão translúcido',
    AdCategory.photo,
  ),
  polaroid(
    'polaroid',
    'Moldura Marquinha',
    '1 foto ou Antes & Depois sem cobrir a pele',
    AdCategory.photo,
  ),
  schedule(
    'schedule',
    'Quadro de Horários',
    'Grade elegante de horários e vagas',
    AdCategory.commercial,
  ),
  packages(
    'packages',
    'Vitrine de Ofertas',
    'Destaque de pacotes, serviços e valor',
    AdCategory.commercial,
  ),
  careGuide(
    'care_guide',
    'Guia de Cuidados',
    'Checklist de dicas pré e pós-bronze',
    AdCategory.commercial,
  ),
  testimonial(
    'testimonial',
    'Depoimento 5★',
    'Avaliação de cliente com 5 estrelas',
    AdCategory.commercial,
  ),
  beach(
    'beach',
    'Brisa do Mar',
    'Mar e coqueiro em traço fino dourado',
    AdCategory.minimal,
  ),
  pool(
    'pool',
    'Resort & Piscina',
    'Água cristalina e linhas minimalistas',
    AdCategory.minimal,
  ),
  palms(
    'palms',
    'Palmeiras',
    'Folhagens em traço fino ao entardecer',
    AdCategory.minimal,
  ),
  bikiniLine(
    'bikini_line',
    'Atelier Biquínis',
    'Modelos de marquinha em line-art',
    AdCategory.minimal,
  ),
  mannequin(
    'mannequin',
    'Arcos Boutique',
    'Vitrine minimalista em arcos finos',
    AdCategory.minimal,
  ),
  summer(
    'summer',
    'Essência Solar',
    'Chapéu, óculos e sol em traço fino',
    AdCategory.minimal,
  );

  const AdStyle(this.dbValue, this.label, this.description, this.category);
  final String dbValue;
  final String label;
  final String description;
  final AdCategory category;

  bool get usesPhoto => this == AdStyle.photoDay || this == AdStyle.polaroid;

  bool get isDailyRotation =>
      category == AdCategory.luxury || category == AdCategory.minimal;

  static AdStyle fromDb(String? raw) {
    for (final value in AdStyle.values) {
      if (value.dbValue == raw) return value;
    }
    return AdStyle.editorial;
  }
}

enum AdFormat {
  story('story', 'Stories (9:16)', 9 / 16, 1080, 1920),
  portrait('portrait', 'Retrato (4:5)', 4 / 5, 1080, 1350),
  square('square', 'Feed (1:1)', 1.0, 1080, 1080);

  const AdFormat(
    this.dbValue,
    this.label,
    this.aspectRatio,
    this.exportWidth,
    this.exportHeight,
  );

  final String dbValue;
  final String label;
  final double aspectRatio;
  final int exportWidth;
  final int exportHeight;

  static AdFormat fromDb(String? raw) {
    for (final value in AdFormat.values) {
      if (value.dbValue == raw) return value;
    }
    return AdFormat.story;
  }
}

enum AdPalette {
  auto('auto', 'Original'),
  champagne('champagne', 'Creme & Ouro'),
  blackGold('black_gold', 'Ônix & Ouro'),
  terracotta('terracotta', 'Terracota'),
  cacao('cacao', 'Bronze Cacau'),
  roseGold('rose_gold', 'Rosé & Nude'),
  resortBlue('resort_blue', 'Azul Resort');

  const AdPalette(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AdPalette fromDb(String? raw) {
    for (final value in AdPalette.values) {
      if (value.dbValue == raw) return value;
    }
    return AdPalette.auto;
  }
}

enum AdFontPair {
  auto('auto', 'Padrão do modelo'),
  editorial('editorial', 'Editorial Vogue'),
  modern('modern', 'Moderno Clean'),
  signature('signature', 'Assinatura Cursiva');

  const AdFontPair(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AdFontPair fromDb(String? raw) {
    for (final value in AdFontPair.values) {
      if (value.dbValue == raw) return value;
    }
    return AdFontPair.auto;
  }
}

enum AdTextPosition {
  auto('auto', 'Automática'),
  top('top', 'Topo'),
  center('center', 'Centro'),
  bottom('bottom', 'Base');

  const AdTextPosition(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AdTextPosition fromDb(String? raw) {
    for (final value in AdTextPosition.values) {
      if (value.dbValue == raw) return value;
    }
    return AdTextPosition.auto;
  }
}

enum CatalogTheme {
  schedule('schedule', 'Horários & Vagas', AdStyle.schedule),
  packages('packages', 'Promoção & Pacotes', AdStyle.packages),
  result('result', 'Marquinha / Antes e Depois', AdStyle.polaroid),
  preCare('pre_care', 'Cuidados Pré-Bronze', AdStyle.careGuide),
  postCare('post_care', 'Cuidados Pós-Bronze', AdStyle.careGuide),
  testimonial('testimonial', 'Depoimento 5 Estrelas', AdStyle.testimonial),
  editorial('editorial', 'Editorial & Especial', AdStyle.editorial);

  const CatalogTheme(this.dbValue, this.label, this.defaultStyle);
  final String dbValue;
  final String label;
  final AdStyle defaultStyle;

  static CatalogTheme fromDb(String? raw) {
    for (final value in CatalogTheme.values) {
      if (value.dbValue == raw) return value;
    }
    return CatalogTheme.schedule;
  }
}

class CuratedPhoto {
  const CuratedPhoto(this.id, this.label, this.assetPath);

  final String id;
  final String label;
  final String assetPath;

  String get ref => 'asset:$assetPath';

  static const List<CuratedPhoto> gallery = [
    CuratedPhoto(
      'marquinha',
      'Marquinha Definida',
      'assets/ad_backgrounds/marquinha.jpg',
    ),
    CuratedPhoto(
      'bronze_mar',
      'Bronze & Mar',
      'assets/ad_backgrounds/bronze_mar.jpg',
    ),
    CuratedPhoto(
      'cuidado_sol',
      'Sol & Cuidado',
      'assets/ad_backgrounds/cuidado_sol.jpg',
    ),
    CuratedPhoto(
      'brilho_verao',
      'Brilho de Verão',
      'assets/ad_backgrounds/brilho_verao.jpg',
    ),
    CuratedPhoto(
      'luz_dourada',
      'Luz Dourada',
      'assets/ad_backgrounds/luz_dourada.jpg',
    ),
    CuratedPhoto(
      'paraiso_azul',
      'Paraíso Azul',
      'assets/ad_backgrounds/paraiso_azul.jpg',
    ),
    CuratedPhoto(
      'editorial_areia',
      'Editorial Areia',
      'assets/ad_backgrounds/editorial_areia.jpg',
    ),
    CuratedPhoto(
      'beach_club',
      'Beach Club',
      'assets/ad_backgrounds/beach_club.jpg',
    ),
  ];

  static bool isAssetRef(String? path) =>
      path != null &&
      gallery.any((item) => item.ref == path || item.assetPath == path);

  static String? assetPathFromRef(String? path) {
    if (path == null) return null;
    if (path.startsWith('asset:')) {
      final clean = path.substring('asset:'.length);
      return gallery.any((item) => item.assetPath == clean) ? clean : null;
    }
    return gallery.any((item) => item.assetPath == path) ? path : null;
  }
}

enum WeatherMood {
  strongSun(
    'strong_sun',
    'Sol forte',
    'Sol forte hoje',
    'Clima intenso para marquinha definida',
  ),
  sunny(
    'sunny',
    'Sol aberto',
    'Sol aberto',
    'Céu limpo e luz perfeita para bronzear',
  ),
  partlyCloudy(
    'partly_cloudy',
    'Entre nuvens',
    'Sol entre nuvens',
    'Temperatura agradável e bronze suave',
  ),
  hotDay(
    'hot_day',
    'Dia quente',
    'Calor perfeito',
    'Dia quente pedindo aquele bronze natural',
  ),
  weekendSun(
    'weekend_sun',
    'Fim de semana',
    'Sol de fim de semana',
    'Pronta para brilhar no descanso',
  );

  const WeatherMood(
    this.dbValue,
    this.label,
    this.badgeText,
    this.moodHint,
  );

  final String dbValue;
  final String label;
  final String badgeText;
  final String moodHint;

  static WeatherMood fromDb(String? raw) {
    for (final value in WeatherMood.values) {
      if (value.dbValue == raw) return value;
    }
    return WeatherMood.sunny;
  }
}

class BrandProfile {
  const BrandProfile({
    this.brandName = 'Fabi Bronze',
    this.subtitle = 'Bronzeamento Natural',
    this.whatsapp = '(64) 99244-9140',
    this.instagram = '@fabibronze.piracanjuba',
    this.cta = 'Agende seu horário',
    this.extraServices =
        'Bronzeamento Natural\nProgressiva\nColoração Capilar\nMega Hair',
    this.showExtraServices = false,
    this.city = 'Piracanjuba - GO',
    this.logoPath,
  });

  final String brandName;
  final String subtitle;
  final String whatsapp;
  final String instagram;
  final String cta;
  final String extraServices;
  final bool showExtraServices;
  final String city;
  final String? logoPath;

  static const BrandProfile defaults = BrandProfile();

  List<String> get serviceList => extraServices
      .split(RegExp(r'[\n•]+'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  String get cleanInstagram {
    final value = instagram.trim();
    if (value.isEmpty) return '';
    return value.startsWith('@') ? value : '@$value';
  }

  BrandProfile copyWith({
    String? brandName,
    String? subtitle,
    String? whatsapp,
    String? instagram,
    String? cta,
    String? extraServices,
    bool? showExtraServices,
    String? city,
    String? logoPath,
    bool clearLogo = false,
  }) => BrandProfile(
    brandName: brandName ?? this.brandName,
    subtitle: subtitle ?? this.subtitle,
    whatsapp: whatsapp ?? this.whatsapp,
    instagram: instagram ?? this.instagram,
    cta: cta ?? this.cta,
    extraServices: extraServices ?? this.extraServices,
    showExtraServices: showExtraServices ?? this.showExtraServices,
    city: city ?? this.city,
    logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
  );

  factory BrandProfile.fromMap(Map<String, Object?> map) {
    String requiredStr(String key, String fallback) {
      final raw = (map[key] as String?)?.trim();
      return (raw == null || raw.isEmpty) ? fallback : raw;
    }

    String optionalStr(String key, String fallback) {
      final raw = map[key] as String?;
      return raw == null ? fallback : raw.trim();
    }

    final rawLogo = (map['logoPath'] as String?)?.trim();

    return BrandProfile(
      brandName: requiredStr('brandName', defaults.brandName),
      subtitle: requiredStr('subtitle', defaults.subtitle),
      whatsapp: optionalStr('whatsapp', defaults.whatsapp),
      instagram: optionalStr('instagram', defaults.instagram),
      cta: requiredStr('cta', defaults.cta),
      extraServices: optionalStr('extraServices', defaults.extraServices),
      showExtraServices: (map['showExtraServices'] as int? ?? 0) == 1,
      city: requiredStr('city', defaults.city),
      logoPath: (rawLogo == null || rawLogo.isEmpty) ? null : rawLogo,
    );
  }

  Map<String, Object?> toMap() => {
    'id': 1,
    'brandName': brandName.trim().isEmpty
        ? defaults.brandName
        : brandName.trim(),
    'subtitle': subtitle.trim().isEmpty ? defaults.subtitle : subtitle.trim(),
    'whatsapp': whatsapp.trim(),
    'instagram': instagram.trim(),
    'cta': cta.trim().isEmpty ? defaults.cta : cta.trim(),
    'extraServices': extraServices.trim(),
    'showExtraServices': showExtraServices ? 1 : 0,
    'city': city.trim().isEmpty ? defaults.city : city.trim(),
    'logoPath': (logoPath == null || logoPath!.trim().isEmpty)
        ? null
        : logoPath!.trim(),
  };
}

class DayAdDraft {
  const DayAdDraft({
    required this.weekKey,
    required this.weekday,
    required this.date,
    required this.style,
    required this.format,
    required this.weather,
    required this.kicker,
    required this.headline,
    required this.subheadline,
    required this.highlight,
    required this.copyIndex,
    this.photoPath,
    this.showExtraServices = false,
    this.published = false,
    this.temperatureC,
    this.weatherChosen = false,
    this.closed = false,
    this.palette = AdPalette.auto,
    this.fontPair = AdFontPair.auto,
    this.textPosition = AdTextPosition.auto,
    this.showWeather = true,
    this.showLogo = true,
    this.showContacts = true,
    this.priceTag = '',
    this.infoItems = '',
    this.photoZoom = 1.0,
    this.photoAlignX = 0.0,
    this.photoAlignY = 0.0,
    this.photoWarmth = 0.16,
    this.photoOverlay = 0.44,
    this.secondPhotoPath,
    this.secondPhotoZoom = 1.0,
    this.secondPhotoAlignX = 0.0,
    this.secondPhotoAlignY = 0.0,
    this.beforeLabel = 'ANTES',
    this.afterLabel = 'RESULTADO',
    this.customCaption = '',
    this.customId,
    this.customTheme = CatalogTheme.schedule,
    this.customTitle = '',
  });

  /// Marcam, na própria coluna `weather`, o clima escolhido à mão e o dia sem
  /// atendimento. Assim o banco e os backups continuam compatíveis.
  static const _chosenSuffix = ':manual';
  static const _closedSuffix = ':fechado';

  final String weekKey;
  final int weekday; // 1 = Segunda .. 7 = Domingo
  final DateTime date;
  final AdStyle style;
  final AdFormat format;
  final WeatherMood weather;
  final String kicker;
  final String headline;
  final String subheadline;
  final String highlight;
  final int copyIndex;
  final String? photoPath;
  final bool showExtraServices;
  final bool published;
  final int? temperatureC;
  final bool weatherChosen;
  final bool closed;

  // Liberdade visual e comercial
  final AdPalette palette;
  final AdFontPair fontPair;
  final AdTextPosition textPosition;
  final bool showWeather;
  final bool showLogo;
  final bool showContacts;
  final String priceTag;
  final String infoItems;

  // Enquadramento e tratamento de fotos (1 ou 2 fotos)
  final double photoZoom;
  final double photoAlignX;
  final double photoAlignY;
  final double photoWarmth;
  final double photoOverlay;
  final String? secondPhotoPath;
  final double secondPhotoZoom;
  final double secondPhotoAlignX;
  final double secondPhotoAlignY;
  final String beforeLabel;
  final String afterLabel;

  // Legenda editável e suporte ao Catálogo Livre
  final String customCaption;
  final int? customId;
  final CatalogTheme customTheme;
  final String customTitle;

  bool get isCustom => customId != null;

  String get storageKey =>
      isCustom ? 'extra_$customId' : '${weekKey}_$weekday';

  List<String> get parsedInfoList => infoItems
      .split(RegExp(r'[\n•,;]+'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  DayAdDraft copyWith({
    AdStyle? style,
    AdFormat? format,
    WeatherMood? weather,
    String? kicker,
    String? headline,
    String? subheadline,
    String? highlight,
    int? copyIndex,
    String? photoPath,
    bool clearPhoto = false,
    bool? showExtraServices,
    bool? published,
    int? temperatureC,
    bool clearTemperature = false,
    bool? weatherChosen,
    bool? closed,
    AdPalette? palette,
    AdFontPair? fontPair,
    AdTextPosition? textPosition,
    bool? showWeather,
    bool? showLogo,
    bool? showContacts,
    String? priceTag,
    String? infoItems,
    double? photoZoom,
    double? photoAlignX,
    double? photoAlignY,
    double? photoWarmth,
    double? photoOverlay,
    String? secondPhotoPath,
    bool clearSecondPhoto = false,
    double? secondPhotoZoom,
    double? secondPhotoAlignX,
    double? secondPhotoAlignY,
    String? beforeLabel,
    String? afterLabel,
    String? customCaption,
    int? customId,
    CatalogTheme? customTheme,
    String? customTitle,
  }) => DayAdDraft(
    weekKey: weekKey,
    weekday: weekday,
    date: date,
    style: style ?? this.style,
    format: format ?? this.format,
    weather: weather ?? this.weather,
    kicker: kicker ?? this.kicker,
    headline: headline ?? this.headline,
    subheadline: subheadline ?? this.subheadline,
    highlight: highlight ?? this.highlight,
    copyIndex: copyIndex ?? this.copyIndex,
    photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
    showExtraServices: showExtraServices ?? this.showExtraServices,
    published: published ?? this.published,
    temperatureC: clearTemperature ? null : (temperatureC ?? this.temperatureC),
    weatherChosen: weatherChosen ?? this.weatherChosen,
    closed: closed ?? this.closed,
    palette: palette ?? this.palette,
    fontPair: fontPair ?? this.fontPair,
    textPosition: textPosition ?? this.textPosition,
    showWeather: showWeather ?? this.showWeather,
    showLogo: showLogo ?? this.showLogo,
    showContacts: showContacts ?? this.showContacts,
    priceTag: priceTag ?? this.priceTag,
    infoItems: infoItems ?? this.infoItems,
    photoZoom: (photoZoom ?? this.photoZoom).clamp(1.0, 2.6),
    photoAlignX: (photoAlignX ?? this.photoAlignX).clamp(-1.0, 1.0),
    photoAlignY: (photoAlignY ?? this.photoAlignY).clamp(-1.0, 1.0),
    photoWarmth: (photoWarmth ?? this.photoWarmth).clamp(0.0, 0.65),
    photoOverlay: (photoOverlay ?? this.photoOverlay).clamp(0.05, 0.82),
    secondPhotoPath: clearSecondPhoto
        ? null
        : (secondPhotoPath ?? this.secondPhotoPath),
    secondPhotoZoom: (secondPhotoZoom ?? this.secondPhotoZoom).clamp(1.0, 2.6),
    secondPhotoAlignX:
        (secondPhotoAlignX ?? this.secondPhotoAlignX).clamp(-1.0, 1.0),
    secondPhotoAlignY:
        (secondPhotoAlignY ?? this.secondPhotoAlignY).clamp(-1.0, 1.0),
    beforeLabel: beforeLabel ?? this.beforeLabel,
    afterLabel: afterLabel ?? this.afterLabel,
    customCaption: customCaption ?? this.customCaption,
    customId: customId ?? this.customId,
    customTheme: customTheme ?? this.customTheme,
    customTitle: customTitle ?? this.customTitle,
  );

  String? encodeExtras({bool stripLocalPhotos = false}) {
    final cleanSecond = secondPhotoPath?.trim();
    final safeSecond = (cleanSecond == null || cleanSecond.isEmpty)
        ? null
        : (stripLocalPhotos && !CuratedPhoto.isAssetRef(cleanSecond)
              ? null
              : cleanSecond);
    final map = <String, Object?>{
      if (palette != AdPalette.auto) 'palette': palette.dbValue,
      if (fontPair != AdFontPair.auto) 'fontPair': fontPair.dbValue,
      if (textPosition != AdTextPosition.auto)
        'textPosition': textPosition.dbValue,
      if (!showWeather) 'showWeather': false,
      if (!showLogo) 'showLogo': false,
      if (!showContacts) 'showContacts': false,
      if (priceTag.trim().isNotEmpty) 'priceTag': priceTag.trim(),
      if (infoItems.trim().isNotEmpty) 'infoItems': infoItems.trim(),
      if (photoZoom != 1.0) 'photoZoom': photoZoom,
      if (photoAlignX != 0.0) 'photoAlignX': photoAlignX,
      if (photoAlignY != 0.0) 'photoAlignY': photoAlignY,
      if ((photoWarmth - 0.16).abs() > 0.001) 'photoWarmth': photoWarmth,
      if ((photoOverlay - 0.44).abs() > 0.001) 'photoOverlay': photoOverlay,
      if (safeSecond != null) 'secondPhotoPath': safeSecond,
      if (secondPhotoZoom != 1.0) 'secondPhotoZoom': secondPhotoZoom,
      if (secondPhotoAlignX != 0.0) 'secondPhotoAlignX': secondPhotoAlignX,
      if (secondPhotoAlignY != 0.0) 'secondPhotoAlignY': secondPhotoAlignY,
      if (beforeLabel.trim() != 'ANTES') 'beforeLabel': beforeLabel.trim(),
      if (afterLabel.trim() != 'RESULTADO') 'afterLabel': afterLabel.trim(),
      if (customCaption.trim().isNotEmpty)
        'customCaption': customCaption.trim(),
      if (copyIndex != 0 && isCustom) 'copyIndex': copyIndex,
    };
    return map.isEmpty ? null : jsonEncode(map);
  }

  static Map<String, Object?> _decodeExtras(Object? raw) {
    if (raw == null) return const {};
    if (raw is! String) throw const FormatException('Extras inválidos');
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const {};
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Formato de extras inválido');
    }
    return decoded;
  }

  static double _num(Map<String, Object?> m, String key, double fallback) {
    final v = m[key];
    if (v == null) return fallback;
    if (v is num && v.isFinite) return v.toDouble();
    throw FormatException('Campo numérico inválido: $key');
  }

  static int _nonNegInt(Map<String, Object?> m, String key, int fallback) {
    final v = m[key];
    if (v == null) return fallback;
    if (v is int && v >= 0) return v;
    throw FormatException('Campo inteiro inválido: $key');
  }

  static bool _bool(Map<String, Object?> m, String key, bool fallback) {
    final v = m[key];
    if (v == null) return fallback;
    if (v is bool) return v;
    throw FormatException('Campo booleano inválido: $key');
  }

  static String _str(Map<String, Object?> m, String key, String fallback) {
    final v = m[key];
    if (v == null) return fallback;
    if (v is String) return v;
    throw FormatException('Campo textual inválido: $key');
  }

  static String? _optStr(Map<String, Object?> m, String key) {
    final v = m[key];
    if (v == null) return null;
    if (v is String) return v;
    throw FormatException('Campo textual inválido: $key');
  }

  String _encodedWeather() => [
    weather.dbValue,
    if (weatherChosen) _chosenSuffix,
    if (closed) _closedSuffix,
  ].join();

  Map<String, Object?> toMap({bool stripLocalPhotos = false}) {
    final cleanPhoto = photoPath?.trim();
    final safePhoto = (cleanPhoto == null || cleanPhoto.isEmpty)
        ? null
        : (stripLocalPhotos && !CuratedPhoto.isAssetRef(cleanPhoto)
              ? null
              : cleanPhoto);
    return {
      'weekKey': weekKey,
      'weekday': weekday,
      'style': style.dbValue,
      'format': format.dbValue,
      'weather': _encodedWeather(),
      'kicker': kicker,
      'headline': headline,
      'subheadline': subheadline,
      'highlight': highlight,
      'copyIndex': copyIndex,
      'photoPath': safePhoto,
      'showExtraServices': showExtraServices ? 1 : 0,
      'published': published ? 1 : 0,
      'extrasJson': encodeExtras(stripLocalPhotos: stripLocalPhotos),
    };
  }

  Map<String, Object?> toCustomMap({bool stripLocalPhotos = false}) {
    final cleanPhoto = photoPath?.trim();
    final safePhoto = (cleanPhoto == null || cleanPhoto.isEmpty)
        ? null
        : (stripLocalPhotos && !CuratedPhoto.isAssetRef(cleanPhoto)
              ? null
              : cleanPhoto);
    return {
      if (customId != null && customId! > 0) 'id': customId,
      'category': customTheme.dbValue,
      'title': customTitle.trim().isEmpty
          ? customTheme.label
          : customTitle.trim(),
      'style': style.dbValue,
      'format': format.dbValue,
      'weather': _encodedWeather(),
      'kicker': kicker,
      'headline': headline,
      'subheadline': subheadline,
      'highlight': highlight,
      'photoPath': safePhoto,
      'showExtraServices': showExtraServices ? 1 : 0,
      'published': published ? 1 : 0,
      'createdAt': date.toIso8601String(),
      'extrasJson': encodeExtras(stripLocalPhotos: stripLocalPhotos),
    };
  }

  factory DayAdDraft.fromMap(
    Map<String, Object?> map, {
    required DateTime date,
  }) {
    final extras = _decodeExtras(map['extrasJson']);
    final secondRaw = _str(extras, 'secondPhotoPath', '').trim();
    return DayAdDraft(
      weekKey: map['weekKey'] as String,
      weekday: map['weekday'] as int,
      date: date,
      style: AdStyle.fromDb(map['style'] as String?),
      format: AdFormat.fromDb(map['format'] as String?),
      weather: WeatherMood.fromDb(
        (map['weather'] as String?)?.split(':').first,
      ),
      weatherChosen:
          (map['weather'] as String?)?.contains(_chosenSuffix) ?? false,
      closed: (map['weather'] as String?)?.contains(_closedSuffix) ?? false,
      kicker: (map['kicker'] as String?) ?? '',
      headline: (map['headline'] as String?) ?? '',
      subheadline: (map['subheadline'] as String?) ?? '',
      highlight: (map['highlight'] as String?) ?? '',
      copyIndex: map['copyIndex'] as int? ?? 0,
      photoPath: (map['photoPath'] as String?)?.trim().isEmpty == true
          ? null
          : map['photoPath'] as String?,
      showExtraServices: (map['showExtraServices'] as int? ?? 0) == 1,
      published: (map['published'] as int? ?? 0) == 1,
      palette: AdPalette.fromDb(_optStr(extras, 'palette')),
      fontPair: AdFontPair.fromDb(_optStr(extras, 'fontPair')),
      textPosition: AdTextPosition.fromDb(_optStr(extras, 'textPosition')),
      showWeather: _bool(extras, 'showWeather', true),
      showLogo: _bool(extras, 'showLogo', true),
      showContacts: _bool(extras, 'showContacts', true),
      priceTag: _str(extras, 'priceTag', ''),
      infoItems: _str(extras, 'infoItems', ''),
      photoZoom: _num(extras, 'photoZoom', 1.0).clamp(1.0, 2.6),
      photoAlignX: _num(extras, 'photoAlignX', 0.0).clamp(-1.0, 1.0),
      photoAlignY: _num(extras, 'photoAlignY', 0.0).clamp(-1.0, 1.0),
      photoWarmth: _num(extras, 'photoWarmth', 0.16).clamp(0.0, 0.65),
      photoOverlay: _num(extras, 'photoOverlay', 0.44).clamp(0.05, 0.82),
      secondPhotoPath: secondRaw.isEmpty ? null : secondRaw,
      secondPhotoZoom: _num(extras, 'secondPhotoZoom', 1.0).clamp(1.0, 2.6),
      secondPhotoAlignX:
          _num(extras, 'secondPhotoAlignX', 0.0).clamp(-1.0, 1.0),
      secondPhotoAlignY:
          _num(extras, 'secondPhotoAlignY', 0.0).clamp(-1.0, 1.0),
      beforeLabel: _str(extras, 'beforeLabel', 'ANTES'),
      afterLabel: _str(extras, 'afterLabel', 'RESULTADO'),
      customCaption: _str(extras, 'customCaption', ''),
    );
  }

  factory DayAdDraft.fromCustomMap(Map<String, Object?> map) {
    final extras = _decodeExtras(map['extrasJson']);
    final secondRaw = _str(extras, 'secondPhotoPath', '').trim();
    final parsedDate =
        DateTime.tryParse('${map['createdAt']}') ?? DateTime(2026, 1, 1);
    final theme = CatalogTheme.fromDb(map['category'] as String?);
    return DayAdDraft(
      weekKey: 'catalogo',
      weekday: parsedDate.weekday,
      date: parsedDate,
      customId: map['id'] as int?,
      customTheme: theme,
      customTitle: (map['title'] as String?) ?? theme.label,
      style: AdStyle.fromDb(map['style'] as String?),
      format: AdFormat.fromDb(map['format'] as String?),
      weather: WeatherMood.fromDb(
        (map['weather'] as String?)?.split(':').first,
      ),
      weatherChosen:
          (map['weather'] as String?)?.contains(_chosenSuffix) ?? false,
      closed: (map['weather'] as String?)?.contains(_closedSuffix) ?? false,
      kicker: (map['kicker'] as String?) ?? '',
      headline: (map['headline'] as String?) ?? '',
      subheadline: (map['subheadline'] as String?) ?? '',
      highlight: (map['highlight'] as String?) ?? '',
      copyIndex: _nonNegInt(extras, 'copyIndex', 0),
      photoPath: (map['photoPath'] as String?)?.trim().isEmpty == true
          ? null
          : map['photoPath'] as String?,
      showExtraServices: (map['showExtraServices'] as int? ?? 0) == 1,
      published: (map['published'] as int? ?? 0) == 1,
      palette: AdPalette.fromDb(_optStr(extras, 'palette')),
      fontPair: AdFontPair.fromDb(_optStr(extras, 'fontPair')),
      textPosition: AdTextPosition.fromDb(_optStr(extras, 'textPosition')),
      showWeather: _bool(extras, 'showWeather', true),
      showLogo: _bool(extras, 'showLogo', true),
      showContacts: _bool(extras, 'showContacts', true),
      priceTag: _str(extras, 'priceTag', ''),
      infoItems: _str(extras, 'infoItems', ''),
      photoZoom: _num(extras, 'photoZoom', 1.0).clamp(1.0, 2.6),
      photoAlignX: _num(extras, 'photoAlignX', 0.0).clamp(-1.0, 1.0),
      photoAlignY: _num(extras, 'photoAlignY', 0.0).clamp(-1.0, 1.0),
      photoWarmth: _num(extras, 'photoWarmth', 0.16).clamp(0.0, 0.65),
      photoOverlay: _num(extras, 'photoOverlay', 0.44).clamp(0.05, 0.82),
      secondPhotoPath: secondRaw.isEmpty ? null : secondRaw,
      secondPhotoZoom: _num(extras, 'secondPhotoZoom', 1.0).clamp(1.0, 2.6),
      secondPhotoAlignX:
          _num(extras, 'secondPhotoAlignX', 0.0).clamp(-1.0, 1.0),
      secondPhotoAlignY:
          _num(extras, 'secondPhotoAlignY', 0.0).clamp(-1.0, 1.0),
      beforeLabel: _str(extras, 'beforeLabel', 'ANTES'),
      afterLabel: _str(extras, 'afterLabel', 'RESULTADO'),
      customCaption: _str(extras, 'customCaption', ''),
    );
  }
}
