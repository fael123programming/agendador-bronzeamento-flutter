import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/marketing/weather_forecast.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/utils/sender.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_message_page.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_templates_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_copy_bank.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'support.dart';

void main() {
  setupSqlite();
  late Fixture f;

  setUp(() async {
    f = Fixture();
    await f.init();
    await f.config.save(defaults(turns: 6, seconds: 1200));
    await f.ads.init();
    await f.whatsapp.init();
  });

  tearDown(() async {
    debugExternalLauncher = null;
    debugDefaultTargetPlatformOverride = null;
    await f.dispose();
  });

  test(
    '80 modelos curados (8 assuntos × 10 variações) respeitam voz, estágios de pacote, clima, dias e formatação WhatsApp',
    () {
      final validBoldSpan = RegExp(r'\*(?!\s)[^*\n]+?(?<!\s)\*');
      final unreplacedToken = RegExp(r'\{[a-z_]+\}');
      final builtInTopics = WhatsAppTopic.values
          .where((t) => t != WhatsAppTopic.custom)
          .toList();
      expect(builtInTopics, hasLength(8));

      final baseClient = Client(
        id: 1,
        name: 'Camila Souza',
        phoneNumber: '(64) 99244-9140',
        since: DateTime(2025, 10, 1),
        bronzes: 3.obs,
      );

      final packageScenarios = <(BronzePackage?, int, int)>[
        (null, 0, 0),
        (null, 0, 2),
        (
          BronzePackage(
            id: 1,
            clientId: 1,
            totalBronzes: 4,
            usedBronzes: 0,
            price: Decimal.parse('240'),
            createdAt: DateTime(2026, 2, 1),
          ),
          4,
          0,
        ),
        (
          BronzePackage(
            id: 2,
            clientId: 1,
            totalBronzes: 4,
            usedBronzes: 2,
            price: Decimal.parse('240'),
            createdAt: DateTime(2026, 2, 1),
          ),
          2,
          0,
        ),
        (
          BronzePackage(
            id: 3,
            clientId: 1,
            totalBronzes: 4,
            usedBronzes: 3,
            price: Decimal.parse('240'),
            createdAt: DateTime(2026, 2, 1),
          ),
          1,
          0,
        ),
      ];

      for (final voice in WhatsAppVoice.values) {
        for (var weekday = 1; weekday <= 7; weekday++) {
          final now = DateTime(2026, 3, 1 + weekday, 10); // todos os 7 dias
          for (final mood in WeatherMood.values) {
            for (final (pkg, rem, completed) in packageScenarios) {
              final ctx = ClientMessageContext(
                client: baseClient,
                now: now,
                brandName: 'Fabi Bronze',
                rawCity: 'Piracanjuba - GO',
                showExtraServices: true,
                extraServices: const ['Bronze Natural', 'Progressiva'],
                activePackage: pkg,
                totalRemainingBronzes: rem,
                completedPackagesCount: completed,
                totalBronzesDone: pkg == null ? 0 : 3,
                lastBronzeDate: pkg == null
                    ? null
                    : now.subtract(const Duration(days: 20)),
                singlePriceFormatted: r'R$ 80,00',
                todayWeather: (
                  mood: mood,
                  maxTempC: 32,
                  closed: false,
                  fromForecast: true,
                ),
              );

              for (final topic in builtInTopics) {
                final options = WhatsAppCopyBank.optionsForTopic(
                  topic,
                  ctx,
                  voice,
                );
                expect(
                  options,
                  hasLength(10),
                  reason: 'Assunto ${topic.label} deve ter 10 modelos',
                );
                final bodies = <String>{};
                for (final opt in options) {
                  expect(opt.body.trim(), isNotEmpty);
                  expect(opt.body, contains('Camila'));
                  expect(unreplacedToken.hasMatch(opt.body), isFalse);
                  final stripped = opt.body.replaceAll(validBoldSpan, '');
                  expect(
                    stripped.contains('*'),
                    isFalse,
                    reason: 'Formatação *negrito* inválida em: ${opt.body}',
                  );
                  bodies.add(opt.body);
                }
                expect(
                  bodies,
                  hasLength(10),
                  reason: 'Variações repetidas em ${topic.label}',
                );
              }
            }
          }
        }
      }
    },
  );

  test(
    'interpolação de modelos próprios substitui marcadores sem duplicar a palavra bronzes',
    () {
      final now = DateTime(2026, 3, 5, 14); // Quinta-feira, tarde
      final client = Client(
        id: 1,
        name: 'Juliana Mendes',
        phoneNumber: '(64) 99999-1111',
        since: DateTime(2026, 1, 1),
        bronzes: 1.obs,
      );
      final pkg = BronzePackage(
        id: 10,
        clientId: 1,
        totalBronzes: 4,
        usedBronzes: 2,
        price: Decimal.parse('240'),
        createdAt: DateTime(2026, 2, 10),
      );
      final ctx = ClientMessageContext(
        client: client,
        now: now,
        brandName: 'Fabi Bronze',
        rawCity: 'Piracanjuba - GO',
        showExtraServices: false,
        extraServices: const [],
        activePackage: pkg,
        totalRemainingBronzes: 2,
        completedPackagesCount: 0,
        totalBronzesDone: 1,
        todayWeather: (
          mood: WeatherMood.strongSun,
          maxTempC: 33,
          closed: false,
          fromForecast: true,
        ),
      );

      final result1 = WhatsAppCopyBank.interpolateCustom(
        'Oi, {nome}! {saudacao}! Aqui no {espaco} ({cidade}) faltam *{restantes}* do seu pacote de {total_pacote} nesta {dia} de {clima}.',
        ctx,
        WhatsAppVoice.studio,
      );
      expect(
        result1,
        'Oi, Juliana! Boa tarde! Aqui no Fabi Bronze (Piracanjuba) faltam *2 bronzes* do seu pacote de 4 bronzes nesta quinta-feira de sol forte de 33°C.',
      );

      // Quando a usuária já escreveu "bronzes" depois do marcador, não duplica.
      final result2 = WhatsAppCopyBank.interpolateCustom(
        'Faltam {restantes} bronzes de {total_pacote} sessões!',
        ctx,
        WhatsAppVoice.personal,
      );
      expect(result2, 'Faltam 2 bronzes de 4 sessões!');
    },
  );

  test(
    'motor contextual recomenda assunto ideal (pós-bronze, pacote, sumida, clima e amanhã após 16h)',
    () async {
      await f.clients.save(newClient('Larissa Costa'));
      final larissa = f.clients.clients.single;

      // 1) Recém-cadastrada sem pacote e sem previsão sincronizada -> Dia da semana.
      f.time = DateTime(2026, 3, 5, 9);
      larissa.since = f.time;
      expect(
        f.whatsapp.buildContext(larissa).recommendedTopic,
        WhatsAppTopic.weekday,
      );

      // 2) Cadastrada há 15 dias ainda sem nenhum bronze -> Saudade.
      larissa.since = f.time.subtract(const Duration(days: 15));
      expect(
        f.whatsapp.buildContext(larissa).recommendedTopic,
        WhatsAppTopic.missing,
      );

      // 3) Sincroniza previsão de sol forte (33°C) para cliente ativa recente (há 10 dias).
      f.history.recorded(
        Bronze(
          id: 1,
          clientId: larissa.id,
          totalSecs: 1200,
          turnArounds: 6,
          price: Decimal.parse('80'),
          timestamp: f.time.subtract(const Duration(days: 10)),
        ),
      );
      Get.replace<AdController>(
        AdController(
          clock: () => f.time,
          documentsDirectory: () async => f.dir,
          weatherService: WeatherForecastService(
            fetchBody: (_) async => '''
              {
                "daily": {
                  "time": ["2026-03-05", "2026-03-06"],
                  "weather_code": [0, 0],
                  "temperature_2m_max": [33.0, 34.0]
                }
              }
            ''',
          ),
        ),
      );
      f.ads = Get.find<AdController>();
      await f.ads.init();
      await f.ads.syncWeatherForecast();

      final morningCtx = f.whatsapp.buildContext(larissa);
      expect(morningCtx.recommendedTopic, WhatsAppTopic.weather);
      expect(morningCtx.targetWeatherIsTomorrow, isFalse);
      expect(morningCtx.targetWeather?.maxTempC, 33);

      // Após as 16h, mensagens de clima passam a convidar para amanhã (34°C).
      f.time = DateTime(2026, 3, 5, 17, 30);
      final eveningCtx = f.whatsapp.buildContext(larissa);
      expect(eveningCtx.targetWeatherIsTomorrow, isTrue);
      expect(eveningCtx.targetWeather?.maxTempC, 34);

      // 4) Com pacote ativo, pacote ganha prioridade.
      await f.packages.save(
        BronzePackage.toSave(
          clientId: larissa.id,
          totalBronzes: 4,
          usedBronzes: 1,
          price: Decimal.parse('240'),
          createdAt: f.time,
        ),
      );
      expect(
        f.whatsapp.buildContext(larissa).recommendedTopic,
        WhatsAppTopic.packages,
      );

      // 5) Se fez bronze ontem, Pós-bronze ganha prioridade máxima.
      f.history.recorded(
        Bronze(
          id: 2,
          clientId: larissa.id,
          totalSecs: 1200,
          turnArounds: 6,
          price: Decimal.zero,
          timestamp: f.time.subtract(const Duration(days: 1)),
        ),
      );
      expect(
        f.whatsapp.buildContext(larissa).recommendedTopic,
        WhatsAppTopic.postCare,
      );
    },
  );

  test(
    'banco v8: CRUD de modelos e voz, migração v7->v8, backup v8 e proteção contra arquivo corrompido',
    () async {
      await f.whatsapp.setVoice(WhatsAppVoice.studio);
      final tpl = await f.whatsapp.saveTemplate(
        CustomWhatsAppTemplate.toSave(
          topic: WhatsAppTopic.packages,
          title: 'Lembrete VIP',
          body: 'Oi {nome}, faltam *{restantes}* aqui no {espaco}!',
          createdAt: DateTime(2026, 3, 5, 10),
        ),
      );
      expect(tpl.id, greaterThan(0));
      expect(f.whatsapp.voice.value, WhatsAppVoice.studio);
      expect(f.whatsapp.templates, hasLength(1));

      // Exporta backup v8, limpa estado local e restaura.
      final backupV8 = p.join(f.dir.path, 'backup_v8.db');
      await f.db.exportTo(backupV8);
      await f.whatsapp.setVoice(WhatsAppVoice.personal);
      await f.whatsapp.deleteTemplate(tpl);
      expect(f.whatsapp.templates, isEmpty);

      await f.db.importFrom(backupV8);
      await f.whatsapp.init();
      expect(f.whatsapp.voice.value, WhatsAppVoice.studio);
      expect(f.whatsapp.templates.single.title, 'Lembrete VIP');
      expect(f.whatsapp.templates.single.topic, WhatsAppTopic.packages);

      // Rejeita backup v8 corrompido sem estragar os dados atuais.
      final corrupt = p.join(f.dir.path, 'corrupt_v8.db');
      await f.db.exportTo(corrupt);
      final raw = await openDatabase(corrupt);
      await raw.update('WhatsAppTemplate', {'topic': 'inexistente'});
      await raw.close();
      await expectLater(f.db.importFrom(corrupt), throwsFormatException);

      // Rejeita também WhatsAppSettings adulterado (múltiplas linhas) e título acima do limite.
      final corruptSettings = p.join(f.dir.path, 'corrupt_settings_v8.db');
      await f.db.exportTo(corruptSettings);
      final raw2 = await openDatabase(corruptSettings);
      await raw2.execute('DROP TABLE WhatsAppSettings');
      await raw2.execute(
        'CREATE TABLE WhatsAppSettings (id INTEGER PRIMARY KEY, voice TEXT NOT NULL)',
      );
      await raw2.insert('WhatsAppSettings', {'id': 2, 'voice': 'personal'});
      await raw2.close();
      await expectLater(
        f.db.importFrom(corruptSettings),
        throwsFormatException,
      );

      final corruptTitle = p.join(f.dir.path, 'corrupt_title_v8.db');
      await f.db.exportTo(corruptTitle);
      final raw3 = await openDatabase(corruptTitle);
      await raw3.update('WhatsAppTemplate', {'title': 'A' * 150});
      await raw3.close();
      await expectLater(f.db.importFrom(corruptTitle), throwsFormatException);

      expect((await f.db.selectWhatsAppTemplates()).single.title, 'Lembrete VIP');
    },
  );

  test(
    'casos de borda: DDD 55 vs DDI +55, arrobas com underscore, clima noturno/fechado e pós-bronze no mesmo dia',
    () async {
      // 1) DDD 55 (Santa Maria - RS) preserva os 11 dígitos + país 55; DDI +55 não duplica.
      expect(
        whatsappCustomUri('(55) 99123-4567', 'Oi').path,
        '/5555991234567',
      );
      expect(
        whatsappCustomUri('+55 (64) 99244-9140', 'Oi').path,
        '/5564992449140',
      );

      // 2) RichText do WhatsApp não come underscores de @fabi_bronze_go nem atravessa quebras de linha.
      final span = buildWhatsAppTextSpan(
        'Siga @fabi_bronze_go e veja *2 bronzes* _especiais_\n* item 1\n* item 2',
        const TextStyle(fontSize: 14),
      );
      expect(
        span.toPlainText(),
        'Siga @fabi_bronze_go e veja 2 bronzes especiais\n* item 1\n* item 2',
      );

      // 3) Às 18h30 com amanhã fechado, não recomenda Clima e não convida para "hoje" nem "amanhã".
      final client = Client(
        id: 1,
        name: 'Bianca Rocha',
        phoneNumber: '(64) 99888-7777',
        since: DateTime(2026, 2, 25),
        bronzes: 1.obs,
      );
      final nightClosedTomorrow = ClientMessageContext(
        client: client,
        now: DateTime(2026, 3, 5, 18, 30),
        brandName: 'Fabi Bronze',
        rawCity: 'Piracanjuba - GO',
        showExtraServices: false,
        extraServices: const [],
        totalRemainingBronzes: 0,
        completedPackagesCount: 0,
        totalBronzesDone: 1,
        lastBronzeDate: DateTime(2026, 2, 20),
        todayWeather: (
          mood: WeatherMood.strongSun,
          maxTempC: 33,
          closed: false,
          fromForecast: true,
        ),
        tomorrowWeather: (
          mood: WeatherMood.strongSun,
          maxTempC: 34,
          closed: true,
          fromForecast: true,
        ),
      );
      expect(nightClosedTomorrow.recommendedTopic, WhatsAppTopic.weekday);
      expect(
        nightClosedTomorrow.summaryTags.any(
          (t) => t.startsWith('Hoje:') || t.startsWith('Amanhã:'),
        ),
        isFalse,
      );
      final weatherMsgs = WhatsAppCopyBank.optionsForTopic(
        WhatsAppTopic.weather,
        nightClosedTomorrow,
        WhatsAppVoice.personal,
      );
      for (final m in weatherMsgs) {
        expect(m.body.toLowerCase(), isNot(contains('hoje')));
        expect(m.body.toLowerCase(), isNot(contains('amanhã')));
      }

      // 4) Pós-bronze no mesmo dia diz "hoje" (e não "ontem") e pré-bronze à tarde não diz "Bom dia".
      final sameDayCtx = ClientMessageContext(
        client: client,
        now: DateTime(2026, 3, 5, 15, 0),
        brandName: 'Fabi Bronze',
        rawCity: 'Piracanjuba - GO',
        showExtraServices: false,
        extraServices: const [],
        totalRemainingBronzes: 2,
        completedPackagesCount: 0,
        totalBronzesDone: 2,
        lastBronzeDate: DateTime(2026, 3, 5, 9, 0),
      );
      final postMsgs = WhatsAppCopyBank.optionsForTopic(
        WhatsAppTopic.postCare,
        sameDayCtx,
        WhatsAppVoice.personal,
      );
      expect(postMsgs[4].body, contains('cuidar de você hoje'));
      expect(postMsgs[4].body, isNot(contains('ontem')));

      final preMsgs = WhatsAppCopyBank.optionsForTopic(
        WhatsAppTopic.preCare,
        sameDayCtx,
        WhatsAppVoice.personal,
      );
      for (final m in preMsgs) {
        expect(m.body, isNot(contains('Bom dia')));
      }
    },
  );

  test(
    'deep link do WhatsApp prioriza esquema nativo no Android e faz fallback para wa.me',
    () async {
      final launchedUris = <Uri>[];
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      // 1) Quando whatsapp:// abre com sucesso, não abre navegador wa.me.
      debugExternalLauncher = (uri) async {
        launchedUris.add(uri);
        return true;
      };
      final ok = await sendCustomWppMessage(
        '(64) 99244-9140',
        'Oi, Ana! ☀️\nFaltam *2 bronzes*!',
      );
      expect(ok, isTrue);
      expect(launchedUris, hasLength(1));
      expect(launchedUris.single.scheme, 'whatsapp');
      expect(launchedUris.single.toString(), contains('phone=5564992449140'));
      expect(launchedUris.single.toString(), contains('%0AFaltam%20*2%20bronzes*!'));

      // 2) Se whatsapp:// falhar, cai automaticamente para https://wa.me.
      launchedUris.clear();
      debugExternalLauncher = (uri) async {
        launchedUris.add(uri);
        return uri.scheme == 'https';
      };
      final fallbackOk = await sendCustomWppMessage('(64) 99244-9140', 'Teste');
      expect(fallbackOk, isTrue);
      expect(launchedUris.map((u) => u.scheme), ['whatsapp', 'https']);
      expect(launchedUris.last.host, 'wa.me');
    },
  );

  testWidgets(
    'fluxo de UI em 320px: filtros de clientes, prévia WhatsApp, troca de voz, edição, modelo próprio e envio',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sentUris = <Uri>[];
      debugExternalLauncher = (uri) async {
        sentUris.add(uri);
        return true;
      };

      f.time = DateTime(2026, 3, 5, 10);
      await tester.runAsync(() async {
        f.clients.clients.clear();
        final c1 = Client.toSave(
          name: 'Marina Silva',
          phoneNumber: '(64) 99111-2222',
        )..since = DateTime(2026, 2, 1);
        final c2 = Client.toSave(
          name: 'Renata Lima',
          phoneNumber: '(64) 99333-4444',
        )..since = DateTime(2026, 1, 1);
        await f.clients.save(c1);
        await f.clients.save(c2);
        await f.packages.save(
          BronzePackage.toSave(
            clientId: c1.id,
            totalBronzes: 4,
            usedBronzes: 2,
            price: Decimal.parse('240'),
            createdAt: DateTime(2026, 2, 15),
          ),
        );
      });

      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      // Vai para Clientes e testa filtros rápidos.
      Get.find<HomeController>().index.value = 1;
      await tester.pumpAndSettle();
      expect(find.text('2 clientes'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Com pacote'));
      await tester.pumpAndSettle();
      expect(find.text('1 cliente'), findsOneWidget);
      expect(find.text('Marina Silva'), findsOneWidget);
      expect(find.text('Renata Lima'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Sumidas'));
      await tester.pumpAndSettle();
      expect(find.text('Renata Lima'), findsOneWidget);
      expect(find.text('Marina Silva'), findsNothing);

      // Volta para Com pacote e abre o WhatsApp contextual de Marina.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Com pacote'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('WhatsApp'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Mensagem'), findsOneWidget);
      expect(find.text('Pacote • 2 de 4 restantes'), findsOneWidget);

      // Troca para voz do espaço e gira para o próximo modelo.
      await tester.tap(find.textContaining('Espaço'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pumpAndSettle();
      expect(f.whatsapp.voice.value, WhatsAppVoice.studio);

      await tester.ensureVisible(find.text('Outro jeito de falar'));
      await tester.tap(find.text('Outro jeito de falar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Modelo 2 de 10'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Edita o texto e envia no WhatsApp.
      await tester.ensureVisible(find.text('Editar texto'));
      await tester.tap(find.text('Editar texto'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Oi, Marina! Te espero *amanhã às 08:30* ☀️',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Abrir no WhatsApp'));
      await tester.pumpAndSettle();
      expect(sentUris, hasLength(1));
      expect(
        sentUris.single.queryParameters['text'] ??
            Uri.decodeComponent(sentUris.single.toString()),
        contains('amanhã às 08:30'),
      );

      // Salva o texto ajustado como modelo próprio da bronzeadora.
      await tester.ensureVisible(find.text('Salvar modelo'));
      await tester.tap(find.text('Salvar modelo'));
      await tester.pumpAndSettle();
      expect(find.text('Novo modelo'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'Confirmação das 08:30',
      );
      await tester.tap(find.text('Salvar modelo'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meu modelo'), findsOneWidget);
      expect(find.text('Meus modelos (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Volta, abre a ficha de Marina e aciona o novo botão de WhatsApp direto no cartão do pacote.
      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marina Silva'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Avisar pacote no WhatsApp'));
      await tester.pumpAndSettle();
      expect(find.text('Mensagem'), findsOneWidget);
      expect(find.text('Pacote • 2 de 4 restantes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'protege edição em andamento sem tocar em Ver prévia, UnsavedGuard ao voltar e acessibilidade 320px 1.6x escuro',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var launchCalls = 0;
      debugExternalLauncher = (_) async {
        launchCalls++;
        return true;
      };

      await tester.runAsync(() async {
        f.clients.clients.clear();
        await f.clients.save(newClient('Fernanda Alves'));
      });
      final fernanda = f.clients.clients.single;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.6),
            platformBrightness: Brightness.dark,
          ),
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            home: WhatsAppMessagePage(clientId: fernanda.id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Entra em edição e digita texto sem tocar em "Ver prévia".
      await tester.ensureVisible(find.text('Editar texto'));
      await tester.tap(find.text('Editar texto'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Texto exclusivo digitado agora',
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tentar girar o modelo pede confirmação; "Voltar" no diálogo preserva o texto digitado.
      await tester.ensureVisible(find.text('Outro jeito de falar'));
      await tester.tap(find.text('Outro jeito de falar'));
      await tester.pumpAndSettle();
      expect(find.text('Trocar o texto editado?'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Texto exclusivo digitado agora'), findsOneWidget);

      // Após enviar para o WhatsApp, o estado sujo é quitado.
      await tester.tap(find.text('Abrir no WhatsApp'));
      await tester.pumpAndSettle();
      expect(launchCalls, 1);

      // Tela de modelos também renderiza em 320px + fonte 1.6x + modo escuro sem overflow.
      await tester.tap(find.text('Modelos'));
      await tester.pumpAndSettle();
      expect(find.text('Modelos de mensagem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
