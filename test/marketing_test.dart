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

  test('a semana não repete estilo e duas semanas passam por todos os diários', () {
    final weeks = [
      for (final day in [21, 28]) AdCopyBank.generateWeek(DateTime(2026, 12, day)),
    ];
    for (final week in weeks) {
      expect(week.map((d) => d.style).toSet(), hasLength(7));
    }
    expect(
      {for (final week in weeks) ...week.map((d) => d.style)},
      AdStyle.values.where((s) => s.isDailyRotation).toSet(),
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

  test('AdExporter invoca canal nativo Android para Instagram/WhatsApp/Facebook/TikTok', () async {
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
      SocialTarget.tiktok,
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
      'tiktok',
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
      expect(find.text('TikTok'), findsOneWidget);
      expect(find.text('Salvar na galeria'), findsOneWidget);
      expect(find.text('Outros apps'), findsOneWidget);

      // Troca formato para Feed (1:1) e estilo para Luxo Black & Gold.
      await tester.tap(find.text('Editar arte'));
      await tester.pumpAndSettle();
      expect(find.byType(AdEditorPage), findsOneWidget);
      await tester.tap(find.text('Estilo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Feed (1:1)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.days.first.format, AdFormat.square);

      // As miniaturas dos estilos rolam para o lado, mantendo a prévia fixa no topo.
      final previewTopBefore = tester.getTopLeft(find.byType(AdCanvas).first).dy;
      await tester.ensureVisible(find.text('Luxo Black & Gold'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Luxo Black & Gold'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.days.first.style, AdStyle.blackGold);
      await tester.drag(
        find.byKey(const ValueKey('editor_controls_scroll_style')),
        const Offset(0, -140),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(AdCanvas).first).dy,
        closeTo(previewTopBefore, 0.5),
      );

      // Edita a frase principal (as abas ficam sempre visíveis, sem precisar rolar).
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
        switch (f.ads.days
            .firstWhere((d) => d.weekday == f.ads.clock().weekday)
            .format) {
          AdFormat.story => const Size(360, 640),
          AdFormat.portrait => const Size(360, 450),
          AdFormat.square => const Size(360, 360),
        },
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

  test(
    'catálogo livre, personalizações visuais, antes/depois, galeria interna e backup v6/v7',
    () async {
      await f.config.save(defaults(turns: 6));
      await f.ads.init();

      // Cria artes no catálogo livre para todos os 7 temas comerciais.
      for (final theme in CatalogTheme.values) {
        final created = await f.ads.createCatalogAd(theme);
        expect(created.isCustom, isTrue);
        expect(created.customId, greaterThan(0));
        expect(created.customTheme, theme);
      }
      expect(f.ads.customAds, hasLength(CatalogTheme.values.length));

      // Personaliza paleta, fonte, posição, preço, 2 fotos (Antes & Depois) e legenda.
      final target = f.ads.customAds.first;
      final customized = target.copyWith(
        format: AdFormat.portrait,
        palette: AdPalette.roseGold,
        fontPair: AdFontPair.editorial,
        textPosition: AdTextPosition.bottom,
        showWeather: false,
        showLogo: true,
        showContacts: true,
        priceTag: '4 sessões por R\$ 240',
        photoPath: CuratedPhoto.gallery.first.ref,
        secondPhotoPath: '/tmp/cliente_local.jpg',
        photoZoom: 1.4,
        photoAlignX: -0.25,
        photoAlignY: 0.3,
        photoWarmth: 0.35,
        customCaption: 'Legenda VIP exclusiva #BronzeLuxo',
      );
      await f.ads.updateDraft(customized);
      expect(
        AdCopyBank.buildCaption(f.ads.customAds.first, f.ads.brand.value),
        'Legenda VIP exclusiva #BronzeLuxo',
      );

      // Duplica arte da semana para o catálogo livre.
      final copy = await f.ads.duplicateToCatalog(f.ads.days.first);
      expect(copy.isCustom, isTrue);
      expect(f.ads.customAds, hasLength(CatalogTheme.values.length + 1));

      // Exporta backup v7: preserva fotos da galeria interna (asset:) e limpa fotos locais.
      final backupV7 = p.join(f.dir.path, 'backup_v7.db');
      await f.db.exportTo(backupV7);
      await f.ads.deleteCatalogAd(copy);
      await f.ads.deleteCatalogAd(f.ads.customAds.first);
      expect(f.ads.customAds, hasLength(CatalogTheme.values.length - 1));

      await f.db.importFrom(backupV7);
      await f.ads.init();
      expect(f.ads.customAds, hasLength(CatalogTheme.values.length + 1));
      final restored = f.ads.customAds.firstWhere(
        (a) => a.customId == target.customId,
      );
      expect(restored.format, AdFormat.portrait);
      expect(restored.palette, AdPalette.roseGold);
      expect(restored.fontPair, AdFontPair.editorial);
      expect(restored.textPosition, AdTextPosition.bottom);
      expect(restored.showWeather, isFalse);
      expect(restored.priceTag, '4 sessões por R\$ 240');
      expect(restored.photoPath, CuratedPhoto.gallery.first.ref);
      expect(restored.secondPhotoPath, isNull); // foto local limpa no backup
      expect(restored.photoZoom, closeTo(1.4, 0.001));
      expect(restored.customCaption, 'Legenda VIP exclusiva #BronzeLuxo');

      // Importa também backup v6 legado (sem coluna logoPath/extrasJson e sem CustomAdDraft).
      final v6Path = p.join(f.dir.path, 'legacy_v6.db');
      final v6 = await openDatabase(
        v6Path,
        version: 6,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(DatabaseHelper.packageTable);
          await db.execute(DatabaseHelper.bronzeTable);
          await db.execute(DatabaseHelper.configTable);
          await db.execute(DatabaseHelper.turnPresetTable);
          await db.execute('''
            CREATE TABLE BrandProfile (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              brandName TEXT NOT NULL,
              subtitle TEXT NOT NULL,
              whatsapp TEXT NOT NULL,
              instagram TEXT NOT NULL,
              cta TEXT NOT NULL,
              extraServices TEXT NOT NULL,
              showExtraServices INTEGER NOT NULL DEFAULT 0,
              city TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE WeeklyAdState (
              weekKey TEXT NOT NULL,
              weekday INTEGER NOT NULL,
              style TEXT NOT NULL,
              format TEXT NOT NULL,
              weather TEXT NOT NULL,
              kicker TEXT NOT NULL,
              headline TEXT NOT NULL,
              subheadline TEXT NOT NULL,
              highlight TEXT NOT NULL,
              copyIndex INTEGER NOT NULL DEFAULT 0,
              photoPath TEXT NULL,
              showExtraServices INTEGER NOT NULL DEFAULT 0,
              published INTEGER NOT NULL DEFAULT 0,
              PRIMARY KEY (weekKey, weekday)
            )
          ''');
        },
      );
      await v6.insert('Config', defaults(turns: 6).toMap());
      await v6.insert('BrandProfile', {
        'id': 1,
        'brandName': 'Estúdio Sol',
        'subtitle': 'Bronze Natural',
        'whatsapp': '(64) 98888-7777',
        'instagram': '@estudiosol',
        'cta': 'Agende já',
        'extraServices': 'Bronze',
        'showExtraServices': 0,
        'city': 'Piracanjuba - GO',
      });
      await v6.close();

      await f.db.importFrom(v6Path);
      await f.ads.init();
      expect(f.ads.brand.value.brandName, 'Estúdio Sol');
      expect(f.ads.customAds, isEmpty);
    },
  );

  test('AdExporter suporta salvar direto na galeria no Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const channel = MethodChannel('fabi_bronze/social_share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'shareImage') {
        final args = call.arguments as Map<Object?, Object?>;
        if (args['target'] == 'save_gallery') return 'saved';
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    final dummyFile = File(p.join(f.dir.path, 'art_hd.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);

    final outcome = await AdExporter.share(
      file: dummyFile,
      target: SocialTarget.saveGallery,
      format: AdFormat.portrait,
      caption: 'Legenda',
    );
    expect(outcome, ExportOutcome.savedToGallery);
  });

  testWidgets(
    'renderiza todas as paletas, pares de fontes, modo Antes & Depois e catálogo livre na UI',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      await tester.runAsync(() => f.ads.init());
      final sample = f.ads.days.first;

      for (final palette in AdPalette.values) {
        for (final font in AdFontPair.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 260,
                    child: AdCanvas(
                      draft: sample.copyWith(
                        style: AdStyle.polaroid,
                        format: AdFormat.portrait,
                        palette: palette,
                        fontPair: font,
                        priceTag: 'R\$ 90,00',
                        photoPath: CuratedPhoto.gallery[0].ref,
                        secondPhotoPath: CuratedPhoto.gallery[1].ref,
                      ),
                      brand: BrandProfile.defaults,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      }

      // Testa fluxo simplificado da AdsPage: Nova frase em 1 clique, Editar legenda em 1 clique,
      // toque direto na arte e criação em tela cheia no Catálogo Livre.
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await tester.pumpAndSettle();

      final todayWeekday = f.ads.clock().weekday;
      final beforePhrase = f.ads.days
          .firstWhere((d) => d.weekday == todayWeekday)
          .headline;
      await tester.tap(find.text('Nova frase'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(
        f.ads.days.firstWhere((d) => d.weekday == todayWeekday).headline,
        isNot(equals(beforePhrase)),
      );

      await tester.ensureVisible(find.byTooltip('Editar legenda'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Editar legenda'));
      await tester.pumpAndSettle();
      expect(find.text('Legenda da publicação'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Catálogo livre'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catálogo livre'));
      await tester.pumpAndSettle();
      expect(find.text('Seu catálogo livre de artes'), findsOneWidget);

      await tester.tap(find.text('Nova arte'));
      await tester.pumpAndSettle();
      expect(find.text('Nova arte do catálogo'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);

      await tester.tap(find.text('Horários & Vagas'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.customAds, hasLength(1));
      expect(f.ads.customAds.single.style, AdStyle.schedule);
      // Já abre direto no editor para personalizar sem clique extra.
      expect(find.byType(AdEditorPage), findsOneWidget);

      // Testa aba Foto simplificada: Antes & Depois em 1 clique sem modal e gesto direto na foto.
      await tester.tap(find.text('Foto'));
      await tester.pumpAndSettle();
      expect(find.text('Galeria'), findsOneWidget);
      expect(find.text('Câmera'), findsOneWidget);
      expect(find.text('Zoom'), findsNothing);
      expect(find.text('Posição horizontal'), findsNothing);
      expect(find.text('Posição vertical'), findsNothing);

      await tester.tap(find.text('Antes & Depois (2 fotos)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.customAds.single.style, AdStyle.polaroid);
      expect(f.ads.customAds.single.secondPhotoPath, isNotNull);

      // Gesto de arrasto direto na foto da prévia atualiza o enquadramento.
      await tester.runAsync(
        () => f.ads.updateDraft(
          f.ads.customAds.single.copyWith(photoZoom: 1.6),
        ),
      );
      await tester.pumpAndSettle();
      final editorCanvas = find
          .descendant(
            of: find.byType(AdEditorPage),
            matching: find.byType(AdCanvas),
          )
          .first;
      final canvasRect = tester.getRect(editorCanvas);
      await tester.dragFrom(
        canvasRect.topLeft +
            Offset(canvasRect.width * 0.26, canvasRect.height * 0.28),
        const Offset(-28, -20),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.ads.customAds.single.photoAlignX, isNot(equals(0.0)));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'não apaga foto compartilhada entre semanas, cópias ou logo enquanto houver referência no banco',
    () async {
      await f.ads.init();
      final photosDir = Directory(p.join(f.dir.path, 'ad_photos'))
        ..createSync(recursive: true);
      final sharedPhoto = File(p.join(photosDir.path, 'foto_compartilhada.jpg'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final secondPhoto = File(p.join(photosDir.path, 'foto_antes_depois.jpg'))
        ..writeAsBytesSync([5, 6, 7, 8]);
      final logoFile = File(p.join(photosDir.path, 'logo_marca.jpg'))
        ..writeAsBytesSync([9, 10, 11]);

      // Usa as fotos na Semana 1 e duplica a arte para o Catálogo Livre.
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(
          photoPath: sharedPhoto.path,
          secondPhotoPath: secondPhoto.path,
        ),
      );
      final copy = await f.ads.duplicateToCatalog(f.ads.days.first);
      expect(copy.photoPath, sharedPhoto.path);
      expect(copy.secondPhotoPath, secondPhoto.path);

      // Usa também na Semana 2 e navega para a Semana 2 (Semana 1 sai da memória).
      await f.ads.shiftWeek(1);
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(photoPath: sharedPhoto.path),
      );

      // Apagar a cópia do catálogo e limpar a Semana 2 NÃO pode apagar o arquivo
      // porque a Semana 1 (no SQLite) ainda referencia sharedPhoto e secondPhoto!
      await f.ads.deleteCatalogAd(copy);
      await f.ads.resetCurrentWeek();
      expect(sharedPhoto.existsSync(), isTrue);
      expect(secondPhoto.existsSync(), isTrue);

      // Volta para a Semana 1 e remove as referências: agora sim os arquivos órfãos somem.
      await f.ads.shiftWeek(-1);
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(
          clearPhoto: true,
          clearSecondPhoto: true,
        ),
      );
      expect(sharedPhoto.existsSync(), isFalse);
      expect(secondPhoto.existsSync(), isFalse);

      // Logo salvo na marca só é apagado quando substituído/removido sem outra referência.
      await f.ads.saveBrand(
        f.ads.brand.value.copyWith(logoPath: logoFile.path),
      );
      expect(logoFile.existsSync(), isTrue);
      await f.ads.saveBrand(
        f.ads.brand.value.copyWith(clearLogo: true),
      );
      expect(logoFile.existsSync(), isFalse);
    },
  );

  test(
    'rejeita extrasJson e CustomAdDraft corrompidos no importFrom sem alterar dados locais',
    () async {
      await f.config.save(defaults(turns: 6));
      await f.ads.init();
      final goodCustom = await f.ads.createCatalogAd(CatalogTheme.packages);

      final corruptFile = p.join(f.dir.path, 'v7_corrupt.db');

      // 1) Tipo inválido em extrasJson (palette numérico em vez de String).
      await f.db.exportTo(corruptFile);
      var raw = await openDatabase(corruptFile);
      await raw.update('CustomAdDraft', {'extrasJson': '{"palette": 99}'});
      await raw.close();
      await expectLater(f.db.importFrom(corruptFile), throwsFormatException);

      // 2) copyIndex negativo dentro de extrasJson.
      await f.db.exportTo(corruptFile);
      raw = await openDatabase(corruptFile);
      await raw.update('CustomAdDraft', {'extrasJson': '{"copyIndex": -2}'});
      await raw.close();
      await expectLater(f.db.importFrom(corruptFile), throwsFormatException);

      // 3) Data impossível em CustomAdDraft.createdAt (2024-02-31).
      await f.db.exportTo(corruptFile);
      raw = await openDatabase(corruptFile);
      await raw.update('CustomAdDraft', {'createdAt': '2024-02-31T10:00:00'});
      await raw.close();
      await expectLater(f.db.importFrom(corruptFile), throwsFormatException);

      // Dados locais permanecem intactos após todas as tentativas inválidas.
      await f.ads.init();
      expect(f.ads.customAds.map((a) => a.customId), [goodCustom.customId]);
    },
  );

  test(
    'dia fechado oculta preços/legenda comercial, releaseWeather restaura padrão e cycleCopy gira catálogo',
    () async {
      await f.ads.init();
      await f.ads.saveBrand(
        f.ads.brand.value.copyWith(showExtraServices: true),
      );

      // Dia com preço e legenda personalizada: ao fechar, legenda e aviso não exibem oferta comercial.
      final monday = f.ads.days.first;
      await f.ads.updateDraft(
        monday.copyWith(
          priceTag: 'R\$ 99,00',
          customCaption: 'Promoção imperdível hoje!',
          infoItems: '08:00 • 1 vaga',
        ),
      );
      await f.ads.setClosed(f.ads.days.first, closed: true);
      final closedMonday = f.ads.days.first;
      final closedCaption = AdCopyBank.buildCaption(
        closedMonday,
        f.ads.brand.value,
      );
      expect(closedCaption, isNot(contains('Promoção imperdível')));
      expect(closedCaption, isNot(contains('R\$ 99,00')));
      expect(closedCaption, isNot(contains('08:00')));

      // releaseWeather sem previsão em cache devolve ao clima sugerido do template do dia.
      await f.ads.setClosed(closedMonday, closed: false);
      final expectedDefaultMood = AdCopyBank.defaultWeatherFor(f.ads.days.first);
      final differentMood = WeatherMood.values.firstWhere(
        (m) => m != expectedDefaultMood,
      );
      await f.ads.chooseWeather(f.ads.days.first, differentMood);
      expect(f.ads.days.first.weather, differentMood);
      expect(f.ads.days.first.weatherChosen, isTrue);
      await f.ads.releaseWeather(f.ads.days.first);
      expect(f.ads.days.first.weather, expectedDefaultMood);
      expect(f.ads.days.first.weatherChosen, isFalse);

      // Catálogo livre: legenda não inclui dia da semana fixo e cycleCopy gira preço padrão, mas preserva preço editado.
      final promo = await f.ads.createCatalogAd(CatalogTheme.packages);
      final promoCaption = AdCopyBank.buildCaption(promo, f.ads.brand.value);
      expect(promoCaption, isNot(contains('— ${AdCopyBank.weekdayName(promo.weekday)}')));

      final firstPrice = promo.priceTag;
      await f.ads.cycleCopy(promo);
      final rotated = f.ads.customAds.firstWhere((a) => a.customId == promo.customId);
      expect(rotated.copyIndex, 1);
      expect(rotated.priceTag, isNot(equals(firstPrice)));

      await f.ads.updateDraft(rotated.copyWith(priceTag: 'Pacote VIP R\$ 280'));
      await f.ads.cycleCopy(rotated);
      final preserved = f.ads.customAds.firstWhere((a) => a.customId == promo.customId);
      expect(preserved.priceTag, 'Pacote VIP R\$ 280');

      // Duplicar uma arte semanal sugerida para o Catálogo Livre não acusa falso positivo de texto digitado.
      final weeklyCopy = await f.ads.duplicateToCatalog(f.ads.days.first);
      expect(AdCopyBank.hasCustomText(weeklyCopy), isFalse);
      await f.ads.updateDraft(
        f.ads.days.first.copyWith(headline: 'Frase digitada pela Fabi'),
      );
      final customTyped = await f.ads.duplicateToCatalog(f.ads.days.first);
      expect(AdCopyBank.hasCustomText(customTyped), isTrue);
    },
  );

  testWidgets(
    '320x640 com fonte 1.6x, cancelamento de gesto na foto, seções expansíveis estáveis e exportação direto do editor',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() {
        tester.platformDispatcher.clearTextScaleFactorTestValue();
        tester.view.reset();
      });

      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tocar direto na prévia da arte na AdsPage abre o AdEditorPage.
      await tester.ensureVisible(find.byType(AdCanvas).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AdCanvas).last);
      await tester.pumpAndSettle();
      expect(find.byType(AdEditorPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Abre aba Estilo e expande Clima e Cores/letras/selos: clicar em chips não fecha a seção.
      await tester.tap(find.text('Estilo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cores, letras e selos'));
      await tester.tap(find.text('Cores, letras e selos'));
      await tester.pumpAndSettle();
      expect(find.text('Paleta de cores'), findsOneWidget);
      await tester.ensureVisible(find.text('Rosé & Nude'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rosé & Nude'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      // O ExpansionTile continua aberto após escolher uma paleta!
      expect(find.text('Paleta de cores'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Ativa Antes & Depois na aba Foto sem overflow em 320x640 @ 1.6x.
      await tester.ensureVisible(find.text('Foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Foto'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Antes & Depois (2 fotos)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Antes & Depois (2 fotos)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Simula um gesto de arrasto na foto cancelado pelo sistema (PointerCancelEvent):
      // o deslocamento é salvo e não trava edições posteriores.
      final weekday = f.ads.clock().weekday;
      await tester.runAsync(
        () => f.ads.updateDraft(
          f.ads.days
              .firstWhere((d) => d.weekday == weekday)
              .copyWith(
                style: AdStyle.photoDay,
                photoZoom: 1.8,
                clearSecondPhoto: true,
              ),
        ),
      );
      await tester.pumpAndSettle();
      final editorCanvas = find
          .descendant(
            of: find.byType(AdEditorPage),
            matching: find.byType(AdCanvas),
          )
          .first;
      await tester.ensureVisible(editorCanvas);
      await tester.pumpAndSettle();
      final canvasRect = tester.getRect(editorCanvas);
      // Inicia no terço superior da foto (acima do cartão de vidro fosco).
      final startPoint =
          canvasRect.topLeft +
          Offset(canvasRect.width * 0.5, canvasRect.height * 0.28);
      final gesture = await tester.startGesture(startPoint);
      await gesture.moveBy(const Offset(-22, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-22, 0)); // vence kPanSlop (36px) -> onScaleStart
      await tester.pump();
      await gesture.moveBy(const Offset(-35, 0)); // dispara onScaleUpdate
      await tester.pump();
      await gesture.cancel();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      final afterCancel = f.ads.days.firstWhere((d) => d.weekday == weekday);
      expect(afterCancel.photoAlignX, greaterThan(0.05));

      // Mudança posterior na arte reflete imediatamente (sem ficar sombreada por estado de gesto).
      await tester.runAsync(
        () => f.ads.updateDraft(
          afterCancel.copyWith(headline: 'Frase pós-gesto visível'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Frase pós-gesto visível'), findsWidgets);

      // Exporta PNG 1080x1920 direto do topo do AdEditorPage sem precisar sair da tela.
      const share = MethodChannel('fabi_bronze/social_share');
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      final savedPaths = <String>[];
      messenger
        ..setMockMethodCallHandler(paths, (_) async => f.dir.path)
        ..setMockMethodCallHandler(share, (call) async {
          savedPaths.add((call.arguments as Map)['path'] as String);
          return 'saved';
        });
      addTearDown(() {
        messenger
          ..setMockMethodCallHandler(paths, null)
          ..setMockMethodCallHandler(share, null);
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.tap(find.byTooltip('Salvar na galeria'));
        for (var i = 0; i < 60 && savedPaths.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      expect(savedPaths, hasLength(1));
      final png = ByteData.sublistView(
        File(savedPaths.single).readAsBytesSync(),
      );
      expect((png.getUint32(16), png.getUint32(20)), (1080, 1920));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compartilhamento direto no TikTok copia legenda, respeita falha de clipboard e preserva Outros apps',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      const share = MethodChannel('fabi_bronze/social_share');
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <Map<Object?, Object?>>[];
      String? copiedText;
      var failClipboard = false;

      messenger
        ..setMockMethodCallHandler(paths, (_) async => f.dir.path)
        ..setMockMethodCallHandler(share, (call) async {
          calls.add(call.arguments as Map<Object?, Object?>);
          return 'launched';
        })
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            if (failClipboard) {
              throw PlatformException(code: 'clipboard_blocked');
            }
            copiedText = (call.arguments as Map)['text'] as String?;
            return null;
          }
          return null;
        });
      addTearDown(() {
        messenger
          ..setMockMethodCallHandler(paths, null)
          ..setMockMethodCallHandler(share, null)
          ..setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await tester.pumpAndSettle();

      // Garante que SocialTarget.system nunca passa pelo canal de envio direto.
      final dummyFile = File(p.join(f.dir.path, 'system_art.png'))
        ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);
      const sharePlus = MethodChannel('dev.fluttercommunity.plus/share');
      String? sharePlusMethod;
      messenger.setMockMethodCallHandler(sharePlus, (call) async {
        sharePlusMethod = call.method;
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(sharePlus, null));

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await AdExporter.share(
          file: dummyFile,
          target: SocialTarget.system,
          format: AdFormat.story,
          caption: 'Legenda geral',
        );
        expect(calls, isEmpty);
        expect(sharePlusMethod, 'shareFiles');

        // 1) Toca em TikTok na AdsPage: envia PNG 1080x1920, copia legenda e marca publicado.
        await tester.tap(find.text('TikTok'));
        for (var i = 0; i < 60 && f.ads.publishedCount == 0; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pump();
        expect(calls.single['target'], 'tiktok');
        final png = ByteData.sublistView(
          File(calls.single['path'] as String).readAsBytesSync(),
        );
        expect((png.getUint32(16), png.getUint32(20)), (1080, 1920));
        expect(copiedText, isNotNull);
        expect(copiedText, isNotEmpty);
        expect(f.ads.publishedCount, 1);
        expect(find.text('Abrindo TikTok (legenda copiada)!'), findsOneWidget);

        // 2) No editor, falha no clipboard não mente que a legenda foi copiada.
        failClipboard = true;
        await tester.tap(find.text('Editar arte'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Publicar arte'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Enviar para TikTok'));
        for (var i = 0; i < 60 && calls.length < 2; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        // Aguarda a troca animada da snackbar anterior (hideCurrentSnackBar).
        for (var i = 0;
            i < 20 && find.text('Abrindo TikTok!').evaluate().isEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(calls.last['target'], 'tiktok');
        expect(find.text('Abrindo TikTok!'), findsOneWidget);
        expect(
          find.text('Abrindo TikTok (legenda copiada)!'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
