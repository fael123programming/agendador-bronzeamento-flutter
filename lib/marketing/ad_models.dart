enum AdStyle {
  beach('beach', 'Praia', 'Mar, areia, coqueiro e guarda-sol'),
  pool('pool', 'Piscina', 'Água azul, boia e deck'),
  palms('palms', 'Coqueiros', 'Silhuetas ao entardecer'),
  bikiniLine('bikini_line', 'Varal de Biquínis', 'Biquínis coloridos no varal'),
  mannequin('mannequin', 'Manequins', 'Modelos de biquíni na vitrine'),
  summer('summer', 'Itens de Verão', 'Chapéu, óculos, chinelo e água de coco'),
  solar('solar', 'Solar Dourado', 'Vibrante e ensolarado'),
  boutique('boutique', 'Boutique Creme', 'Clean com a logo da marca'),
  blackGold('black_gold', 'Luxo Black & Gold', 'Preto e ouro sofisticado'),
  tropical('tropical', 'Pôr do Sol', 'Clima tropical e cursiva'),
  photoDay('photo_day', 'Foto do Dia', 'Com foto real do estúdio');

  const AdStyle(this.dbValue, this.label, this.description);
  final String dbValue;
  final String label;
  final String description;

  static AdStyle fromDb(String? raw) {
    for (final value in AdStyle.values) {
      if (value.dbValue == raw) return value;
    }
    return AdStyle.solar;
  }
}

enum AdFormat {
  story('story', 'Stories (9:16)', 9 / 16, 1080, 1920),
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

  static AdFormat fromDb(String? raw) =>
      raw == 'square' ? AdFormat.square : AdFormat.story;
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
  });

  final String brandName;
  final String subtitle;
  final String whatsapp;
  final String instagram;
  final String cta;
  final String extraServices;
  final bool showExtraServices;
  final String city;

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
  }) => BrandProfile(
    brandName: brandName ?? this.brandName,
    subtitle: subtitle ?? this.subtitle,
    whatsapp: whatsapp ?? this.whatsapp,
    instagram: instagram ?? this.instagram,
    cta: cta ?? this.cta,
    extraServices: extraServices ?? this.extraServices,
    showExtraServices: showExtraServices ?? this.showExtraServices,
    city: city ?? this.city,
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

    return BrandProfile(
      brandName: requiredStr('brandName', defaults.brandName),
      subtitle: requiredStr('subtitle', defaults.subtitle),
      whatsapp: optionalStr('whatsapp', defaults.whatsapp),
      instagram: optionalStr('instagram', defaults.instagram),
      cta: requiredStr('cta', defaults.cta),
      extraServices: optionalStr('extraServices', defaults.extraServices),
      showExtraServices: (map['showExtraServices'] as int? ?? 0) == 1,
      city: requiredStr('city', defaults.city),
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
  });

  /// Marcam, na própria coluna `weather`, o clima escolhido à mão e o dia sem
  /// atendimento. Assim o banco e os backups continuam na mesma versão.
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

  /// O clima foi escolhido à mão e a previsão não deve trocá-lo.
  final bool weatherChosen;

  /// Não haverá atendimento: a arte vira um aviso e deixa de citar o clima.
  final bool closed;

  String get storageKey => '${weekKey}_$weekday';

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
  );

  Map<String, Object?> toMap() => {
    'weekKey': weekKey,
    'weekday': weekday,
    'style': style.dbValue,
    'format': format.dbValue,
    'weather': [
      weather.dbValue,
      if (weatherChosen) _chosenSuffix,
      if (closed) _closedSuffix,
    ].join(),
    'kicker': kicker,
    'headline': headline,
    'subheadline': subheadline,
    'highlight': highlight,
    'copyIndex': copyIndex,
    'photoPath': photoPath,
    'showExtraServices': showExtraServices ? 1 : 0,
    'published': published ? 1 : 0,
  };

  factory DayAdDraft.fromMap(
    Map<String, Object?> map, {
    required DateTime date,
  }) => DayAdDraft(
    weekKey: map['weekKey'] as String,
    weekday: map['weekday'] as int,
    date: date,
    style: AdStyle.fromDb(map['style'] as String?),
    format: AdFormat.fromDb(map['format'] as String?),
    weather: WeatherMood.fromDb((map['weather'] as String?)?.split(':').first),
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
  );
}
