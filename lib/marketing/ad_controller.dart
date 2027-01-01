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
    Future<Directory> Function()? documentsDirectory,
  }) : clock = clock ?? DateTime.now,
       _weatherService = weatherService ?? WeatherForecastService(),
       _documentsDirectory =
           documentsDirectory ?? getApplicationDocumentsDirectory {
    _currentMonday = AdCopyBank.mondayOf(this.clock());
    weekStart = _currentMonday.obs;
  }

  final DateTime Function() clock;
  final WeatherForecastService _weatherService;
  final Future<Directory> Function() _documentsDirectory;
  final _db = DatabaseHelper();

  final brand = BrandProfile.defaults.obs;
  late final Rx<DateTime> weekStart;
  final days = <DayAdDraft>[].obs;
  final customAds = <DayAdDraft>[].obs;
  final loadingWeather = false.obs;
  final weatherStatus = RxnString();
  final Map<String, DailyWeather> _forecastCache = {};
  int _loadToken = 0;

  /// Segunda-feira da semana corrente na última vez em que foi conferida.
  late DateTime _currentMonday;

  String get weekKey => AdCopyBank.weekKeyFor(weekStart.value);

  int get publishedCount => days.where((d) => d.published).length;

  String get _city {
    final city = brand.value.city.trim();
    return city.isEmpty ? BrandProfile.defaults.city : city;
  }

  /// A previsão guardada só vale para a cidade em que foi consultada.
  void _applyBrand(BrandProfile updated) {
    final previousCity = _city;
    brand.value = updated;
    if (_city != previousCity) _forecastCache.clear();
  }

  Future<void> init() async {
    _applyBrand(await _db.selectBrandProfile());
    await loadWeek(weekStart.value);
    await loadCustomAds();
  }

  Future<void> loadCustomAds() async {
    final list = await _db.selectCustomAds();
    final todayInfo = _forecastCache[_dateKey(clock())];
    customAds.assignAll(
      todayInfo == null
          ? list
          : [
              for (final item in list)
                item.copyWith(
                  temperatureC: todayInfo.maxTempC,
                  weather: item.weatherChosen ? null : todayInfo.mood,
                ),
            ],
    );
  }

  Future<void> loadWeek(DateTime anyDateInWeek) async {
    final token = ++_loadToken;
    final monday = AdCopyBank.mondayOf(anyDateInWeek);
    weekStart.value = monday;
    final week = await _readWeek(monday);
    if (token == _loadToken) days.assignAll(week);
  }

  /// Sugestões da semana de [monday] com o que foi salvo por cima.
  Future<List<DayAdDraft>> _readWeek(DateTime monday) async {
    final key = AdCopyBank.weekKeyFor(monday);
    final generated = AdCopyBank.generateWeek(monday, brand: brand.value);
    final savedRows = await _db.selectWeeklyAds(key);
    final merged = <DayAdDraft>[];
    for (final base in generated) {
      final saved = savedRows[base.weekday];
      var item = saved == null
          ? base
          : DayAdDraft.fromMap(saved, date: base.date);
      if (!item.published && AdCopyBank.hasRetiredText(item)) {
        item = _withCopy(
          item,
          AdCopyBank.copiesForWeekday(base.weekday)[base.copyIndex],
        ).copyWith(copyIndex: base.copyIndex);
      }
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
    return merged;
  }

  /// Artes dos seis dias antes de [day], de hoje em diante e ainda por
  /// publicar, que citam esse dia.
  Future<List<DayAdDraft>> artsMentioning(DateTime day) async {
    final today = clock();
    final first = [
      DateTime(today.year, today.month, today.day),
      DateTime(day.year, day.month, day.day - 6),
    ].reduce((a, b) => a.isAfter(b) ? a : b);
    if (!first.isBefore(day)) return [];
    final monday = AdCopyBank.mondayOf(day);
    return [
      if (first.isBefore(monday))
        ...await _readWeek(
          DateTime(monday.year, monday.month, monday.day - 7),
        ),
      ...await _readWeek(monday),
    ].where((d) =>
        !d.date.isBefore(first) &&
        d.date.isBefore(day) &&
        !d.published &&
        !d.closed &&
        AdCopyBank.mentionsDay(d, day),
    ).toList();
  }

  Future<void> shiftWeek(int deltaWeeks) {
    final monday = weekStart.value;
    return loadWeek(
      DateTime(monday.year, monday.month, monday.day + 7 * deltaWeeks),
    );
  }

  Future<void> goToCurrentWeek() => loadWeek(clock());

  /// Passa para a semana nova quando a data vira, se a tela estava na semana
  /// corrente. Outra semana, escolhida pela pessoa, continua aberta.
  Future<void> followToday() async {
    final previous = _currentMonday;
    _currentMonday = AdCopyBank.mondayOf(clock());
    if (previous != _currentMonday && weekStart.value == previous) {
      await loadWeek(_currentMonday);
    }
  }

  DayAdDraft? findDraft({int? weekday, int? customId}) {
    if (customId != null) {
      return customAds.firstWhereOrNull((d) => d.customId == customId);
    }
    if (weekday != null) {
      return days.firstWhereOrNull((d) => d.weekday == weekday);
    }
    return null;
  }

  /// Clima previsto ou escolhido manualmente para [date], quando conhecido.
  ({WeatherMood mood, int? maxTempC, bool closed, bool fromForecast})?
  weatherForDate(DateTime date) {
    final dayOnly = DateTime(date.year, date.month, date.day);
    final draft = days.firstWhereOrNull(
      (d) =>
          d.date.year == dayOnly.year &&
          d.date.month == dayOnly.month &&
          d.date.day == dayOnly.day,
    );
    final cached = _forecastCache[_dateKey(dayOnly)];
    if (draft != null && draft.closed) {
      return (
        mood: cached?.mood ?? draft.weather,
        maxTempC: cached?.maxTempC ?? draft.temperatureC,
        closed: true,
        fromForecast: cached != null || draft.temperatureC != null,
      );
    }
    if (draft != null && draft.weatherChosen) {
      return (
        mood: draft.weather,
        maxTempC: draft.temperatureC ?? cached?.maxTempC,
        closed: false,
        fromForecast: true,
      );
    }
    if (cached != null) {
      return (
        mood: cached.mood,
        maxTempC: cached.maxTempC,
        closed: false,
        fromForecast: true,
      );
    }
    if (draft != null) {
      return (
        mood: draft.weather,
        maxTempC: draft.temperatureC,
        closed: false,
        fromForecast: draft.temperatureC != null,
      );
    }
    return null;
  }

  Future<DayAdDraft> createCatalogAd(CatalogTheme theme) async {
    final count = customAds.where((a) => a.customTheme == theme).length;
    final now = clock();
    var draft = AdCopyBank.createCatalogDraft(
      theme,
      now: now,
      brand: brand.value,
      variant: count,
    );
    final forecast = _forecastCache[_dateKey(now)];
    if (forecast != null) {
      draft = draft.copyWith(
        temperatureC: forecast.maxTempC,
        weather: forecast.mood,
      );
    }
    final saved = await _db.saveCustomAd(draft);
    customAds.insert(0, saved);
    return saved;
  }

  Future<DayAdDraft> duplicateToCatalog(
    DayAdDraft source, {
    String? title,
  }) async {
    final latest = _latest(source);
    final copy = latest.copyWith(
      customId: -1,
      published: false,
      customTitle: title ??
          (latest.isCustom
              ? '${latest.customTitle} (cópia)'
              : 'Cópia de ${AdCopyBank.weekdayName(latest.weekday)}'),
    );
    final saved = await _db.saveCustomAd(copy);
    customAds.insert(0, saved);
    return saved;
  }

  Future<void> deleteCatalogAd(DayAdDraft draft) async {
    final id = draft.customId;
    if (id == null) return;
    final current = customAds.firstWhereOrNull((d) => d.customId == id) ?? draft;
    await _db.deleteCustomAd(id);
    customAds.removeWhere((d) => d.customId == id);
    await _cleanupPhotoIfUnused(current.photoPath);
    await _cleanupPhotoIfUnused(current.secondPhotoPath);
  }

  Future<void> chooseWeather(DayAdDraft draft, WeatherMood mood) =>
      updateDraft(_latest(draft).copyWith(weather: mood, weatherChosen: true));

  /// Devolve o dia à previsão do tempo (ou ao clima sugerido da frase).
  Future<void> releaseWeather(DayAdDraft draft) {
    final current = _latest(draft);
    final fallbackMood =
        _forecastCache[_dateKey(current.date)]?.mood ??
        AdCopyBank.defaultWeatherFor(current);
    return updateDraft(
      current.copyWith(
        weather: fallbackMood,
        weatherChosen: false,
      ),
    );
  }

  Future<void> updateDraft(DayAdDraft updated) async {
    if (updated.isCustom) {
      final idx = customAds.indexWhere((d) => d.customId == updated.customId);
      final prevPhoto = idx >= 0 ? customAds[idx].photoPath : null;
      final prevSecond = idx >= 0 ? customAds[idx].secondPhotoPath : null;
      final saved = await _db.saveCustomAd(updated);
      final freshIdx = customAds.indexWhere((d) => d.customId == saved.customId);
      if (freshIdx >= 0) {
        customAds[freshIdx] = saved;
      } else {
        customAds.insert(0, saved);
      }
      if (prevPhoto != null && prevPhoto != saved.photoPath) {
        await _cleanupPhotoIfUnused(prevPhoto);
      }
      if (prevSecond != null && prevSecond != saved.secondPhotoPath) {
        await _cleanupPhotoIfUnused(prevSecond);
      }
      return;
    }

    final index = days.indexWhere(
      (d) => d.weekKey == updated.weekKey && d.weekday == updated.weekday,
    );
    final previousPhoto = index >= 0 ? days[index].photoPath : null;
    final previousSecond = index >= 0 ? days[index].secondPhotoPath : null;
    await _db.saveWeeklyAd(updated);
    final freshIndex = days.indexWhere(
      (d) => d.weekKey == updated.weekKey && d.weekday == updated.weekday,
    );
    if (freshIndex >= 0) {
      days[freshIndex] = updated;
    }
    if (previousPhoto != null && previousPhoto != updated.photoPath) {
      await _cleanupPhotoIfUnused(previousPhoto);
    }
    if (previousSecond != null && previousSecond != updated.secondPhotoPath) {
      await _cleanupPhotoIfUnused(previousSecond);
    }
  }

  /// O rascunho como está agora: pode ter mudado com um diálogo aberto.
  DayAdDraft _latest(DayAdDraft draft) {
    if (draft.isCustom) {
      return customAds.firstWhereOrNull(
            (d) => d.customId == draft.customId,
          ) ??
          draft;
    }
    return days.firstWhereOrNull(
          (d) => d.weekKey == draft.weekKey && d.weekday == draft.weekday,
        ) ??
        draft;
  }

  static DayAdDraft _withCopy(DayAdDraft draft, AdCopyTemplate copy) =>
      draft.copyWith(
        kicker: copy.kicker,
        headline: copy.headline,
        subheadline: copy.subheadline,
        highlight: copy.highlight,
      );

  /// Grava só os textos: o clima pode ter chegado enquanto eram digitados.
  Future<void> setTexts(DayAdDraft draft, AdCopyTemplate copy) =>
      updateDraft(_withCopy(_latest(draft), copy));

  /// Troca a arte do dia entre o anúncio normal e o aviso de que não haverá
  /// atendimento.
  Future<void> setClosed(DayAdDraft draft, {required bool closed}) async {
    draft = _latest(draft);
    if (draft.isCustom || draft.closed == closed) return;
    final options = AdCopyBank.copiesForWeekday(draft.weekday);
    final copy = closed
        ? AdCopyBank.closedCopyFor(draft.weekday)
        : options[draft.copyIndex % options.length];
    await updateDraft(
      _withCopy(draft, copy).copyWith(closed: closed, published: false),
    );
  }

  Future<void> cycleCopy(DayAdDraft draft) async {
    draft = _latest(draft);
    if (draft.isCustom) {
      final options = AdCopyBank.copiesForCatalog(draft.customTheme);
      final nextIndex = (draft.copyIndex + 1) % options.length;
      final nextCopy = options[nextIndex];
      final rotateInfo = AdCopyBank.isDefaultCatalogInfo(
        draft.customTheme,
        draft.infoItems,
      );
      final rotatePrice = AdCopyBank.isDefaultCatalogPrice(
        draft.customTheme,
        draft.priceTag,
      );
      return updateDraft(
        _withCopy(draft, nextCopy).copyWith(
          copyIndex: nextIndex,
          infoItems: rotateInfo ? nextCopy.defaultInfoItems : draft.infoItems,
          priceTag: rotatePrice ? nextCopy.defaultPriceTag : draft.priceTag,
        ),
      );
    }
    if (draft.closed) {
      return updateDraft(_withCopy(draft, AdCopyBank.nextClosedCopy(draft)));
    }
    final options = AdCopyBank.copiesForWeekday(draft.weekday);
    final nextIndex = (draft.copyIndex + 1) % options.length;
    await updateDraft(
      _withCopy(draft, options[nextIndex]).copyWith(copyIndex: nextIndex),
    );
  }

  Future<void> markPublished(DayAdDraft draft, {bool published = true}) =>
      updateDraft(_latest(draft).copyWith(published: published));

  Future<void> resetCurrentWeek() async {
    final photosToDelete = [
      for (final d in days) ...[d.photoPath, d.secondPhotoPath],
    ].whereType<String>().toList();
    await _db.deleteWeeklyAds(weekKey);
    await loadWeek(weekStart.value);
    for (final path in photosToDelete) {
      await _cleanupPhotoIfUnused(path);
    }
  }

  Future<void> saveBrand(BrandProfile updated) async {
    final previousLogo = brand.value.logoPath;
    await _db.saveBrandProfile(updated);
    _applyBrand(updated);
    if (previousLogo != null && previousLogo != updated.logoPath) {
      await _cleanupPhotoIfUnused(previousLogo);
    }
    if (days.isNotEmpty) {
      await loadWeek(weekStart.value);
    }
    if (customAds.isNotEmpty) {
      await loadCustomAds();
    }
  }

  Future<bool> syncWeatherForecast() async {
    if (loadingWeather.value) return false;
    loadingWeather.value = true;
    weatherStatus.value = null;
    try {
      final city = _city;
      final place = await _weatherService.locate(city);
      if (place == null) {
        weatherStatus.value =
            'Não encontrei a cidade “$city”. Confira em Dados da marca.';
        return false;
      }
      final forecast = await _weatherService.fetchWeekForecast(place: place);
      if (_city != city) {
        weatherStatus.value = 'A cidade mudou. Atualize a previsão de novo.';
        return false;
      }
      if (forecast.isEmpty) {
        weatherStatus.value = 'Previsão indisponível no momento.';
        return false;
      }
      _forecastCache.addAll(forecast);
      final snapshot = days.toList();
      var applied = 0, kept = 0;
      for (final d in snapshot) {
        final info = _forecastCache[_dateKey(d.date)];
        if (info != null) {
          final current = days.firstWhereOrNull(
            (item) => item.weekKey == d.weekKey && item.weekday == d.weekday,
          );
          final target = current ?? d;
          final updated = target.copyWith(
            weather: target.weatherChosen ? null : info.mood,
            temperatureC: info.maxTempC,
          );
          await _db.saveWeeklyAd(updated);
          final idx = days.indexWhere(
            (item) =>
                item.weekKey == updated.weekKey &&
                item.weekday == updated.weekday,
          );
          if (idx >= 0) days[idx] = updated;
          target.weatherChosen ? kept++ : applied++;
        }
      }
      if (customAds.isNotEmpty) {
        await loadCustomAds();
      }
      final keptLabel = switch (kept) {
        0 => '',
        1 => ' 1 dia manteve o clima que você escolheu.',
        _ => ' $kept dias mantiveram o clima que você escolheu.',
      };
      weatherStatus.value = applied + kept > 0
          ? 'Clima atualizado para $city ($applied ${applied == 1 ? 'dia' : 'dias'}).$keptLabel'
          : 'Previsão disponível apenas para os próximos 7 dias.';
      return applied + kept > 0;
    } catch (_) {
      weatherStatus.value =
          'Não foi possível consultar o clima agora. Você pode escolher o clima manualmente.';
      return false;
    } finally {
      loadingWeather.value = false;
    }
  }

  Future<void> _cleanupPhotoIfUnused(String? photoPath) async {
    if (photoPath == null || CuratedPhoto.isAssetRef(photoPath)) return;
    final stillInMemory = [
      ...days,
      ...customAds,
    ].any((d) => d.photoPath == photoPath || d.secondPhotoPath == photoPath);
    if (stillInMemory || brand.value.logoPath == photoPath) return;
    try {
      if (await _db.isManagedPhotoReferenced(photoPath)) return;
    } catch (_) {
      return;
    }
    await _deleteManagedPhoto(photoPath);
  }

  /// Diretório gerenciado onde ficam salvas fotos locais e logotipo da marca.
  Future<Directory> photosDirectory() async {
    final docs = await _documentsDirectory();
    final dir = Directory(p.join(docs.path, 'ad_photos'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _deleteManagedPhoto(String photoPath) async {
    if (CuratedPhoto.isAssetRef(photoPath)) return;
    try {
      final photosDir = await photosDirectory();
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
