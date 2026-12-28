import 'dart:convert';
import 'dart:io';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/marketing/weather_forecast.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/theme.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_editor_page.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_scenes.dart';
import 'package:agendador_bronzeamento/views/marketing/ads_page.dart';
import 'package:agendador_bronzeamento/views/settings/screens/database/database.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'support.dart';

/// Fontes reais do app: a fonte padrão dos testes é bem mais larga e acusaria
/// cortes que não existem no celular.
Future<void> loadFonts() async {
  Future<void> load(String family, Iterable<File> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await load('DancingScript', [File('assets/dancing_script.ttf')]);
  await load('EditorialSerif', [
    File('assets/fonts/caladea_regular.ttf'),
    File('assets/fonts/caladea_bold.ttf'),
    File('assets/fonts/caladea_italic.ttf'),
  ]);
  final root = Platform.environment['FLUTTER_ROOT'];
  final fonts = Directory('$root/bin/cache/artifacts/material_fonts');
  await load(
    'Roboto',
    fonts.listSync().whereType<File>().where(
      (f) => RegExp(
        r'roboto-(regular|medium|bold|black)\.ttf$',
        caseSensitive: false,
      ).hasMatch(f.path),
    ),
  );
}

void main() {
  setupSqlite();
  late Fixture f;
  setUpAll(loadFonts);
  setUp(() async {
    f = Fixture();
    f.time = DateTime(2026, 12, 27, 18); // domingo
    await f.init();
    f.config.current.value = defaults(turns: 6);
    f.clients.clients.add(newClient('Ana Clara')..id = 1);
  });
  tearDown(() => f.dispose());

  void screen(WidgetTester tester, [Size size = const Size(390, 844)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  // Com maca ativa o relógio não para, então pumpAndSettle nunca terminaria.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Session session(int id, {int turn = 2, int? left = 0}) => Session(
    id: id,
    bed: id,
    clientId: id,
    seconds: 600,
    turns: 6,
    price: Decimal.parse('80'),
    startedAt: f.time,
    turn: turn,
    deadline: left == null ? null : f.time.toUtc().add(Duration(seconds: left)),
  );

  group('aviso do alarme', () {
    testWidgets('mostra as macas por cima de um cadastro sem perder o texto', (
      tester,
    ) async {
      screen(tester);
      f.timers.sessions.add(session(1));
      final home = Get.find<HomeController>();
      await tester.pumpWidget(const FabiBronze());
      home.index.value = 1;
      await settle(tester);
      await tester.tap(find.text('Ana Clara'));
      await settle(tester);
      await tester.tap(find.text('Editar'));
      await settle(tester);
      await tester.enterText(find.byType(TextFormField).first, 'Ana Clara S.');

      home.showBeds();
      await settle(tester);
      expect(find.text('Hora de virar').hitTestable(), findsOneWidget);

      // Tocar de novo no aviso não empilha outra tela igual.
      home.showBeds();
      await settle(tester);
      await tester.tap(find.byTooltip('Voltar'));
      await settle(tester);
      expect(find.byType(ClientDetails).hitTestable(), findsOneWidget);
      expect(find.text('Ana Clara S.'), findsOneWidget);
      expect(home.index.value, 1);

      f.timers.sessions.clear();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('cabe em tela estreita com fonte grande', (tester) async {
      screen(tester, const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      f.timers.sessions.add(session(1));
      final home = Get.find<HomeController>();
      await tester.pumpWidget(const FabiBronze());
      home.index.value = 1;
      await settle(tester);
      await tester.tap(find.text('Ana Clara'));
      await settle(tester);
      await tester.tap(find.text('Editar'));
      await settle(tester);
      home.showBeds();
      await settle(tester);
      expect(find.byTooltip('Buscar maca').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      f.timers.sessions.clear();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sem tela aberta por cima, só volta para a aba Macas', (
      tester,
    ) async {
      screen(tester);
      final home = Get.find<HomeController>();
      await tester.pumpWidget(const FabiBronze());
      home.index.value = 3;
      await settle(tester);
      home.showBeds();
      await settle(tester);
      expect(home.index.value, 0);
      expect(find.text('Nenhuma maca em uso').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Voltar'), findsNothing);
    });
  });

  group('lista das macas', () {
    testWidgets('separa quem precisa de você de quem está em andamento', (
      tester,
    ) async {
      screen(tester);
      for (final (i, name) in ['Bia', 'Carla', 'Dani'].indexed) {
        f.clients.clients.add(newClient(name)..id = i + 2);
      }
      await tester.pumpWidget(const FabiBronze());
      f.timers.sessions.assignAll([
        session(1),
        session(2, turn: 6),
        session(3, left: 300),
        session(4, left: null), // encerrada antes da hora
      ]);
      await tester.pump();
      expect(find.text('Precisam de você (3)'), findsOneWidget);
      expect(find.text('Em andamento (1)'), findsOneWidget);
      expect(find.text('Hora de virar', skipOffstage: false), findsNWidgets(2));
      expect(find.text('Salvar bronze', skipOffstage: false), findsOneWidget);
      // A aba avisa só do que depende de alguém.
      expect(
        find.descendant(of: find.byType(NavigationBar), matching: find.text('3')),
        findsOneWidget,
      );

      f.timers.sessions.assignAll([session(3, left: 300)]);
      await tester.pump();
      expect(find.textContaining('Precisam de você'), findsNothing);
      expect(find.text('Em andamento (1)'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);

      f.timers.sessions.clear();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('botões de tempo mostram um sinal só', (tester) async {
      screen(tester);
      f.timers.sessions.add(session(1, turn: 1, left: 600));
      await tester.pumpWidget(const FabiBronze());
      await settle(tester);
      await tester.tap(find.text('Ana Clara'));
      await settle(tester);
      for (final label in ['− 5m', '+ 5m']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<FilledButton>(),
        );
        expect(button, findsOneWidget);
        expect(
          find.descendant(of: button, matching: find.byType(Icon)),
          findsNothing,
          reason: 'O ícone repetiria o sinal de "$label"',
        );
      }
      f.timers.sessions.clear();
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('virada da semana nos anúncios', () {
    final monday = DateTime(2026, 12, 28, 8);

    Future<void> openGallery(WidgetTester tester) async {
      screen(tester);
      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const FabiBronze());
      await settle(tester);
      await tester.tap(find.text('Anúncios'));
      await settle(tester);
    }

    Future<void> resume(WidgetTester tester) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await settle(tester);
    }

    void expectNewWeek() {
      expect(find.text('Esta semana'), findsOneWidget);
      expect(find.text('28/12 a 03/01'), findsOneWidget);
      // A arte aberta passa a ser a do novo dia.
      expect(find.text('Hoje • Segunda-feira, 28/12'), findsOneWidget);
    }

    testWidgets('ao voltar para a aba Anúncios', (tester) async {
      await openGallery(tester);
      await tester.tap(find.text('Macas'));
      await settle(tester);
      f.time = monday;
      await resume(tester);
      await tester.tap(find.text('Anúncios').first);
      await settle(tester);
      expectNewWeek();
    });

    testWidgets('ao voltar para o app com os anúncios abertos', (tester) async {
      await openGallery(tester);
      f.time = monday;
      await resume(tester);
      expectNewWeek();
    });

    testWidgets('à meia-noite com a tela acesa', (tester) async {
      await openGallery(tester);
      f.time = DateTime(2026, 12, 28);
      await tester.pump(const Duration(hours: 6, seconds: 2));
      await settle(tester);
      expectNewWeek();
    });

    testWidgets('ao fechar as macas abertas pelo aviso', (tester) async {
      await openGallery(tester);
      await tester.tap(find.text('Editar arte'));
      await settle(tester);
      Get.find<HomeController>().showBeds();
      await settle(tester);
      f.time = monday;
      await resume(tester);
      await tester.tap(find.byTooltip('Voltar').hitTestable());
      await settle(tester);
      expect(find.text('Arte de Dom, 27/12'), findsOneWidget);
      await tester.tap(find.text('Pronto'));
      await settle(tester);
      expectNewWeek();
    });

    testWidgets('restaurar apaga só a semana que estava na tela', (
      tester,
    ) async {
      await openGallery(tester);
      await tester.runAsync(() async {
        await f.ads.markPublished(f.ads.days.first);
        await f.ads.shiftWeek(1);
        await f.ads.markPublished(f.ads.days.first);
        await f.ads.shiftWeek(-1);
      });
      await settle(tester);
      await tester.tap(find.byTooltip('Mais opções'));
      await settle(tester);
      await tester.tap(find.text('Restaurar sugestões da semana'));
      await settle(tester);
      f.time = monday; // a data vira com a confirmação aberta
      await resume(tester);
      await tester.tap(find.text('Restaurar'));
      await settle(tester);
      expectNewWeek();
      expect(f.ads.publishedCount, 1);
      await tester.runAsync(() => f.ads.shiftWeek(-1));
      expect(f.ads.publishedCount, 0);
    });

    testWidgets('não troca a semana que a pessoa escolheu', (tester) async {
      await openGallery(tester);
      await tester.tap(find.byTooltip('Semana anterior'));
      await settle(tester);
      f.time = monday;
      await resume(tester);
      expect(find.text('14/12 a 20/12'), findsOneWidget);
    });

    testWidgets('não troca a arte enquanto o editor está aberto', (
      tester,
    ) async {
      await openGallery(tester);
      await tester.tap(find.byKey(const ValueKey('dia_1')));
      await settle(tester);
      expect(find.text('Segunda-feira, 21/12'), findsOneWidget);
      await tester.tap(find.text('Editar arte'));
      await settle(tester);
      f.time = monday;
      await resume(tester);
      expect(find.byType(AdEditorPage), findsOneWidget);
      expect(find.text('Arte de Seg, 21/12'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await settle(tester);
      expectNewWeek();
    });
  });

  group('faixa de destaque', () {
    testWidgets('aparece inteira em todas as frases, estilos e formatos', (
      tester,
    ) async {
      screen(tester, const Size(360, 800));
      const longest = 'Últimas 2 vagas de hoje • Chame agora no WhatsApp!';
      expect(longest.length, 50); // limite do campo
      var checked = 0;
      final cut = <String>[], tiny = <String>[];
      final seen = <String>{};
      for (final day in AdCopyBank.generateWeek(DateTime(2026, 12, 21))) {
        final texts = {
          for (final c in AdCopyBank.copiesForWeekday(day.weekday)) c.highlight,
          for (final c in AdCopyBank.closedCopies(day.weekday)) c.highlight,
          longest,
        }.where(seen.add).toList();
        for (final text in texts) {
          for (final style in AdStyle.values) {
            for (final format in AdFormat.values) {
              checked++;
              await tester.pumpWidget(
                MaterialApp(
                  theme: bronzeTheme(Brightness.light),
                  home: Scaffold(
                    body: AdCanvas(
                      draft: day.copyWith(
                        style: style,
                        format: format,
                        highlight: text,
                      ),
                      brand: BrandProfile.defaults,
                    ),
                  ),
                ),
              );
              final where = '${style.dbValue} ${format.dbValue}: $text';
              // A chamada de ação da marca pode repetir o mesmo texto.
              final found = find.descendant(
                of: find.text(text),
                matching: find.byType(RichText),
              );
              expect(found, findsWidgets, reason: where);
              for (final element in found.evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                if (paragraph.didExceedMaxLines) cut.add(where);
                final scale = paragraph
                    .getTransformTo(null)
                    .getMaxScaleOnAxis();
                if (paragraph.text.style!.fontSize! * scale < 10) {
                  tiny.add(where);
                }
              }
            }
          }
        }
      }
      expect(checked, greaterThan(280));
      expect(cut, isEmpty);
      expect(tiny, isEmpty, reason: 'Texto pequeno demais para ler');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('todas as frases prontas saem inteiras e legíveis nas artes', (
    tester,
  ) async {
    screen(tester, const Size(3960, 1000));
    // Menor letra aceita, na medida de 360 px de largura da arte.
    const smallest = {'kicker': 10, 'headline': 18, 'subheadline': 14};
    final problems = <String>{};
    for (final day in AdCopyBank.generateWeek(DateTime(2026, 12, 21))) {
      for (final (closed, copies) in [
        (false, AdCopyBank.copiesForWeekday(day.weekday)),
        // Os avisos só mudam no nome do dia.
        if (day.weekday >= 5) (true, AdCopyBank.closedCopies(day.weekday)),
      ]) {
        for (final copy in copies) {
          final draft = day.copyWith(
            closed: closed,
            kicker: copy.kicker,
            headline: copy.headline,
            subheadline: copy.subheadline,
            highlight: copy.highlight,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: bronzeTheme(Brightness.light),
              home: Scaffold(
                body: Wrap(
                  children: [
                    for (final format in AdFormat.values)
                      for (final style in AdStyle.values)
                        SizedBox(
                          key: ValueKey((style, format)),
                          width: 360,
                          child: AdCanvas(
                            draft: draft.copyWith(style: style, format: format),
                            brand: BrandProfile.defaults,
                          ),
                        ),
                  ],
                ),
              ),
            ),
          );
          for (final format in AdFormat.values) {
            for (final style in AdStyle.values) {
              for (final MapEntry(key: field, value: text) in {
                'kicker': copy.kicker,
                'headline': copy.headline,
                // O formato quadrado não mostra o texto complementar.
                if (format == AdFormat.story) 'subheadline': copy.subheadline,
              }.entries) {
                final where = '$field ${style.name} ${format.name}: $text';
                final found = find.descendant(
                  of: find.descendant(
                    of: find.byKey(ValueKey((style, format))),
                    matching: find.text(text),
                  ),
                  matching: find.byType(RichText),
                );
                expect(found, findsOneWidget, reason: where);
                final paragraph =
                    tester.renderObject(found) as RenderParagraph;
                final size =
                    paragraph.text.style!.fontSize! *
                    paragraph.getTransformTo(null).getMaxScaleOnAxis();
                if (paragraph.didExceedMaxLines) problems.add('cortado $where');
                if (size < smallest[field]!) {
                  problems.add('${size.toStringAsFixed(1)} px $where');
                }
              }
            }
          }
        }
      }
    }
    expect(problems, isEmpty);
    expect(tester.takeException(), isNull);
  });

  group('revisão das artes', () {
    Future<void> show(WidgetTester tester, List<DayAdDraft> drafts) =>
        tester.pumpWidget(
          MaterialApp(
            theme: bronzeTheme(Brightness.light),
            home: Scaffold(
              body: Wrap(
                children: [
                  for (final draft in drafts)
                    SizedBox(
                      width: 360,
                      child: AdCanvas(
                        draft: draft,
                        brand: BrandProfile.defaults,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

    testWidgets('nenhuma palavra é partida ao meio', (tester) async {
      screen(tester, const Size(3960, 1000));
      final base = AdCopyBank.generateWeek(DateTime(2026, 12, 21)).last;
      final headlines = {
        'Bronzeamento é vida',
        'Superpromoção!!! Só hoje',
        'Bronzeamento personalizadíssimo hoje',
        for (var day = 1; day <= 7; day++) ...[
          for (final c in AdCopyBank.copiesForWeekday(day)) c.headline,
          for (final c in AdCopyBank.closedCopies(day)) c.headline,
        ],
      };
      final broken = <String>{};
      for (final headline in headlines) {
        await show(tester, [
          for (final format in AdFormat.values)
            for (final style in AdStyle.values)
              base.copyWith(style: style, format: format, headline: headline),
        ]);
        for (final element
            in find
                .descendant(
                  of: find.text(headline),
                  matching: find.byType(RichText),
                )
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          for (final word in RegExp(
            r'[^\s-]+',
          ).allMatches(headline)) {
            final boxes = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: word.start, extentOffset: word.end),
            );
            if (boxes.map((b) => b.top.round()).toSet().length > 1) {
              broken.add('${word[0]} em "$headline"');
            }
          }
        }
      }
      expect(broken, isEmpty);
    });

    testWidgets('serviços do Black & Gold ficam ao lado das estrelas', (
      tester,
    ) async {
      screen(tester, const Size(360, 800));
      await show(tester, [
        AdCopyBank.generateWeek(
          DateTime(2026, 12, 21),
        ).last.copyWith(style: AdStyle.blackGold, showExtraServices: true),
      ]);
      final stars = find.byIcon(Icons.star_rounded);
      final services = BrandProfile.defaults.serviceList;
      expect(stars, findsNWidgets(services.length));
      for (final (i, service) in services.indexed) {
        final gap =
            tester.getRect(find.text(service)).left -
            tester.getRect(stars.at(i)).right;
        expect(gap, closeTo(8, 1), reason: service);
      }
    });

    testWidgets('quebras digitadas a mais não encolhem nem cortam o texto', (
      tester,
    ) async {
      screen(tester, const Size(3960, 1000));
      final base = AdCopyBank.generateWeek(DateTime(2026, 12, 21)).last;
      await show(tester, [
        for (final style in AdStyle.values)
          base.copyWith(style: style, subheadline: 'Um\nDois\nTrês\nQuatro\nCinco'),
      ]);
      final found = find.descendant(
        of: find.text('Um Dois Três Quatro Cinco'),
        matching: find.byType(RichText),
      );
      expect(found, findsNWidgets(AdStyle.values.length));
      for (final element in found.evaluate()) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.text.style!.fontSize, greaterThanOrEqualTo(14));
      }
    });

    test('fechar ou reabrir deixa o dia por publicar', () async {
      await f.ads.init();
      for (final closed in [true, false]) {
        await f.ads.markPublished(f.ads.days[2]);
        await f.ads.setClosed(f.ads.days[2], closed: !closed);
        await f.ads.markPublished(f.ads.days[2]);
        await f.ads.setClosed(f.ads.days[2], closed: closed);
        expect(f.ads.days[2].closed, closed);
        expect(f.ads.days[2].published, isFalse);
      }
    });

    test('fechar um dia aponta as artes que ainda convidam para ele', () async {
      final ads = AdController(clock: () => DateTime(2026, 12, 21, 10));
      await ads.init();
      Future<void> write(int weekday, String highlight) => ads.updateDraft(
        ads.days[weekday - 1].copyWith(
          kicker: '',
          headline: 'Bronze natural',
          subheadline: '',
          highlight: highlight,
        ),
      );
      Future<List<int>> mentioning(DateTime day) async => [
        for (final d in await ads.artsMentioning(day)) d.weekday,
      ];
      await write(1, 'Vagas para quarta');
      await write(2, 'Atendimento amanhã');
      await write(3, 'Vagas para quarta');
      await write(7, 'Horários abertos para segunda');
      final wednesday = DateTime(2026, 12, 23);
      expect(await mentioning(wednesday), [1, 2]);
      // "Amanhã", dito na terça, não é quinta.
      expect(await mentioning(DateTime(2026, 12, 24)), isNot(contains(2)));
      // Domingo já fica na semana anterior à da segunda-feira.
      expect(await mentioning(DateTime(2026, 12, 28)), [7]);
      await ads.markPublished(ads.days[0]);
      await ads.setClosed(ads.days[1], closed: true);
      expect(await mentioning(wednesday), isEmpty);
      // Dias que já passaram não importam mais.
      expect(await mentioning(DateTime(2026, 12, 21)), isEmpty);
    });

    test('salvar os textos não desfaz a previsão que chegou depois', () async {
      await f.ads.init();
      final stale = f.ads.days[2];
      final mood = stale.weather == WeatherMood.hotDay
          ? WeatherMood.sunny
          : WeatherMood.hotDay;
      await f.ads.chooseWeather(stale, mood);
      await f.ads.setTexts(
        stale,
        const AdCopyTemplate(
          kicker: '',
          headline: 'Só hoje!',
          subheadline: '',
          highlight: '',
        ),
      );
      expect(f.ads.days[2].headline, 'Só hoje!');
      expect(f.ads.days[2].weather, mood);
    });

    testWidgets('fechar pela tela avisa sobre a arte da véspera', (
      tester,
    ) async {
      screen(tester);
      final now = f.ads.clock();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      await tester.runAsync(() async {
        await f.ads.init();
        final today = f.ads.days[now.weekday - 1];
        await f.ads.updateDraft(
          today.copyWith(highlight: 'Atendimento amanhã'),
        );
        await f.ads.loadWeek(tomorrow);
      });
      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                page = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => setDayClosed(
          page,
          f.ads.days[tomorrow.weekday - 1],
          closed: true,
        ),
      );
      await tester.pump();
      expect(find.textContaining('pode convidar para este dia'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('rolar a tela não redesenha os cenários', (tester) async {
      screen(tester);
      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await settle(tester);
      final scenes = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is AdScenePainter,
      );
      expect(scenes, findsWidgets);
      for (final element in scenes.evaluate()) {
        expect(
          element.findAncestorWidgetOfExactType<RepaintBoundary>()?.child,
          same(element.widget),
        );
      }
    });

    test('fechar ou trocar a frase não desfaz mudanças mais novas', () async {
      await f.ads.init();
      for (final change in [
        (DayAdDraft d) => f.ads.setClosed(d, closed: true),
        f.ads.cycleCopy,
      ]) {
        final stale = f.ads.days[2];
        final mood = stale.weather == WeatherMood.hotDay
            ? WeatherMood.sunny
            : WeatherMood.hotDay;
        await f.ads.chooseWeather(stale, mood);
        await change(stale);
        expect(f.ads.days[2].weather, mood);
        expect(f.ads.days[2].weatherChosen, isTrue);
      }
    });
  });

  group('domingo', () {
    test('a maioria das frases trata o dia como aberto', () {
      final copies = AdCopyBank.copiesForWeekday(7);
      final resting = copies.where(
        (c) => RegExp('descans|segunda', caseSensitive: false).hasMatch(
          '${c.kicker} ${c.headline} ${c.subheadline} ${c.highlight}',
        ),
      );
      expect(copies.length, 8);
      expect(resting.length, 2);
    });

    test('troca a frase antiga que ficou salva e respeita o resto', () async {
      const old = (
        kicker: 'DOMINGO • AGENDA DA SEMANA',
        headline: 'Já garantiu seu bronze para esta semana?',
        subheadline:
            'Agenda aberta de segunda a sábado. Escolha seu melhor dia e horário!',
        highlight: 'Atendimento amanhã',
      );
      Future<DayAdDraft> reload({
        String? highlight,
        bool published = false,
      }) async {
        await f.db.saveWeeklyAd(
          f.ads.days.last.copyWith(
            style: AdStyle.solar,
            weather: WeatherMood.hotDay,
            weatherChosen: true,
            kicker: old.kicker,
            headline: old.headline,
            subheadline: old.subheadline,
            highlight: highlight ?? old.highlight,
            published: published,
          ),
        );
        await f.ads.loadWeek(f.ads.weekStart.value);
        return f.ads.days.last;
      }

      await f.ads.init();
      final suggested = f.ads.days.last;
      final refreshed = await reload();
      expect(refreshed.headline, suggested.headline);
      expect(refreshed.highlight, suggested.highlight);
      expect(refreshed.copyIndex, suggested.copyIndex);
      expect(refreshed.style, AdStyle.solar);
      expect(refreshed.weather, WeatherMood.hotDay);
      expect(AdCopyBank.hasCustomText(refreshed), isFalse);

      // Já publicada, ou com algo digitado, continua como está.
      expect((await reload(published: true)).headline, old.headline);
      final edited = await reload(highlight: 'Só 2 vagas!');
      expect(edited.headline, old.headline);
      expect(AdCopyBank.hasCustomText(edited), isTrue);
    });
  });

  group('dia fechado', () {
    test('todos os avisos dizem que não abre e cabem nos campos', () {
      for (var weekday = 1; weekday <= 7; weekday++) {
        final name = AdCopyBank.weekdayName(weekday).toLowerCase();
        final copies = AdCopyBank.closedCopies(weekday);
        expect(copies.map((c) => c.headline).toSet(), hasLength(copies.length));
        for (final copy in copies) {
          // Só a frase principal aparece em todos os estilos e formatos.
          expect(copy.headline, matches(RegExp('não|fechado')));
          expect(
            copy.headline.toLowerCase(),
            contains('${weekday >= 6 ? 'neste' : 'nesta'} $name'),
          );
          expect(copy.kicker.length, lessThanOrEqualTo(40));
          expect(copy.headline.length, lessThanOrEqualTo(80));
          expect(copy.subheadline.length, lessThanOrEqualTo(140));
          expect(copy.highlight.length, lessThanOrEqualTo(50));
        }
        expect(AdCopyBank.closedCopyFor(weekday).kicker, isNot('FERIADO'));
      }
    });

    test('fica salvo, vai no backup e reabre com a frase de antes', () async {
      await f.config.save(defaults());
      await f.ads.init();
      await f.ads.chooseWeather(f.ads.days[1], WeatherMood.hotDay);
      final before = f.ads.days[1];
      await f.ads.setClosed(before, closed: true);
      await f.ads.cycleCopy(f.ads.days[1]);
      final closed = f.ads.days[1];
      expect(closed.headline, isNot(before.headline));
      expect(AdCopyBank.hasCustomText(closed), isFalse);

      final caption = AdCopyBank.buildCaption(closed, BrandProfile.defaults);
      expect(caption, contains('📅 Fechado — Terça-feira'));
      expect(caption, isNot(contains(WeatherMood.hotDay.badgeText)));

      final backup = p.join(f.dir.path, 'fechado.db');
      await f.db.exportTo(backup);
      await f.ads.resetCurrentWeek();
      expect(f.ads.days[1].closed, isFalse);
      await f.db.importFrom(backup);
      await f.ads.init();
      final restored = f.ads.days[1];
      expect(restored.closed, isTrue);
      expect(restored.headline, closed.headline);
      expect(restored.weather, WeatherMood.hotDay);
      expect(restored.weatherChosen, isTrue);
      expect(f.ads.days.where((d) => d.closed), hasLength(1));

      await f.ads.setClosed(restored, closed: false);
      expect(f.ads.days[1].headline, before.headline);
      expect(f.ads.days[1].closed, isFalse);
      expect(f.ads.days[1].weatherChosen, isTrue);
    });

    testWidgets('marca pela tela, com confirmação só para texto digitado', (
      tester,
    ) async {
      screen(tester);
      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await settle(tester);
      DayAdDraft today() => f.ads.days.firstWhere(
        (d) => d.weekday == f.ads.clock().weekday,
      );
      final original = today().headline;

      await tester.tap(find.text('Marcar fechado'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(today().closed, isTrue);
      expect(find.textContaining('• FECHADO'), findsWidgets);

      await tester.runAsync(
        () => f.ads.updateDraft(today().copyWith(headline: 'Volto dia 2!')),
      );
      await tester.pump();
      await tester.tap(find.text('Editar arte'));
      await settle(tester);
      await tester.ensureVisible(find.byType(Switch));
      await settle(tester);
      await tester.tap(find.byType(Switch));
      await settle(tester);
      await tester.tap(find.text('Voltar'));
      await settle(tester);
      expect(today().headline, 'Volto dia 2!');
      expect(today().closed, isTrue);
      await tester.tap(find.byType(Switch));
      await settle(tester);
      await tester.tap(find.text('Trocar'));
      await settle(tester);
      expect(today().closed, isFalse);
      expect(today().headline, original);
      expect(tester.takeException(), isNull);
    });
  });

  group('Nova frase', () {
    Future<void> openEditor(WidgetTester tester) async {
      screen(tester);
      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(
        const MaterialApp(home: AdEditorPage(initialWeekday: 7)),
      );
      await settle(tester);
    }

    testWidgets('só troca o texto digitado depois de confirmar', (
      tester,
    ) async {
      await openEditor(tester);
      await tester.runAsync(
        () => f.ads.updateDraft(f.ads.days.last.copyWith(headline: 'Só hoje!')),
      );
      await tester.pump();
      await tester.tap(find.text('Nova frase'));
      await settle(tester);
      expect(f.ads.days.last.headline, 'Só hoje!');
      await tester.tap(find.text('Voltar'));
      await settle(tester);
      expect(f.ads.days.last.headline, 'Só hoje!');

      await tester.tap(find.text('Nova frase'));
      await settle(tester);
      await tester.tap(find.text('Trocar'));
      await settle(tester);
      expect(f.ads.days.last.headline, isNot('Só hoje!'));
    });

    testWidgets('troca na hora quando o texto é uma sugestão', (tester) async {
      await openEditor(tester);
      for (var i = 0; i < 3; i++) {
        final before = f.ads.days.last.headline;
        await tester.tap(find.text('Nova frase'));
        await settle(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(f.ads.days.last.headline, isNot(before));
      }
    });
  });

  group('formulários em tela cheia', () {
    // O texto inteiro cabe na largura ou quebra linha, sem reticências.
    void expectWhole(WidgetTester tester, Finder finder) {
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: finder, matching: find.byType(RichText)),
      );
      final line = text.getMaxIntrinsicHeight(double.infinity);
      expect(
        text.size.height > line + 1 ||
            text.getMaxIntrinsicWidth(double.infinity) <= text.size.width + 1,
        isTrue,
        reason: text.text.toPlainText(),
      );
    }

    Future<void> openPackage(WidgetTester tester) async {
      await tester.pumpWidget(const FabiBronze());
      Get.find<HomeController>().index.value = 1;
      await settle(tester);
      await tester.tap(find.text('Ana Clara'));
      await settle(tester);
      await tester.ensureVisible(find.text('Novo pacote'));
      await tester.pump();
      await tester.tap(find.text('Novo pacote'));
      await settle(tester);
    }

    testWidgets('a virada escolhida continua legível em tela estreita', (
      tester,
    ) async {
      screen(tester, const Size(320, 640));
      f.timers.sessions.add(session(1, turn: 3));
      await tester.pumpWidget(const FabiBronze());
      await settle(tester);
      await tester.ensureVisible(find.textContaining('Outro').first);
      await tester.pump();
      await tester.tap(find.textContaining('Outro').first);
      await settle(tester);
      final step = find
          .textContaining('Cadeira (sentada) • Lado esquerdo')
          .hitTestable();
      expect(step, findsOneWidget);
      // A altura na tela já conta o encolhimento.
      expect(tester.getRect(step).height, greaterThan(20));
      expect(
        tester.getRect(find.textContaining('Próxima virada').hitTestable())
            .height,
        greaterThan(20),
      );
      f.timers.sessions.clear();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('o valor por bronze aparece inteiro e depois de um erro', (
      tester,
    ) async {
      screen(tester, const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPackage(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '10');
      await tester.tap(find.text('Salvar pacote'));
      await settle(tester);
      expect(find.textContaining('Informe um valor'), findsOneWidget);
      await tester.enterText(fields.at(1), '1250,00');
      await settle(tester);
      final each = find.text('Equivale a R\$ 125,00 por bronze');
      expect(each, findsOneWidget);
      expectWhole(tester, each);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('horas, minutos e segundos vazios mostram o nome inteiro', (
      tester,
    ) async {
      screen(tester, const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final parts = [for (var i = 0; i < 3; i++) TextEditingController()];
      await tester.pumpWidget(
        MaterialApp(
          theme: bronzeTheme(Brightness.light),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: TimeFields(parts: parts),
            ),
          ),
        ),
      );
      for (final unit in ['Horas', 'Min', 'Seg']) {
        expectWhole(tester, find.text(unit));
      }
    });

    testWidgets('a maca encerrada por fora não deixa a folha para trás', (
      tester,
    ) async {
      screen(tester);
      f.timers.sessions.add(session(1, left: 500));
      await tester.pumpWidget(const FabiBronze());
      await settle(tester);
      await tester.tap(find.text('Ana Clara'));
      await settle(tester);
      await tester.tap(find.text('Outro tempo'));
      await settle(tester);
      f.timers.sessions.clear();
      await settle(tester);
      expect(find.byType(FormPage), findsOneWidget);
      await tester.tap(find.text('Aplicar'));
      await settle(tester);
      expect(find.byType(FormPage), findsNothing);
      expect(find.text('Nenhuma maca em uso').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('avisos de exclusão', () {
    testWidgets('excluir cliente cita pacotes e receita', (tester) async {
      screen(tester);
      await tester.pumpWidget(
        MaterialApp(home: ClientDetails(client: f.clients.clients.single)),
      );
      await settle(tester);
      await tester.tap(find.byTooltip('Excluir cliente'));
      await settle(tester);
      final dialog = find.byType(AlertDialog);
      for (final word in ['bronzes', 'pacotes', 'receita']) {
        expect(
          find.descendant(of: dialog, matching: find.textContaining(word)),
          findsOneWidget,
          reason: word,
        );
      }
    });

    testWidgets('limpar o ano cita os pacotes concluídos', (tester) async {
      screen(tester);
      f.history.bronzes.add(
        Bronze.toSave(
          clientId: 1,
          turnArounds: 6,
          totalSecs: 6000,
          price: Decimal.parse('80'),
          timestamp: DateTime(2025, 3, 1),
        ),
      );
      await tester.pumpWidget(const MaterialApp(home: Database()));
      await settle(tester);
      await tester.tap(find.text('Limpar bronzes de 2025'));
      await settle(tester);
      expect(
        find.textContaining('pacotes iniciados e concluídos em 2025'),
        findsOneWidget,
      );
      await tester.tap(find.text('Voltar'));
      await settle(tester);
    });

    testWidgets('restaurar a semana cita fotos e publicados', (tester) async {
      screen(tester);
      await tester.runAsync(() => f.ads.init());
      await tester.pumpWidget(const MaterialApp(home: AdsPage()));
      await settle(tester);
      await tester.tap(find.byTooltip('Mais opções'));
      await settle(tester);
      await tester.tap(find.text('Restaurar sugestões da semana'));
      await settle(tester);
      expect(
        find.textContaining('fotos escolhidas e as marcas de publicado'),
        findsOneWidget,
      );
    });
  });

  group('previsão do tempo', () {
    late List<Uri> requests;
    late AdController ads;
    var places = <Map<String, Object?>>[];

    Future<String> answer(Uri uri) async {
      requests.add(uri);
      if (uri.host.startsWith('geocoding')) {
        return jsonEncode(places.isEmpty ? {} : {'results': places});
      }
      return jsonEncode({
        'daily': {
          'time': [for (var d = 21; d <= 27; d++) '2026-12-$d'],
          'weather_code': List.filled(7, 0),
          'temperature_2m_max': List.filled(7, 36),
        },
      });
    }

    AdController create() => AdController(
      clock: () => f.time,
      weatherService: WeatherForecastService(fetchBody: answer),
    );

    setUp(() async {
      requests = [];
      places = [];
      ads = create();
      await ads.init();
    });

    Future<void> city(String name) =>
        ads.saveBrand(ads.brand.value.copyWith(city: name));

    Map<String, Object?> place(
      String name,
      String state,
      double latitude, {
      String code = 'PPL',
    }) => {
      'name': name,
      'admin1': state,
      'latitude': latitude,
      'longitude': -48.5,
      'feature_code': code,
    };

    testWidgets('mantém o clima escolhido à mão, até a pessoa soltar', (
      tester,
    ) async {
      screen(tester, const Size(390, 1800));
      await Get.delete<AdController>();
      Get.put(ads);
      await tester.pumpWidget(
        const MaterialApp(home: AdEditorPage(initialWeekday: 3)),
      );
      await settle(tester);
      await tester.tap(find.text('Estilo'));
      await settle(tester);
      await tester.tap(find.text('Clima'));
      await settle(tester);
      final chip = find.widgetWithText(
        ChoiceChip,
        WeatherMood.partlyCloudy.label,
      );
      await tester.tap(chip);
      await settle(tester);

      await tester.runAsync(() => ads.syncWeatherForecast());
      await settle(tester);
      expect(ads.days[2].weather, WeatherMood.partlyCloudy);
      expect(ads.days[2].temperatureC, 36);
      expect(ads.days[1].weather, WeatherMood.strongSun);
      expect(ads.weatherStatus.value, contains('1 dia manteve'));

      // A escolha continua valendo depois de fechar e abrir o app.
      final reopened = create();
      await tester.runAsync(() async {
        await reopened.init();
        await reopened.syncWeatherForecast();
      });
      expect(reopened.days[2].weather, WeatherMood.partlyCloudy);

      // Tocar de novo devolve o dia à previsão.
      await tester.tap(chip);
      await settle(tester);
      expect(ads.days[2].weather, WeatherMood.strongSun);
    });

    test('o backup preserva o clima escolhido à mão', () async {
      await f.config.save(defaults(turns: 6));
      await ads.chooseWeather(ads.days[2], WeatherMood.hotDay);
      final file = '${f.dir.path}/copia.db';
      await f.db.exportTo(file);
      await ads.resetCurrentWeek();
      expect(ads.days[2].weatherChosen, isFalse);
      await f.db.importFrom(file);
      await ads.init();
      expect(ads.days[2].weather, WeatherMood.hotDay);
      expect(ads.days[2].weatherChosen, isTrue);
    });

    test('Piracanjuba continua sem consulta extra', () async {
      expect(await ads.syncWeatherForecast(), isTrue);
      expect(requests.single.host, 'api.open-meteo.com');
      expect(requests.single.queryParameters['latitude'], '-17.3039');
      expect(ads.weatherStatus.value, contains('Piracanjuba - GO'));
    });

    test('usa a cidade dos dados da marca e respeita o estado', () async {
      places = [
        place('Uberlândia', 'Piauí', -7.2299),
        place('Aeroporto de Uberlândia', 'Minas Gerais', -1, code: 'AIRP'),
        place('Uberlândia', 'Minas Gerais', -18.9186),
      ];
      for (final name in [
        'Uberlândia - MG',
        'uberlandia/mg',
        'Uberlândia, Minas Gerais',
      ]) {
        requests.clear();
        await city(name);
        expect(await ads.syncWeatherForecast(), isTrue, reason: name);
        expect(requests.first.queryParameters['name'], isNot(contains('MG')));
        expect(requests.last.queryParameters['latitude'], '-18.9186');
        expect(ads.weatherStatus.value, contains(name));
      }
    });

    test('entende as formas comuns de escrever cidade e estado', () async {
      for (final (typed, name, state) in [
        ('Ji-Paraná', 'Ji-Paraná', 'Rondônia'),
        ('Ji-Paraná-RO', 'Ji-Paraná', 'Rondônia'),
        ('Belo Horizonte MG', 'Belo Horizonte', 'Minas Gerais'),
        ('Rio de Janeiro (RJ)', 'Rio de Janeiro', 'Rio de Janeiro'),
        ('São Paulo', 'São Paulo', 'São Paulo'),
        ('Porto Alegre – Rio Grande do Sul', 'Porto Alegre', 'Rio Grande do Sul'),
      ]) {
        requests.clear();
        places = [place(name, 'Outro', -1), place(name, state, -10.5)];
        // Sem estado, vale a primeira cidade com o nome; com estado, a certa.
        final expected = typed == name ? '-1.0000' : '-10.5000';
        await city(typed);
        expect(await ads.syncWeatherForecast(), isTrue, reason: typed);
        expect(requests.first.queryParameters['name'], name);
        expect(requests.last.queryParameters['latitude'], expected);
      }
    });

    test('cidade em branco ou com mais texto continua em Piracanjuba', () async {
      for (final typed in [
        '',
        'Piracanjuba',
        'Centro, Piracanjuba - GO',
        'Piracanjuba - GO, Brasil',
        'Piracanjuba e região',
      ]) {
        requests.clear();
        await city(typed);
        expect(await ads.syncWeatherForecast(), isTrue, reason: '"$typed"');
        expect(requests.single.queryParameters['latitude'], '-17.3039');
        expect(ads.weatherStatus.value, contains('Piracanjuba'));
      }
    });

    test('ignora diferença de hífen e apóstrofo no nome', () async {
      places = [place('Santa Bárbara d’Oeste', 'São Paulo', -22.7536)];
      await city("Santa Barbara d'Oeste - SP");
      expect(await ads.syncWeatherForecast(), isTrue);
      expect(requests.last.queryParameters['latitude'], '-22.7536');
    });

    test('importar backup de outra cidade descarta a previsão antiga', () async {
      await f.config.save(defaults(turns: 6));
      await city('Goiânia - GO');
      final file = '${f.dir.path}/outra_cidade.db';
      await f.db.exportTo(file);
      await city('Piracanjuba - GO');
      await ads.syncWeatherForecast();
      expect(ads.days.first.temperatureC, 36);
      await f.db.importFrom(file);
      await ads.init();
      expect(ads.brand.value.city, 'Goiânia - GO');
      expect(ads.days.first.temperatureC, isNull);
    });

    test('cidade não encontrada avisa e não usa outra no lugar', () async {
      await city('Cidade Inexistente');
      final before = ads.days.map((d) => d.weather).toList();
      expect(await ads.syncWeatherForecast(), isFalse);
      expect(requests.single.host, startsWith('geocoding'));
      expect(ads.weatherStatus.value, contains('Cidade Inexistente'));
      expect(ads.days.map((d) => d.weather).toList(), before);
    });

    test('trocar de cidade descarta a temperatura da anterior', () async {
      await ads.syncWeatherForecast();
      expect(ads.days.first.temperatureC, 36);
      await city('Goiânia - GO');
      expect(ads.days.first.temperatureC, isNull);
    });
  });
}
