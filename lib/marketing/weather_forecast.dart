import 'dart:convert';
import 'dart:io';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';

class DailyWeather {
  const DailyWeather({
    required this.dateKey,
    required this.mood,
    required this.maxTempC,
  });

  final String dateKey; // YYYY-MM-DD
  final WeatherMood mood;
  final int maxTempC;
}

/// Busca gratuita da previsão de 7 dias via Open-Meteo (sem chave de API).
/// Coordenadas padrão: Piracanjuba - GO (-17.3039, -49.0178).
class WeatherForecastService {
  WeatherForecastService({
    this.latitude = -17.3039,
    this.longitude = -49.0178,
    Future<String> Function(Uri uri)? fetchBody,
  }) : _fetchBody = fetchBody ?? _defaultFetch;

  final double latitude;
  final double longitude;
  final Future<String> Function(Uri uri) _fetchBody;

  static Future<String> _defaultFetch(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Status ${response.statusCode}', uri: uri);
      }
      return await response.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, DailyWeather>> fetchWeekForecast() async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'daily': 'weather_code,temperature_2m_max',
      'timezone': 'America/Sao_Paulo',
      'forecast_days': '7',
    });
    final body = await _fetchBody(uri);
    return parseResponse(body);
  }

  static Map<String, DailyWeather> parseResponse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, Object?>) return const {};
    final daily = decoded['daily'];
    if (daily is! Map<String, Object?>) return const {};
    final times = daily['time'];
    final codes = daily['weather_code'];
    final temps = daily['temperature_2m_max'];
    if (times is! List || codes is! List || temps is! List) return const {};
    final count = [times.length, codes.length, temps.length]
        .reduce((a, b) => a < b ? a : b);
    final result = <String, DailyWeather>{};
    for (var i = 0; i < count; i++) {
      final dateKey = times[i]?.toString();
      final code = (codes[i] as num?)?.toInt();
      final temp = (temps[i] as num?)?.round();
      if (dateKey == null || code == null || temp == null) continue;
      final parsedDate = DateTime.tryParse(dateKey);
      result[dateKey] = DailyWeather(
        dateKey: dateKey,
        mood: moodFromWmo(
          code,
          temp,
          isWeekend:
              parsedDate != null &&
              (parsedDate.weekday == DateTime.saturday ||
                  parsedDate.weekday == DateTime.sunday),
        ),
        maxTempC: temp,
      );
    }
    return result;
  }

  /// Mapeia código WMO + temperatura máxima para o clima das artes.
  static WeatherMood moodFromWmo(
    int wmoCode,
    int maxTempC, {
    bool isWeekend = false,
  }) {
    if (wmoCode == 0) {
      if (maxTempC >= 32) return WeatherMood.strongSun;
      if (isWeekend) return WeatherMood.weekendSun;
      return WeatherMood.sunny;
    }
    if (wmoCode == 1) {
      if (maxTempC >= 31) return WeatherMood.hotDay;
      if (isWeekend) return WeatherMood.weekendSun;
      return WeatherMood.sunny;
    }
    if (wmoCode == 2 || wmoCode == 3) {
      return maxTempC >= 30 ? WeatherMood.hotDay : WeatherMood.partlyCloudy;
    }
    return WeatherMood.partlyCloudy;
  }
}
