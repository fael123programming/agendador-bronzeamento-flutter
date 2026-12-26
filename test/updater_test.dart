import 'dart:convert';
import 'dart:io';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'support.dart';

class _FakeUpdatePlatform implements UpdatePlatform {
  _FakeUpdatePlatform(this.current);
  InstalledApp? current;
  bool installAllowed = true;
  bool validHash = true;
  bool failInstall = false;
  bool cleared = false;
  bool openedSettings = false;
  String? installedPath;
  String? verifiedPath;
  String? verifiedHash;

  @override
  Future<InstalledApp?> info() async => current;

  @override
  Future<bool> canInstall() async => installAllowed;

  @override
  Future<void> openInstallSettings() async => openedSettings = true;

  @override
  Future<bool> verifySha256(String path, String sha256) async {
    verifiedPath = path;
    verifiedHash = sha256;
    return validHash;
  }

  @override
  Future<void> install(String path) async {
    if (failInstall) throw StateError('Sem instalador');
    installedPath = path;
  }

  @override
  Future<void> clearCache() async => cleared = true;
}

const _hashA =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const _hashB =
    'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210';

String _sampleManifest({int build = 44, String version = '2.4.0'}) =>
    jsonEncode({
      'version': version,
      'build': build,
      'notes': 'Atualização automática via GitHub Releases.',
      'apks': {
        'arm64-v8a': {
          'url':
              'https://github.com/fael123programming/agendador-bronzeamento-flutter/releases/download/v$version/fabi-bronze-$version-arm64-v8a.apk',
          'sha256': _hashA,
          'size': 16400000,
        },
        'armeabi-v7a': {
          'url':
              'https://github.com/fael123programming/agendador-bronzeamento-flutter/releases/download/v$version/fabi-bronze-$version-armeabi-v7a.apk',
          'sha256': _hashB,
          'size': 13800000,
        },
      },
    });

void main() {
  test('AppRelease valida origem confiável, sha256 e escolhe ABI na ordem', () {
    final release = AppRelease.parse(
      jsonDecode(_sampleManifest()) as Map<String, dynamic>,
    );
    expect(release.pickFor(['arm64-v8a', 'armeabi-v7a'])?.abi, 'arm64-v8a');
    expect(release.pickFor(['armeabi-v7a'])?.abi, 'armeabi-v7a');
    expect(release.pickFor(['mips']), isNull);

    expect(
      isTrustedUpdateUri(
        Uri.parse('https://objects.githubusercontent.com/file.apk'),
      ),
      isTrue,
    );
    expect(isTrustedUpdateUri(Uri.parse('http://github.com/a.apk')), isFalse);
    expect(isTrustedUpdateUri(Uri.parse('https://evil.example/a.apk')), isFalse);

    expect(
      () => AppRelease.parse({
        'version': '2.4.0',
        'build': 44,
        'notes': '',
        'apks': {
          'arm64-v8a': {
            'url': 'https://evil.example/fake.apk',
            'sha256': _hashA,
            'size': 100,
          },
        },
      }),
      throwsFormatException,
    );
  });

  test('UpdateController detecta nova versão, verifica SHA-256 e instala', () async {
    final dir = await Directory.systemTemp.createTemp('fabi_update_test');
    addTearDown(() => dir.delete(recursive: true));
    final platform = _FakeUpdatePlatform(
      InstalledApp(
        version: '2.3.0',
        build: 43,
        abis: const ['arm64-v8a', 'armeabi-v7a'],
        updatesDir: dir.path,
      ),
    );
    final controller = UpdateController(
      platform: platform,
      fetchManifest: (_) async => _sampleManifest(build: 44, version: '2.4.0'),
      downloadApk: (uri, dest, onProgress, registerCancel) async {
        await File(dest).writeAsBytes(const [1, 2, 3, 4]);
        onProgress(4, 4);
      },
    );

    await controller.startup();
    expect(platform.cleared, isTrue);
    expect(controller.available.value?.version, '2.4.0');
    expect(controller.matchingApk?.abi, 'arm64-v8a');

    // Sem permissão para instalar apps desconhecidos não baixa nem instala.
    platform.installAllowed = false;
    expect(await controller.downloadAndInstall(), isFalse);
    expect(platform.installedPath, isNull);

    // Hash inválido apaga o arquivo temporário e não dispara o instalador.
    platform.installAllowed = true;
    platform.validHash = false;
    expect(await controller.downloadAndInstall(), isFalse);
    expect(platform.installedPath, isNull);
    expect(dir.listSync(), isEmpty);

    // Hash válido renomeia para .apk e aciona o instalador nativo.
    platform.validHash = true;
    expect(await controller.downloadAndInstall(), isTrue);
    expect(platform.verifiedHash, _hashA);
    expect(platform.installedPath, endsWith('fabi-bronze-2.4.0.apk'));
    expect(File(platform.installedPath!).existsSync(), isTrue);
  });

  test('UpdateController trata 404, versão atual e erro de rede', () async {
    final platform = _FakeUpdatePlatform(
      const InstalledApp(
        version: '2.4.0',
        build: 44,
        abis: ['arm64-v8a'],
        updatesDir: '',
      ),
    );
    final none = UpdateController(
      platform: platform,
      fetchManifest: (_) async => null,
    );
    expect(await none.check(), UpdateCheckResult.nonePublished);

    final same = UpdateController(
      platform: platform,
      fetchManifest: (_) async => _sampleManifest(build: 44, version: '2.4.0'),
    );
    expect(await same.check(), UpdateCheckResult.upToDate);
    expect(same.available.value, isNull);

    final offline = UpdateController(
      platform: platform,
      fetchManifest: (_) async => throw const SocketException('offline'),
    );
    expect(await offline.check(), UpdateCheckResult.failed);
  });

  test('UpdateController compara versionCode específico por ABI sem loop', () async {
    final splitManifest = jsonEncode({
      'version': '2.5.1',
      'build': 4046,
      'baseBuild': 46,
      'notes': 'Correção de atualização por ABI.',
      'apks': {
        'arm64-v8a': {
          'url':
              'https://github.com/fael123programming/agendador-bronzeamento-flutter/releases/download/v2.5.1/fabi-bronze-2.5.1-arm64-v8a.apk',
          'sha256': _hashA,
          'size': 17800000,
          'build': 2046,
        },
        'armeabi-v7a': {
          'url':
              'https://github.com/fael123programming/agendador-bronzeamento-flutter/releases/download/v2.5.1/fabi-bronze-2.5.1-armeabi-v7a.apk',
          'sha256': _hashB,
          'size': 15100000,
          'build': 1046,
        },
      },
    });

    // Aparelho arm64-v8a na 2.4.0 (versionCode 2044) detecta 2.5.1 (2046).
    final fromOld = UpdateController(
      platform: _FakeUpdatePlatform(
        const InstalledApp(
          version: '2.4.0',
          build: 2044,
          abis: ['arm64-v8a', 'armeabi-v7a'],
          updatesDir: '',
        ),
      ),
      fetchManifest: (_) async => splitManifest,
    );
    expect(await fromOld.check(), UpdateCheckResult.available);
    expect(fromOld.matchingApk?.build, 2046);

    // Após atualizar para 2.5.1 (versionCode 2046), não entra em loop apesar do
    // campo global build=4046.
    final updatedArm64 = UpdateController(
      platform: _FakeUpdatePlatform(
        const InstalledApp(
          version: '2.5.1',
          build: 2046,
          abis: ['arm64-v8a', 'armeabi-v7a'],
          updatesDir: '',
        ),
      ),
      fetchManifest: (_) async => splitManifest,
    );
    expect(await updatedArm64.check(), UpdateCheckResult.upToDate);

    // Mesmo comportamento em armeabi-v7a (versionCode 1046).
    final updatedV7a = UpdateController(
      platform: _FakeUpdatePlatform(
        const InstalledApp(
          version: '2.5.1',
          build: 1046,
          abis: ['armeabi-v7a'],
          updatesDir: '',
        ),
      ),
      fetchManifest: (_) async => splitManifest,
    );
    expect(await updatedV7a.check(), UpdateCheckResult.upToDate);
  });

  test('verificações concorrentes compartilham a requisição e erro no instalador limpa o APK', () async {
    final dir = await Directory.systemTemp.createTemp('fabi_update_race');
    addTearDown(() => dir.delete(recursive: true));
    final platform = _FakeUpdatePlatform(
      InstalledApp(
        version: '2.3.0',
        build: 43,
        abis: const ['arm64-v8a'],
        updatesDir: dir.path,
      ),
    );
    var fetches = 0;
    final controller = UpdateController(
      platform: platform,
      fetchManifest: (_) async {
        fetches++;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return _sampleManifest(build: 44, version: '2.4.0');
      },
      downloadApk: (uri, dest, onProgress, registerCancel) async {
        await File(dest).writeAsBytes(const [1, 2, 3]);
        onProgress(3, 3);
      },
    );

    final results = await Future.wait([
      controller.check(silent: true),
      controller.check(silent: false),
    ]);
    expect(fetches, 1);
    expect(results, [UpdateCheckResult.available, UpdateCheckResult.available]);

    // Falha ao abrir o instalador deve apagar o .apk baixado e exibir erro específico.
    platform.failInstall = true;
    expect(await controller.downloadAndInstall(), isFalse);
    expect(controller.error.value, contains('instalador'));
    expect(dir.listSync(), isEmpty);
  });

  group('UI de atualização', () {
    setupSqlite();
    late Fixture f;
    late Directory dir;
    setUp(() async {
      f = Fixture();
      await f.init();
      f.config.current.value = defaults();
      dir = await Directory.systemTemp.createTemp('fabi_update_ui');
    });
    tearDown(() async {
      await f.dispose();
      await dir.delete(recursive: true);
    });

    testWidgets('banner e diálogo de atualização funcionam em tela estreita', (
      tester,
    ) async {
      final platform = _FakeUpdatePlatform(
        InstalledApp(
          version: '2.3.0',
          build: 43,
          abis: const ['armeabi-v7a'],
          updatesDir: dir.path,
        ),
      );
      final updater = Get.put(
        UpdateController(
          platform: platform,
          fetchManifest: (_) async =>
              _sampleManifest(build: 44, version: '2.4.0'),
          downloadApk: (uri, dest, onProgress, registerCancel) async {
            File(dest).writeAsBytesSync(const [9, 8, 7]);
            onProgress(3, 3);
          },
        ),
      );
      await updater.check(silent: true);

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      expect(find.text('Nova versão 2.4.0 disponível'), findsOneWidget);

      await tester.tap(find.text('Atualizar'));
      await tester.pumpAndSettle();
      expect(find.text('Atualizar para 2.4.0'), findsOneWidget);
      expect(
        find.textContaining('Seus cadastros, fotos, histórico'),
        findsOneWidget,
      );

      await tester.tap(find.text('Baixar e atualizar'));
      for (var i = 0; i < 20 && platform.installedPath == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(updater.error.value, isNull);
      expect(platform.installedPath, endsWith('fabi-bronze-2.4.0.apk'));
      expect(platform.verifiedHash, _hashB);

      // Verifica também o item em Ajustes (rolando se a tela for curta).
      final gear = find.byTooltip('Ajustes');
      expect(
        tester
            .widget<Badge>(
              find.descendant(of: gear, matching: find.byType(Badge)),
            )
            .isLabelVisible,
        isTrue,
        reason: 'A engrenagem avisa da nova versão',
      );
      await tester.tap(gear);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Atualizações do app'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Atualizações do app'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
