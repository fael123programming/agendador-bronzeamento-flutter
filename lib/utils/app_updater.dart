import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

const githubReleasesManifestUrl =
    'https://github.com/fael123programming/agendador-bronzeamento-flutter/releases/latest/download/update.json';

bool isTrustedUpdateUri(Uri uri) =>
    uri.scheme == 'https' &&
    (uri.host == 'github.com' ||
        uri.host.endsWith('.githubusercontent.com'));

class InstalledApp {
  const InstalledApp({
    required this.version,
    required this.build,
    required this.abis,
    required this.updatesDir,
  });

  final String version;
  final int build;
  final List<String> abis;
  final String updatesDir;

  static InstalledApp fromMap(Map<Object?, Object?> map) => InstalledApp(
    version: (map['version'] as String? ?? '').trim(),
    build: (map['build'] as num?)?.toInt() ?? 0,
    abis: [
      for (final item in (map['abis'] as List<Object?>? ?? const []))
        if (item is String && item.isNotEmpty) item,
    ],
    updatesDir: (map['updatesDir'] as String? ?? '').trim(),
  );
}

class ApkAsset {
  const ApkAsset({
    required this.abi,
    required this.url,
    required this.sha256,
    required this.size,
    this.build,
  });

  final String abi;
  final String url;
  final String sha256;
  final int size;
  final int? build;
}

class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.notes,
    required this.apks,
  });

  final String version;
  final int build;
  final String notes;
  final Map<String, ApkAsset> apks;

  ApkAsset? pickFor(List<String> supportedAbis) {
    for (final abi in supportedAbis) {
      final match = apks[abi];
      if (match != null) return match;
    }
    return null;
  }

  static AppRelease parse(Map<String, dynamic> map) {
    final version = (map['version'] as String? ?? '').trim();
    final build = (map['build'] as num?)?.toInt() ?? 0;
    final notes = (map['notes'] as String? ?? '').trim();
    final rawApks = map['apks'];
    if (version.isEmpty || build <= 0 || rawApks is! Map) {
      throw const FormatException('Manifesto de atualização inválido');
    }
    final apks = <String, ApkAsset>{};
    for (final entry in rawApks.entries) {
      final abi = entry.key.toString().trim();
      final data = entry.value;
      if (abi.isEmpty || data is! Map) continue;
      final url = (data['url'] as String? ?? '').trim();
      final sha256 = (data['sha256'] as String? ?? '').trim().toLowerCase();
      final size = (data['size'] as num?)?.toInt() ?? 0;
      final rawBuild = (data['build'] as num?)?.toInt();
      final apkBuild = (rawBuild != null && rawBuild > 0) ? rawBuild : null;
      final uri = Uri.tryParse(url);
      if (uri == null ||
          !isTrustedUpdateUri(uri) ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256) ||
          size <= 0) {
        continue;
      }
      apks[abi] = ApkAsset(
        abi: abi,
        url: url,
        sha256: sha256,
        size: size,
        build: apkBuild,
      );
    }
    if (apks.isEmpty) {
      throw const FormatException('Nenhum APK válido no manifesto');
    }
    return AppRelease(version: version, build: build, notes: notes, apks: apks);
  }
}

enum UpdateCheckResult {
  available,
  upToDate,
  nonePublished,
  unsupported,
  failed,
}

abstract interface class UpdatePlatform {
  Future<InstalledApp?> info();
  Future<bool> canInstall();
  Future<void> openInstallSettings();
  Future<bool> verifySha256(String path, String sha256);
  Future<void> install(String path);
  Future<void> clearCache();
}

class AndroidUpdatePlatform implements UpdatePlatform {
  static const _channel = MethodChannel('fabi_bronze/updater');

  @override
  Future<InstalledApp?> info() async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('info');
      return raw == null ? null : InstalledApp.fromMap(raw);
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> canInstall() async {
    try {
      return await _channel.invokeMethod<bool>('canInstall') == true;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> openInstallSettings() =>
      _channel.invokeMethod<void>('openInstallSettings');

  @override
  Future<bool> verifySha256(String path, String sha256) async =>
      await _channel.invokeMethod<bool>('verifySha256', {
        'path': path,
        'sha256': sha256,
      }) ==
      true;

  @override
  Future<void> install(String path) =>
      _channel.invokeMethod<void>('install', path);

  @override
  Future<void> clearCache() async {
    try {
      await _channel.invokeMethod<void>('clearCache');
    } on MissingPluginException {
      return;
    }
  }
}

typedef ManifestFetcher = Future<String?> Function(Uri uri);
typedef ApkDownloader =
    Future<void> Function(
      Uri uri,
      String destinationPath,
      void Function(int received, int total) onProgress,
      void Function(void Function() cancel) registerCancel,
    );

class UpdateController extends GetxController {
  UpdateController({
    UpdatePlatform? platform,
    ManifestFetcher? fetchManifest,
    ApkDownloader? downloadApk,
    String manifestUrl = githubReleasesManifestUrl,
  }) : _platform = platform ?? AndroidUpdatePlatform(),
       _fetchManifest = fetchManifest ?? _defaultFetchManifest,
       _downloadApk = downloadApk ?? _defaultDownloadApk,
       _manifestUri = Uri.parse(manifestUrl);

  final UpdatePlatform _platform;
  final ManifestFetcher _fetchManifest;
  final ApkDownloader _downloadApk;
  final Uri _manifestUri;

  final installed = Rxn<InstalledApp>();
  final available = Rxn<AppRelease>();
  final dismissed = false.obs;
  final checking = false.obs;
  final downloading = false.obs;
  final verifying = false.obs;
  final progress = RxnDouble();
  final downloadedBytes = 0.obs;
  final totalBytes = 0.obs;
  final error = RxnString();

  void Function()? _cancelActiveDownload;
  Future<UpdateCheckResult>? _inFlightCheck;
  bool _cancelled = false;

  bool get supported => defaultTargetPlatform == TargetPlatform.android;
  bool get busy => downloading.value || verifying.value;

  ApkAsset? get matchingApk {
    final current = installed.value;
    final release = available.value;
    if (current == null || release == null) return null;
    return release.pickFor(current.abis);
  }

  Future<void> startup() async {
    if (!supported || busy) return;
    await _platform.clearCache();
    await loadInstalled();
    await check(silent: true);
  }

  Future<InstalledApp?> loadInstalled() async {
    if (!supported) return null;
    try {
      final info = await _platform.info();
      installed.value = info;
      return info;
    } catch (_) {
      return null;
    }
  }

  Future<UpdateCheckResult> check({bool silent = false}) {
    if (!supported) return Future.value(UpdateCheckResult.unsupported);
    final ongoing = _inFlightCheck;
    if (ongoing != null) {
      if (!silent) {
        error.value = null;
        return ongoing.then((result) {
          if (result == UpdateCheckResult.available) dismissed.value = false;
          return result;
        });
      }
      return ongoing;
    }
    final work = _runCheck(silent: silent);
    _inFlightCheck = work;
    return work.whenComplete(() {
      if (identical(_inFlightCheck, work)) _inFlightCheck = null;
    });
  }

  Future<UpdateCheckResult> _runCheck({required bool silent}) async {
    checking.value = true;
    if (!silent) error.value = null;
    try {
      final current = installed.value ?? await loadInstalled();
      if (current == null || current.build <= 0) {
        return UpdateCheckResult.unsupported;
      }
      final body = await _fetchManifest(_manifestUri);
      if (body == null) {
        available.value = null;
        return UpdateCheckResult.nonePublished;
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('JSON inválido');
      }
      final release = AppRelease.parse(decoded);
      final asset = release.pickFor(current.abis);
      final targetBuild = asset?.build ?? release.build;
      if (asset != null && targetBuild > current.build) {
        final changed =
            available.value?.version != release.version ||
            available.value?.build != release.build;
        available.value = release;
        if (!silent || changed) dismissed.value = false;
        return UpdateCheckResult.available;
      }
      available.value = null;
      return UpdateCheckResult.upToDate;
    } catch (_) {
      return UpdateCheckResult.failed;
    } finally {
      checking.value = false;
    }
  }

  void dismiss() => dismissed.value = true;

  Future<bool> canInstall() => _platform.canInstall();

  Future<void> openInstallSettings() => _platform.openInstallSettings();

  void cancelDownload() {
    _cancelled = true;
    _cancelActiveDownload?.call();
  }

  Future<bool> downloadAndInstall() async {
    if (busy) return false;
    final current = installed.value;
    final release = available.value;
    final asset = matchingApk;
    if (current == null ||
        release == null ||
        asset == null ||
        current.updatesDir.isEmpty) {
      error.value = 'Nenhuma atualização compatível disponível.';
      return false;
    }
    if (!await _platform.canInstall()) {
      error.value =
          'Autorize o Fabi Bronze em “Instalar apps desconhecidos” e tente novamente.';
      return false;
    }
    error.value = null;
    _cancelled = false;
    downloading.value = true;
    verifying.value = false;
    downloadedBytes.value = 0;
    totalBytes.value = asset.size;
    progress.value = 0;

    final safeVersion = release.version.replaceAll(
      RegExp(r'[^0-9A-Za-z._-]'),
      '_',
    );
    final partPath = p.join(
      current.updatesDir,
      'fabi-bronze-$safeVersion.apk.part',
    );
    final apkPath = p.join(current.updatesDir, 'fabi-bronze-$safeVersion.apk');

    try {
      await _deleteIfExists(partPath);
      await _downloadApk(
        Uri.parse(asset.url),
        partPath,
        (received, total) {
          downloadedBytes.value = received;
          final expected = total > 0 ? total : asset.size;
          totalBytes.value = expected;
          progress.value = expected > 0
              ? (received / expected).clamp(0.0, 1.0)
              : null;
        },
        (cancel) => _cancelActiveDownload = cancel,
      );
      if (_cancelled) {
        await _deleteIfExists(partPath);
        return false;
      }
      downloading.value = false;
      verifying.value = true;
      final valid = await _platform.verifySha256(partPath, asset.sha256);
      if (!valid) {
        await _deleteIfExists(partPath);
        error.value =
            'O arquivo baixado falhou na verificação de integridade. Tente novamente.';
        return false;
      }
      await _deleteIfExists(apkPath);
      await File(partPath).rename(apkPath);
      try {
        await _platform.install(apkPath);
      } catch (_) {
        await _deleteIfExists(apkPath);
        error.value = 'Não foi possível abrir o instalador do Android.';
        return false;
      }
      return true;
    } catch (_) {
      await _deleteIfExists(partPath);
      if (!_cancelled) {
        error.value =
            'Não foi possível baixar a atualização. Confira a internet e o espaço livre.';
      }
      return false;
    } finally {
      _cancelActiveDownload = null;
      downloading.value = false;
      verifying.value = false;
    }
  }

  static Future<void> _deleteIfExists(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static Future<String?> _defaultFetchManifest(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final response = await _getFollowingRedirects(client, uri);
      if (response.statusCode == HttpStatus.notFound) {
        await response.drain<void>();
        return null;
      }
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      return await utf8.decodeStream(response).timeout(const Duration(seconds: 10));
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _defaultDownloadApk(
    Uri uri,
    String destinationPath,
    void Function(int received, int total) onProgress,
    void Function(void Function() cancel) registerCancel,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    registerCancel(() => client.close(force: true));
    IOSink? sink;
    try {
      final response = await _getFollowingRedirects(client, uri);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      final file = File(destinationPath);
      await file.parent.create(recursive: true);
      sink = file.openWrite();
      final total = response.contentLength;
      var received = 0;
      var lastReported = 0;
      await for (final chunk in response.timeout(
        const Duration(seconds: 30),
      )) {
        sink.add(chunk);
        received += chunk.length;
        if (received - lastReported >= 65536 ||
            (total > 0 && received >= total)) {
          lastReported = received;
          onProgress(received, total);
        }
      }
      onProgress(received, total);
      await sink.flush();
      await sink.close();
      sink = null;
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      client.close(force: true);
    }
  }

  static Future<HttpClientResponse> _getFollowingRedirects(
    HttpClient client,
    Uri initial,
  ) async {
    var current = initial;
    for (var hops = 0; hops < 6; hops++) {
      if (!isTrustedUpdateUri(current)) {
        throw HttpException('Origem não confiável', uri: current);
      }
      final request = await client
          .getUrl(current)
          .timeout(const Duration(seconds: 15));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, 'FabiBronze-Updater');
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.isEmpty) {
          throw HttpException('Redirecionamento inválido', uri: current);
        }
        current = current.resolve(location);
        continue;
      }
      return response;
    }
    throw HttpException('Muitos redirecionamentos', uri: initial);
  }
}

String formatMegabytes(int bytes) =>
    '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceFirst('.', ',')} MB';
