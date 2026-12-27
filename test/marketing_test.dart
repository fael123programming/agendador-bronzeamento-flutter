import 'dart:io';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_exporter.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/marketing/weather_forecast.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_editor_page.dart';
import 'package:agendador_bronzeamento/views/marketing/ads_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'support.dart';

void main() {
  setupSqlite();
  late Fixture f;
  setUp(() async {
    f = Fixture();
    await f.init();
    f.config.current.value = defaults(turns: 6);
  });
  tearDown(() => f.dispose());

  test('gerador semanal produz 7 artes distintas e varia entre semanas', () {
    final week1 = AdCopyBank.generateWeek(DateTime(2026, 12, 23));
    final week2 = AdCopyBank.generateWeek(DateTime(2026, 12, 30));

    expect(week1, hasLength(7));
    expect(week1.first.weekday, 1);
    expect(week1.first.weekKey, '2026-12-21');
    expect(week1.last.weekday, 7);
    expect(week2.first.weekKey, '2026-12-28');

    // A semana seguinte gira os estilos e frases automaticamente.
    expect(
      week1.map((d) => d.style).toList(),
      isNot(equals(week2.map((d) => d.style).toList())),
    );
    expect(
      week1.map((d) => d.headline).toList(),
      isNot(equals(week2.map((d) => d.headline).toList())),
    );

    final caption = AdCopyBank.buildCaption(
      week1.first.copyWith(temperatureC: 33),
      BrandProfile.defaults,
    );
    expect(caption, contains('33°C'));
    expect(caption, contains('(64) 99244-9140'));
    expect(caption, contains('@fabibronze.piracanjuba'));
  });

  test('a semana não repete estilo e duas semanas passam por todos', () {
    final weeks = [
      for (final day in [21, 28]) AdCopyBank.generateWeek(DateTime(2026, 12, day)),
    ];
    for (final week in weeks) {
      expect(week.map((d) => d.style).toSet(), hasLength(7));
    }
    expect(
      {for (final week in weeks) ...week.map((d) => d.style)},
      AdStyle.values.toSet()..remove(AdStyle.photoDay),
    );
  });

  test('previsão Open-Meteo interpreta códigos WMO e aplica na semana', () async {
    const sampleJson = '''
    {
      "daily": {
        "time": ["2026-02-23", "2026-02-24", "2026-02-28"],
        "weather_code": [0, 2, 0],
        "temperature_2m_max": [33.4, 27.1, 29.8]
      }
    }
    ''';
    final parsed = WeatherForecastService.parseResponse(sampleJson);
    expect(parsed['2026-02-23']!.mood, WeatherMood.strongSun);
    expect(parsed['2026-02-23']!.maxTempC, 33);
    expect(parsed['2026-02-24']!.mood, WeatherMood.partlyCloudy);
    expect(parsed['2026-02-28']!.mood, WeatherMood.weekendSun);

    final customController = AdController(
      clock: () => DateTime(2026, 2, 23, 9),
      weatherService: WeatherForecastService(
        fetchBody: (_) async => sampleJson,
      ),
    );
    await customController.init();
    final updated = await customController.syncWeatherForecast();
    expect(updated, isTrue);
    expect(customController.days.first.weather, WeatherMood.strongSun);
    expect(customController.days.first.temperatureC, 33);
    expect(customController.days[1].weather, WeatherMood.partlyCloudy);
  });

  test(
    'migração v5 -> v6, persistência de dados da marca/anúncios e backup v6',
    () async {
      final file = p.join(f.dir.path, 'base_de_dados.db');
      final v5 = await openDatabase(
        file,
        version: 5,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(DatabaseHelper.packageTable);
          await db.execute(DatabaseHelper.bronzeTable);
          await db.execute(DatabaseHelper.configTable);
          await db.execute(DatabaseHelper.sessionTable);
          await db.execute(DatabaseHelper.turnPresetTable);
        },
      );
      await v5.insert('Config', defaults(turns: 6).toMap());
      await v5.insert('Client', newClient('Marina').toMap());
      await v5.close();

      await f.ads.init();
      expect(f.ads.brand.value.brandName, 'Fabi Bronze');
      expect(f.ads.days, hasLength(7));

      await f.ads.saveBrand(
        f.ads.brand.value.copyWith(
          whatsapp: '(64) 99999-0000',
          showExtraServices: true,
        ),
      );
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(
          style: AdStyle.blackGold,
          headline: 'Promoção de Segunda',
          published: true,
          photoPath: '/tmp/local_only.jpg',
        ),
      );
      expect(f.ads.publishedCount, 1);

      final backup = p.join(f.dir.path, 'backup_v6.db');
      await f.db.exportTo(backup);
      await f.ads.resetCurrentWeek();
      expect(f.ads.publishedCount, 0);

      await f.db.importFrom(backup);
      await f.ads.init();
      expect(f.ads.brand.value.whatsapp, '(64) 99999-0000');
      expect(f.ads.brand.value.showExtraServices, isTrue);
      expect(f.ads.days.first.headline, 'Promoção de Segunda');
      expect(f.ads.days.first.published, isTrue);
      // Caminho de foto local é limpo no backup para evitar referência quebrada.
      expect(f.ads.days.first.photoPath, isNull);
    },
  );

  test('AdExporter invoca canal nativo Android para Instagram/WhatsApp/Facebook', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const channel = MethodChannel('fabi_bronze/social_share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'shareImage') {
        calls.add(call.arguments as Map<Object?, Object?>);
        return 'launched';
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    final dummyFile = File(p.join(f.dir.path, 'art.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);

    for (final target in [
      SocialTarget.instagramStory,
      SocialTarget.whatsapp,
      SocialTarget.facebookStory,
    ]) {
      final outcome = await AdExporter.share(
        file: dummyFile,
        target: target,
        format: AdFormat.story,
        caption: 'Legenda teste',
      );
      expect(outcome, ExportOutcome.launchedDirect);
    }
    expect(calls.map((c) => c['target']).toList(), [
      'instagram_story',
      'whatsapp',
      'facebook_story',
    ]);
  });

  testWidgets(
    'renderiza todos os estilos em 9:16 e 1:1 sem overflow (320px e modo escuro)',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      final week = AdCopyBank.generateWeek(DateTime(2026, 12, 21));
      for (final style in AdStyle.values) {
        for (final format in AdFormat.values) {
          final draft = week.first.copyWith(
            style: style,
            format: format,
            showExtraServices: style == AdStyle.blackGold,
            temperatureC: 32,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 280,
                    child: AdCanvas(
                      draft: draft,
                      brand: BrandProfile.defaults,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Estilo $style formato $format',
          );
        }
      }
    },
  );

  testWidgets(
    'aba Anúncios abre a arte, edita texto/estilo/formato e marca publicado',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Anúncios'));
      await tester.pumpAndSettle();
      expect(find.byType(AdsPage), findsOneWidget);
      expect(find.text('0 de 7 dias publicados'), findsOneWidget);
      expect(find.textContaining('Hoje •'), findsOneWidget);

      // Escolhe o primeiro dia da semana (Segunda) na faixa.
      await tester.tap(find.byKey(const ValueKey('dia_1')));
      await tester.pumpAndSettle();
      expect(find.text('Instagram'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);

      // Troca formato para Feed (1:1) e estilo para Luxo Black & Gold.
      await tester.tap(find.text('Editar arte'));
      await tester.pumpAndSettle();
      expect(find.byType(AdEditorPage), findsOneWidget);
      await tester.tap(find.text('Visual'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Feed (1:1)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.days.first.format, AdFormat.square);

      // As miniaturas dos estilos rolam para o lado.
      await tester.ensureVisible(find.text('Luxo Black & Gold'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Luxo Black & Gold'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.days.first.style, AdStyle.blackGold);

      // Edita a frase principal.
      await tester.drag(find.byType(ListView), const Offset(0, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Texto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar textos'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(FormPage),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(1), 'Marquinha perfeita nesta segunda!');
      await tester.tap(find.text('Salvar textos'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.days.first.headline, 'Marquinha perfeita nesta segunda!');

      // Volta, marca como publicado e confere o progresso da semana.
      await tester.tap(find.text('Pronto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar publicado'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 de 7 dias publicados'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'preserva WhatsApp/Instagram vazios no perfil, sanitiza hashtag e atualiza serviços nos rascunhos',
    () async {
      await f.ads.init();
      await f.ads.saveBrand(
        BrandProfile.defaults.copyWith(
          brandName: 'Fabi & Ana Bronze!',
          whatsapp: '',
          instagram: '',
          showExtraServices: true,
        ),
      );
      // Recarrega do banco para garantir que campos vazios não voltam ao padrão.
      await f.ads.init();
      expect(f.ads.brand.value.brandName, 'Fabi & Ana Bronze!');
      expect(f.ads.brand.value.whatsapp, '');
      expect(f.ads.brand.value.instagram, '');
      expect(f.ads.brand.value.cleanInstagram, '');

      // Rascunhos não salvos no estilo blackGold devem refletir showExtraServices.
      final blackGoldDays = f.ads.days.where((d) => d.style == AdStyle.blackGold);
      expect(blackGoldDays, isNotEmpty);
      expect(blackGoldDays.every((d) => d.showExtraServices), isTrue);

      final caption = AdCopyBank.buildCaption(
        f.ads.days.first,
        f.ads.brand.value,
      );
      expect(caption, contains('#FabiAnaBronze'));
      expect(caption, isNot(contains('📲')));
      expect(caption, isNot(contains('📸')));
    },
  );

  test(
    'backup v6 rejeita registros adulterados e importa backup legado v5 sem erro',
    () async {
      await f.config.save(defaults(turns: 6));
      await f.clients.save(newClient('Clara'));
      await f.ads.init();
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(headline: 'Texto original', published: true),
      );

      final v6Backup = p.join(f.dir.path, 'v6_corrupt.db');
      await f.db.exportTo(v6Backup);

      // Adultera weekKey com data inexistente no calendário (2024-02-31).
      final corruptDate = await openDatabase(v6Backup);
      await corruptDate.update('WeeklyAdState', {'weekKey': '2024-02-31'});
      await corruptDate.close();
      await expectLater(f.db.importFrom(v6Backup), throwsFormatException);
      expect((await f.db.selectWeeklyAds(f.ads.weekKey))[1]?['headline'], 'Texto original');

      // Adultera copyIndex negativo.
      await f.db.exportTo(v6Backup);
      final corruptIndex = await openDatabase(v6Backup);
      await corruptIndex.update('WeeklyAdState', {'copyIndex': -3});
      await corruptIndex.close();
      await expectLater(f.db.importFrom(v6Backup), throwsFormatException);

      // Cria um backup v5 válido (sem tabelas de marketing) e importa na base v6.
      final v5Backup = p.join(f.dir.path, 'legacy_v5.db');
      final legacy = await openDatabase(
        v5Backup,
        version: 5,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(DatabaseHelper.packageTable);
          await db.execute(DatabaseHelper.bronzeTable);
          await db.execute(DatabaseHelper.configTable);
          await db.execute(DatabaseHelper.turnPresetTable);
        },
      );
      await legacy.insert('Config', defaults(turns: 6).toMap());
      await legacy.insert('Client', newClient('Helena').toMap());
      await legacy.close();

      await f.db.importFrom(v5Backup);
      await f.ads.init();
      expect((await f.db.selectAllClients()).single.name, 'Helena');
      expect(f.ads.brand.value.brandName, BrandProfile.defaults.brandName);
      expect(f.ads.publishedCount, 0);
    },
  );

  testWidgets(
    'stress test: textos no limite máximo, campos opcionais vazios e foto corrompida sem overflow',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      final badPhoto = File(p.join(f.dir.path, 'corrupt.jpg'))
        ..writeAsBytesSync([1, 2, 3, 4, 5]);

      final longBrand = BrandProfile.defaults.copyWith(
        brandName: 'Espaço Fabi Bronze Natural Studio',
        whatsapp: '(64) 99244-9140 / (64) 99999-8888',
        instagram: '@fabibronze.piracanjuba.oficial',
        cta: 'Reserve sua maca hoje pelo WhatsApp',
      );
      const emptyContactBrand = BrandProfile(
        brandName: 'Fabi Bronze',
        subtitle: 'Bronzeamento Natural',
        whatsapp: '',
        instagram: '',
        cta: '',
        city: '',
      );

      final week = AdCopyBank.generateWeek(DateTime(2026, 12, 21));
      for (final style in AdStyle.values) {
        for (final format in AdFormat.values) {
          final maxDraft = week.first.copyWith(
            style: style,
            format: format,
            kicker: 'ATENDIMENTO ESPECIAL DE VERÃO EM PIRACANJUBA',
            headline:
                'Venha renovar sua marquinha perfeita e aproveitar o sol incrível desta semana!',
            subheadline:
                'Protocolo completo de bronzeamento natural com cuidado, hidratação e viradas acompanhadas de perto para um resultado dourado.',
            highlight: 'Últimas vagas da semana • Chame agora no WhatsApp',
            showExtraServices: style == AdStyle.blackGold,
            photoPath: style == AdStyle.photoDay ? badPhoto.path : null,
            temperatureC: 35,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 280,
                    child: AdCanvas(draft: maxDraft, brand: longBrand),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Max text: $style $format',
          );

          final minimalDraft = week.first.copyWith(
            style: style,
            format: format,
            kicker: '',
            headline: 'Sol e bronze hoje',
            subheadline: '',
            highlight: '',
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 280,
                    child: AdCanvas(
                      draft: minimalDraft,
                      brand: emptyContactBrand,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Empty optional fields: $style $format',
          );
        }
      }
    },
  );

  testWidgets(
    'anúncios e editor funcionam em tela estreita 320x640 no modo escuro sem overflow',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const AdsPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // A arte capturada mede sempre 360 de largura: 3x resulta em 1080 px,
      // mesmo quando a tela estreita mostra a prévia menor.
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(
              of: find.ancestor(
                of: find.byType(AdCanvas).last,
                matching: find.byType(FittedBox),
              ),
              matching: find.byType(RepaintBoundary),
            )
            .last,
      );
      expect(boundary.debugNeedsPaint, isFalse);
      expect(
        boundary.size,
        f.ads.days.firstWhere((d) => d.weekday == f.ads.clock().weekday).format ==
                AdFormat.story
            ? const Size(360, 640)
            : const Size(360, 360),
      );

      await tester.tap(find.text('Editar arte'));
      await tester.pumpAndSettle();
      expect(find.byType(AdEditorPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Garante captura real de PNG via AdExporter.capturePng sem erro.
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: RepaintBoundary(
                  key: key,
                  child: AdCanvas(
                    draft: f.ads.days.first,
                    brand: BrandProfile.defaults,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/logo.jpg'),
          tester.element(find.byType(AdCanvas)),
        ),
      );
      await tester.pumpAndSettle();
      final bytes = await tester.runAsync(
        () => AdExporter.capturePng(key, format: AdFormat.story),
      );
      expect(bytes, isNotNull);
      expect(bytes!.take(4).toList(), [0x89, 0x50, 0x4E, 0x47]);

      // Navegação concorrente entre semanas não mistura rascunhos de semanas antigas.
      await tester.runAsync(() async {
        final f1 = f.ads.shiftWeek(1);
        final f2 = f.ads.shiftWeek(2);
        await Future.wait([f1, f2]);
      });
      expect(
        f.ads.days.every((d) => d.weekKey == f.ads.weekKey),
        isTrue,
      );
    },
  );
}
