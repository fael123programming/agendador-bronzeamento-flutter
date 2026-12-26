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
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_editor_page.dart';
import 'package:agendador_bronzeamento/views/marketing/ads_page.dart';
import 'package:agendador_bronzeamento/views/settings/screens/database/database.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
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
      for (final day in AdCopyBank.generateWeek(DateTime(2026, 12, 21))) {
        final texts = {
          for (final c in AdCopyBank.copiesForWeekday(day.weekday)) c.highlight,
          longest,
        };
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
