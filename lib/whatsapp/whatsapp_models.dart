import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:flutter/material.dart';

enum WhatsAppVoice {
  personal(
    'personal',
    '1ª pessoa (Eu)',
    'Como você mesma falando com a cliente',
  ),
  studio(
    'studio',
    'Nome do espaço',
    'Em nome do estúdio e da equipe',
  );

  const WhatsAppVoice(this.dbValue, this.label, this.description);
  final String dbValue;
  final String label;
  final String description;

  static WhatsAppVoice fromDb(String? raw) {
    for (final value in WhatsAppVoice.values) {
      if (value.dbValue == raw) return value;
    }
    return WhatsAppVoice.personal;
  }
}

enum WhatsAppTopic {
  packages(
    'packages',
    'Pacote',
    'Saldo de bronzes ou renovação',
    Icons.loyalty_outlined,
  ),
  weather(
    'weather',
    'Clima e sol',
    'Previsão e temperatura do dia',
    Icons.wb_sunny_outlined,
  ),
  weekday(
    'weekday',
    'Dia da semana',
    'Agenda e ritmo da semana',
    Icons.event_available_outlined,
  ),
  missing(
    'missing',
    'Saudade',
    'Clientes sumidas ou sem 1º bronze',
    Icons.favorite_border_rounded,
  ),
  postCare(
    'post_care',
    'Pós-bronze',
    'Cuidados e retorno pós-sessão',
    Icons.auto_awesome_outlined,
  ),
  preCare(
    'pre_care',
    'Pré-bronze',
    'Confirmação e preparo da pele',
    Icons.checklist_rtl_rounded,
  ),
  promo(
    'promo',
    'Oferta e amigas',
    'Condição especial e bronze em dupla',
    Icons.card_giftcard_outlined,
  ),
  custom(
    'custom',
    'Meus modelos',
    'Mensagens criadas por você',
    Icons.bookmark_outline_rounded,
  ),
  quick(
    'quick',
    'Saudação rápida',
    'Oi curto para conversa livre',
    Icons.bolt_rounded,
  );

  const WhatsAppTopic(this.dbValue, this.label, this.subtitle, this.icon);
  final String dbValue;
  final String label;
  final String subtitle;
  final IconData icon;

  static bool isValidDbValue(String? raw) =>
      WhatsAppTopic.values.any((t) => t.dbValue == raw);

  static WhatsAppTopic fromDb(String? raw) {
    for (final value in WhatsAppTopic.values) {
      if (value.dbValue == raw) return value;
    }
    return WhatsAppTopic.custom;
  }
}

class CustomWhatsAppTemplate {
  const CustomWhatsAppTemplate({
    required this.id,
    required this.topic,
    required this.title,
    required this.body,
    required this.createdAt,
  });

  CustomWhatsAppTemplate.toSave({
    required this.topic,
    required this.title,
    required this.body,
    DateTime? createdAt,
  }) : id = -1,
       createdAt = createdAt ?? DateTime.now();

  final int id;
  final WhatsAppTopic topic;
  final String title;
  final String body;
  final DateTime createdAt;

  static const int maxTitleLength = 120;
  static const int maxBodyLength = 4000;

  bool get valid {
    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    return cleanTitle.isNotEmpty &&
        cleanTitle.length <= maxTitleLength &&
        cleanBody.isNotEmpty &&
        cleanBody.length <= maxBodyLength;
  }

  CustomWhatsAppTemplate copyWith({
    int? id,
    WhatsAppTopic? topic,
    String? title,
    String? body,
    DateTime? createdAt,
  }) => CustomWhatsAppTemplate(
    id: id ?? this.id,
    topic: topic ?? this.topic,
    title: title ?? this.title,
    body: body ?? this.body,
    createdAt: createdAt ?? this.createdAt,
  );

  factory CustomWhatsAppTemplate.fromMap(Map<String, Object?> map) {
    try {
      final rawTopic = map['topic'];
      final rawTitle = map['title'];
      final rawBody = map['body'];
      final rawCreated = map['createdAt'];
      if (rawTopic is! String ||
          !WhatsAppTopic.isValidDbValue(rawTopic) ||
          rawTitle is! String ||
          rawTitle.trim().isEmpty ||
          rawBody is! String ||
          rawBody.trim().isEmpty ||
          rawCreated is! String) {
        throw const FormatException('Campos inválidos no modelo');
      }
      return CustomWhatsAppTemplate(
        id: (map['id'] as int?) ?? -1,
        topic: WhatsAppTopic.fromDb(rawTopic),
        title: rawTitle.trim(),
        body: rawBody.trim(),
        createdAt: DateTime.parse(rawCreated),
      );
    } catch (e) {
      throw FormatException('Invalid WhatsApp template: $e');
    }
  }

  Map<String, Object?> toMap() => {
    'topic': topic.dbValue,
    'title': title.trim(),
    'body': body.trim(),
    'createdAt': createdAt.toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is CustomWhatsAppTemplate && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

typedef WeatherSnapshot = ({
  WeatherMood mood,
  int? maxTempC,
  bool closed,
  bool fromForecast,
});

class WhatsAppMessageOption {
  const WhatsAppMessageOption({
    required this.title,
    required this.body,
    this.customTemplate,
  });

  final String title;
  final String body;
  final CustomWhatsAppTemplate? customTemplate;

  bool get isCustom => customTemplate != null;
}

class ClientMessageContext {
  const ClientMessageContext({
    required this.client,
    required this.now,
    required this.brandName,
    required this.rawCity,
    required this.showExtraServices,
    required this.extraServices,
    this.activePackage,
    required this.totalRemainingBronzes,
    required this.completedPackagesCount,
    required this.totalBronzesDone,
    this.lastBronzeDate,
    this.singlePriceFormatted,
    this.todayWeather,
    this.tomorrowWeather,
  });

  final Client client;
  final DateTime now;
  final String brandName;
  final String rawCity;
  final bool showExtraServices;
  final List<String> extraServices;
  final BronzePackage? activePackage;
  final int totalRemainingBronzes;
  final int completedPackagesCount;
  final int totalBronzesDone;
  final DateTime? lastBronzeDate;
  final String? singlePriceFormatted;
  final WeatherSnapshot? todayWeather;
  final WeatherSnapshot? tomorrowWeather;

  String get firstName {
    final parts = client.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return client.name.trim();
    return parts.first;
  }

  String get greeting => now.hour < 12
      ? 'Bom dia'
      : now.hour < 18
      ? 'Boa tarde'
      : 'Boa noite';

  String get cleanBrandName {
    final trimmed = brandName.trim();
    return trimmed.isEmpty ? BrandProfile.defaults.brandName : trimmed;
  }

  /// Nome limpo da cidade sem sufixo de UF (ex.: "Piracanjuba" de "Piracanjuba - GO").
  String get cityName {
    final text = rawCity.trim();
    if (text.isEmpty) return 'sua cidade';
    final split = text.split(RegExp(r'\s*[-–,/]\s*'));
    final first = split.first.trim();
    return first.isEmpty ? text : first;
  }

  int? get daysSinceLastBronze {
    final last = lastBronzeDate;
    if (last == null) return null;
    final todayOnly = DateTime(now.year, now.month, now.day);
    final lastOnly = DateTime(last.year, last.month, last.day);
    final diff = todayOnly.difference(lastOnly).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get daysSinceRegistration {
    final todayOnly = DateTime(now.year, now.month, now.day);
    final sinceOnly = DateTime(
      client.since.year,
      client.since.month,
      client.since.day,
    );
    final diff = todayOnly.difference(sinceOnly).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Após as 16h (ou se hoje estiver fechado), o sol de hoje já passou para
  /// fins de convite; olhamos então para amanhã.
  bool get targetWeatherIsTomorrow =>
      now.hour >= 16 || (todayWeather?.closed ?? false);

  WeatherSnapshot? get targetWeather =>
      targetWeatherIsTomorrow ? tomorrowWeather : todayWeather;

  /// Verdadeiro quando o dia-alvo (hoje antes das 16h, ou amanhã após as 16h)
  /// está marcado como fechado na aba Anúncios.
  bool get targetDayClosed => targetWeather?.closed ?? false;

  bool get hasLiveForecast =>
      (todayWeather?.fromForecast ?? false) ||
      (tomorrowWeather?.fromForecast ?? false);

  /// Assunto sugerido automaticamente a partir dos dados reais da cliente.
  WhatsAppTopic get recommendedTopic {
    final days = daysSinceLastBronze;
    if (days != null && days <= 2) {
      return WhatsAppTopic.postCare;
    }
    if (totalRemainingBronzes > 0) {
      return WhatsAppTopic.packages;
    }
    if ((days != null && days >= 30) ||
        (totalBronzesDone == 0 && daysSinceRegistration >= 7)) {
      return WhatsAppTopic.missing;
    }
    final weather = targetWeather;
    if (weather != null &&
        weather.fromForecast &&
        !weather.closed &&
        weather.mood != WeatherMood.partlyCloudy) {
      return WhatsAppTopic.weather;
    }
    return WhatsAppTopic.weekday;
  }

  /// Etiquetas curtas mostradas no cabeçalho da tela para situar a bronzeadora.
  List<String> get summaryTags {
    final tags = <String>[];
    final pkg = activePackage;
    if (pkg != null && pkg.isActive) {
      if (totalRemainingBronzes > pkg.remainingBronzes) {
        tags.add(
          'Pacotes • $totalRemainingBronzes ${totalRemainingBronzes == 1 ? "restante" : "restantes"}',
        );
      } else {
        tags.add(
          'Pacote • ${pkg.remainingBronzes} de ${pkg.totalBronzes} ${pkg.remainingBronzes == 1 ? "restante" : "restantes"}',
        );
      }
    } else if (completedPackagesCount > 0) {
      tags.add('Já teve pacote');
    }

    final days = daysSinceLastBronze;
    if (days == null) {
      tags.add('Sem bronzes ainda');
    } else if (days == 0) {
      tags.add('Bronze hoje');
    } else if (days == 1) {
      tags.add('Bronze ontem');
    } else {
      tags.add('Último bronze há $days dias');
    }

    final weather = targetWeather;
    if (weather != null && weather.fromForecast && !weather.closed) {
      final prefix = targetWeatherIsTomorrow ? 'Amanhã: ' : 'Hoje: ';
      final temp = weather.maxTempC != null ? ' (${weather.maxTempC}°C)' : '';
      tags.add('$prefix${weather.mood.label}$temp');
    }
    return tags;
  }
}
