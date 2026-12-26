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

typedef ForecastPlace = ({double latitude, double longitude});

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

  static const _states = {
    'ac': 'acre',
    'al': 'alagoas',
    'ap': 'amapa',
    'am': 'amazonas',
    'ba': 'bahia',
    'ce': 'ceara',
    'df': 'distrito federal',
    'es': 'espirito santo',
    'go': 'goias',
    'ma': 'maranhao',
    'mt': 'mato grosso',
    'ms': 'mato grosso do sul',
    'mg': 'minas gerais',
    'pa': 'para',
    'pb': 'paraiba',
    'pr': 'parana',
    'pe': 'pernambuco',
    'pi': 'piaui',
    'rj': 'rio de janeiro',
    'rn': 'rio grande do norte',
    'rs': 'rio grande do sul',
    'ro': 'rondonia',
    'rr': 'roraima',
    'sc': 'santa catarina',
    'sp': 'sao paulo',
    'se': 'sergipe',
    'to': 'tocantins',
  };

  static String _plain(String text) {
    const accents = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const letters = 'aaaaaeeeeiiiiooooouuuuc';
    return text
        .toLowerCase()
        .split('')
        .map((c) {
          final i = accents.indexOf(c);
          return i < 0 ? c : letters[i];
        })
        .join()
        .replaceAll(RegExp('[^a-z0-9]+'), ' ')
        .trim();
  }

  /// Separa "Uberlândia - MG", "Uberlândia MG" ou "Uberlândia, Minas Gerais"
  /// em nome e estado. O hífen de "Ji-Paraná" faz parte do nome.
  static ({String name, String? state}) _splitCity(String city) {
    final text = city.trim();
    final separators = RegExp(
      r'\s*[,/(]\s*|\s+[-–]\s*|[-–](?=[A-Za-z]{2}$)|\s+',
    );
    for (final separator in separators.allMatches(text)) {
      final tail = _plain(text.substring(separator.end));
      // Só um separador claro indica o nome do estado por extenso.
      final explicit = separator[0]!.trim().isNotEmpty;
      final state =
          _states[tail] ??
          (explicit && _states.containsValue(tail) ? tail : null);
      if (state != null) {
        return (name: text.substring(0, separator.start).trim(), state: state);
      }
    }
    return (name: text, state: null);
  }

  /// Localiza a cidade dos dados da marca. Devolve null se não a encontrar.
  Future<ForecastPlace?> locate(String city) async {
    if (_plain(city).contains('piracanjuba')) {
      return (latitude: latitude, longitude: longitude);
    }
    final (:name, :state) = _splitCity(city);
    final plainName = _plain(name);
    final body = await _fetchBody(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': name,
        'count': '20',
        'language': 'pt',
        'format': 'json',
        'countryCode': 'BR',
      }),
    );
    final decoded = jsonDecode(body);
    final results = decoded is Map<String, Object?> ? decoded['results'] : null;
    if (results is! List) return null;
    // A API já ordena por relevância: vale o primeiro povoado com o mesmo nome.
    for (final item in results.whereType<Map<String, Object?>>()) {
      final lat = item['latitude'], lon = item['longitude'];
      if (lat is num &&
          lon is num &&
          '${item['feature_code']}'.startsWith('PPL') &&
          _plain('${item['name']}') == plainName &&
          (state == null || _plain('${item['admin1']}') == state)) {
        return (latitude: lat.toDouble(), longitude: lon.toDouble());
      }
    }
    return null;
  }

  Future<Map<String, DailyWeather>> fetchWeekForecast({
    ForecastPlace? place,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': (place?.latitude ?? latitude).toStringAsFixed(4),
      'longitude': (place?.longitude ?? longitude).toStringAsFixed(4),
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
