import 'dart:io';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/marketing/weather_forecast.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AdController extends GetxController {
  AdController({
    DateTime Function()? clock,
    WeatherForecastService? weatherService,
  }) : clock = clock ?? DateTime.now,
       _weatherService = weatherService ?? WeatherForecastService() {
    weekStart = AdCopyBank.mondayOf(this.clock()).obs;
  }

  final DateTime Function() clock;
  final WeatherForecastService _weatherService;
  final _db = DatabaseHelper();

  final brand = BrandProfile.defaults.obs;
  late final Rx<DateTime> weekStart;
  final days = <DayAdDraft>[].obs;
  final loadingWeather = false.obs;
  final weatherStatus = RxnString();
  final Map<String, DailyWeather> _forecastCache = {};
  int _loadToken = 0;

  String get weekKey => AdCopyBank.weekKeyFor(weekStart.value);

  int get publishedCount => days.where((d) => d.published).length;

  Future<void> init() async {
    brand.value = await _db.selectBrandProfile();
    await loadWeek(weekStart.value);
  }

  Future<void> loadWeek(DateTime anyDateInWeek) async {
    final token = ++_loadToken;
    final monday = AdCopyBank.mondayOf(anyDateInWeek);
    weekStart.value = monday;
    final key = AdCopyBank.weekKeyFor(monday);
    final generated = AdCopyBank.generateWeek(monday, brand: brand.value);
    final savedRows = await _db.selectWeeklyAds(key);
    if (token != _loadToken) return;
    final merged = <DayAdDraft>[];
    for (final base in generated) {
      final saved = savedRows[base.weekday];
      var item = saved == null
          ? base
          : DayAdDraft.fromMap(saved, date: base.date);
      final dateKey = _dateKey(base.date);
      final forecast = _forecastCache[dateKey];
      if (forecast != null) {
        item = item.copyWith(
          temperatureC: forecast.maxTempC,
          weather: saved == null ? forecast.mood : null,
        );
      }
      merged.add(item);
    }
    days.assignAll(merged);
  }

  Future<void> shiftWeek(int deltaWeeks) {
    final monday = weekStart.value;
    return loadWeek(DateTime(monday.year, monday.month, monday.day + 7 * deltaWeeks));
  }

  Future<void> goToCurrentWeek() => loadWeek(clock());

  Future<void> updateDraft(DayAdDraft updated) async {
    final index = days.indexWhere(
      (d) => d.weekKey == updated.weekKey && d.weekday == updated.weekday,
    );
    final previousPhoto = index >= 0 ? days[index].photoPath : null;
    await _db.saveWeeklyAd(updated);
    final freshIndex = days.indexWhere(
      (d) => d.weekKey == updated.weekKey && d.weekday == updated.weekday,
    );
    if (freshIndex >= 0) {
      days[freshIndex] = updated;
    }
    if (previousPhoto != null && previousPhoto != updated.photoPath) {
      await _deleteManagedPhoto(previousPhoto);
    }
  }

  Future<void> cycleCopy(DayAdDraft draft) async {
    final options = AdCopyBank.copiesForWeekday(draft.weekday);
    final nextIndex = (draft.copyIndex + 1) % options.length;
    final copy = options[nextIndex];
    await updateDraft(
      draft.copyWith(
        kicker: copy.kicker,
        headline: copy.headline,
        subheadline: copy.subheadline,
        highlight: copy.highlight,
        copyIndex: nextIndex,
      ),
    );
  }

  Future<void> markPublished(DayAdDraft draft, {bool published = true}) async {
    final current = days.firstWhereOrNull(
      (d) => d.weekKey == draft.weekKey && d.weekday == draft.weekday,
    );
    await updateDraft((current ?? draft).copyWith(published: published));
  }

  Future<void> resetCurrentWeek() async {
    final photosToDelete = days
        .map((d) => d.photoPath)
        .whereType<String>()
        .toList();
    await _db.deleteWeeklyAds(weekKey);
    await loadWeek(weekStart.value);
    for (final path in photosToDelete) {
      await _deleteManagedPhoto(path);
    }
  }

  Future<void> saveBrand(BrandProfile updated) async {
    await _db.saveBrandProfile(updated);
    brand.value = updated;
    if (days.isNotEmpty) {
      await loadWeek(weekStart.value);
    }
  }

  Future<bool> syncWeatherForecast() async {
    if (loadingWeather.value) return false;
    loadingWeather.value = true;
    weatherStatus.value = null;
    try {
      final forecast = await _weatherService.fetchWeekForecast();
      if (forecast.isEmpty) {
        weatherStatus.value = 'Previsão indisponível no momento.';
        return false;
      }
      _forecastCache.addAll(forecast);
      final snapshot = days.toList();
      var applied = 0;
      for (final d in snapshot) {
        final info = _forecastCache[_dateKey(d.date)];
        if (info != null) {
          final current = days.firstWhereOrNull(
            (item) => item.weekKey == d.weekKey && item.weekday == d.weekday,
          );
          final target = current ?? d;
          final updated = target.copyWith(
            weather: info.mood,
            temperatureC: info.maxTempC,
          );
          await _db.saveWeeklyAd(updated);
          final idx = days.indexWhere(
            (item) => item.weekKey == updated.weekKey && item.weekday == updated.weekday,
          );
          if (idx >= 0) days[idx] = updated;
          applied++;
        }
      }
      final city = brand.value.city.trim();
      final isPiracanjuba = city.toLowerCase().contains('piracanjuba');
      final locationLabel = isPiracanjuba && city.isNotEmpty
          ? city
          : 'Piracanjuba - GO';
      weatherStatus.value = applied > 0
          ? 'Clima atualizado para $locationLabel ($applied dias).'
          : 'Previsão disponível apenas para os próximos 7 dias.';
      return applied > 0;
    } catch (_) {
      weatherStatus.value =
          'Não foi possível consultar o clima agora. Você pode escolher o clima manualmente.';
      return false;
    } finally {
      loadingWeather.value = false;
    }
  }

  Future<void> _deleteManagedPhoto(String photoPath) async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final photosDir = Directory(p.join(docs.path, 'ad_photos'));
      final canonicalDir = p.normalize(photosDir.absolute.path);
      final canonicalFile = p.normalize(File(photoPath).absolute.path);
      if (!p.isWithin(canonicalDir, canonicalFile)) return;
      final file = File(canonicalFile);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
