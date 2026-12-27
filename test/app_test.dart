import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'support.dart';

void main() {
  setupSqlite();
  late Fixture f;
  setUp(() async {
    f = Fixture();
    await f.init();
    f.config.current.value = defaults(turns: 6);
    f.presets.presets.assignAll([
      const TurnPreset(id: 1, kind: TurnPresetKind.maca, seconds: 1500),
      const TurnPreset(id: 2, kind: TurnPresetKind.maca, seconds: 1200),
      const TurnPreset(id: 3, kind: TurnPresetKind.maca, seconds: 900),
      const TurnPreset(id: 4, kind: TurnPresetKind.cadeira, seconds: 720),
      const TurnPreset(id: 5, kind: TurnPresetKind.cadeira, seconds: 600),
    ]);
    f.clients.clients.add(newClient('Ana Clara')..id = 1);
  });
  tearDown(() => f.dispose());

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Ajustes').hitTestable());
    await tester.pumpAndSettle();
  }

  void screen(WidgetTester tester, Size size, {bool dark = false}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.binding.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    addTearDown(() {
      tester.view.reset();
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue();
    });
  }

  Session active({int turns = 2, int turn = 1, List<int>? turnDurations}) =>
      Session(
        id: 1,
        bed: 1,
        clientId: 1,
        seconds: turnDurations != null ? turnDurations[turn - 1] : 10,
        turns: turns,
        price: defaults().price,
        startedAt: f.time,
        turn: turn,
        deadline: f.time.add(
          Duration(
            seconds: turnDurations != null ? turnDurations[turn - 1] : 10,
          ),
        ),
        turnDurations: turnDurations,
      );

  testWidgets(
    'boas-vindas inicia com 6 viradas (Maca 20m / Cadeira 10m) e valida tempo zero',
    (tester) async {
      screen(tester, const Size(390, 844));
      f.config.current.value = null;
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Configurar meu estúdio'));
      await tester.pumpAndSettle();
      expect(find.text('Tempos e preço'), findsOneWidget);
      expect(find.text('20m · 20m · 10m · 10m · 20m · 20m'), findsOneWidget);
      expect(find.text('Maca e de bruços'), findsOneWidget);
      expect(find.text('Cadeira'), findsOneWidget);

      await tester.tap(find.byType(DropdownButtonFormField<int>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outro tempo (definir na hora)').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(1), '0');
      await tester.enterText(find.byType(TextFormField).last, '59,90');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Tempo zero'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), '15');
      await tester.pump();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      // 4 × 15 min (Maca) + 2 × 10 min (Cadeira) = 80 min = 01:20:00.
      expect(find.textContaining('01:20:00'), findsOneWidget);
    },
  );

  testWidgets(
    'nova maca permite definir tempos diferentes para Maca, Cadeira e virada individual',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() => f.clients.save(newClient('Beatriz')));
      f.config.current.value = Config(
        defaultHours: 0,
        defaultMins: 20,
        defaultSecs: 0,
        turnArounds: 6,
        price: Decimal.parse('80.00'),
        turnDurations: const [1200, 1200, 600, 600, 1200, 1200],
      );
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova maca'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Beatriz'));
      await tester.pumpAndSettle();

      // Os tempos vêm resumidos e só abrem quando alguém quer mudar.
      expect(find.text('6 viradas • 1h40'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<int>), findsNothing);
      await tester.tap(find.text('Ajustar'));
      await tester.pumpAndSettle();

      // Seleciona 15 min para Maca e 12 min para Cadeira.
      await tester.tap(find.byType(DropdownButtonFormField<int>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 min').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<int>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('12 min').last);
      await tester.pumpAndSettle();

      // Altera individualmente a 2ª virada para 25 min (nuvem/clima).
      await tester.ensureVisible(find.text('Mudar uma virada'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mudar uma virada'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('2 • Maca • Lado esquerdo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 • Maca • Lado esquerdo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '25 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();

      // Selecionar "Outro tempo" a partir de "Personalizado por virada" deve abrir H/M/S.
      await tester.ensureVisible(find.text('Personalizado por virada'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outro tempo (definir na hora)').last);
      await tester.pumpAndSettle();
      expect(find.text('Horas'), findsOneWidget);

      // Volta para 15 min e reaplica 25 min só na 2ª virada para iniciar a maca.
      await tester.tap(find.byType(DropdownButtonFormField<int>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 min').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('2 • Maca • Lado esquerdo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 • Maca • Lado esquerdo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '25 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();

      // 15 + 25 + 12 + 12 + 15 + 15 = 94 min = 1h34.
      expect(find.text('6 viradas • 1h34'), findsOneWidget);

      await tester.tap(find.text('Iniciar maca'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(f.timers.sessions, hasLength(1));
      expect(
        f.timers.sessions.single.turnDurations,
        [900, 1500, 720, 720, 900, 900],
      );

      await tester.runAsync(
        () => f.timers.stop(f.timers.sessions.single, discard: true),
      );
      await tester.pump();
    },
  );

  testWidgets(
    'seleção de cliente e erro de permissão mantêm o formulário aberto',
    (tester) async {
      screen(tester, const Size(390, 844));
      f.alerts.denied = true;
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova maca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana Clara'));
      await tester.pumpAndSettle();
      expect(find.text('Escolher cliente'), findsNothing);
      await tester.tap(find.text('Iniciar maca'));
      await tester.pumpAndSettle();
      expect(find.byType(BedDetails), findsOneWidget);
      expect(find.text('Sem permissão'), findsOneWidget);
      expect(f.timers.sessions, isEmpty);
    },
  );

  testWidgets(
    'cartão sincroniza, ajusta tempo da próxima virada ao vivo e acompanha as 6 viradas',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() async {
        await f.clients.save(newClient('Carla'));
        await f.timers.start(
          f.clients.clients.last.id,
          defaults(
            turns: 6,
            seconds: 900,
            turnDurations: const [900, 900, 600, 600, 1200, 1200],
          ),
        );
      });
      await tester.pumpWidget(const FabiBronze());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Em andamento (1)'), findsOneWidget);
      expect(find.text('Maca • Lado direito'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      await tester.tap(find.text('Carla'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Maca • Lado direito • 15 min'), findsOneWidget);
      expect(find.text('Maca'), findsOneWidget);
      expect(find.text('Cadeira'), findsOneWidget);
      expect(find.text('De bruços'), findsOneWidget);

      await tester.tap(find.text('Encerrar virada agora'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      f.time = f.time.add(const Duration(seconds: 900));
      f.timers.now.value = f.time;
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      // A folha aberta acompanha a virada que venceu; ao fechar, fica o cartão.
      expect(find.text('Próxima virada • 15m'), findsNWidgets(2));
      Get.find<HomeController>().navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Precisam de você (1)'), findsOneWidget);

      // Virada 1 concluída: controles rápidos de tempo da 2ª virada aparecem.
      expect(find.text('Próxima: Maca • Lado esquerdo'), findsOneWidget);
      expect(find.text('Próxima virada • 15m'), findsOneWidget);

      // Toca no chip 25m (entrou nuvem!) e confirma atualização imediata.
      await tester.tap(find.widgetWithText(ChoiceChip, '25m'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.text('Próxima virada • 25m'), findsOneWidget);
      expect(f.timers.sessions.single.nextTurnSeconds, 1500);

      // Avança para a virada 2 com os 25 min atualizados e conclui a virada.
      await tester.runAsync(() => f.timers.advance(f.timers.sessions.single));
      await tester.pump();
      expect(f.timers.sessions.single.turn, 2);
      expect(f.timers.sessions.single.seconds, 1500);
      f.time = f.time.add(const Duration(seconds: 1500));
      f.timers.now.value = f.time;
      await tester.pump();
      expect(
        find.text('Próxima: Cadeira (sentada) • Lado direito'),
        findsOneWidget,
      );
      expect(find.text('Próxima virada • 10m'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '12m'), findsOneWidget);

      // Virada 6 concluída -> Salvar bronze.
      final turn2 = f.timers.sessions.single;
      f.timers.sessions[0] = turn2.withTurn(6, null);
      await tester.pump();
      expect(find.text('Todas as viradas concluídas'), findsOneWidget);
      expect(find.text('Salvar bronze'), findsOneWidget);

      f.timers.sessions[0] = turn2;
      await tester.runAsync(
        () => f.timers.stop(f.timers.sessions.single, discard: true),
      );
    },
  );

  testWidgets(
    'folha da maca altera virada em andamento e viradas futuras',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() async {
        await f.clients.save(newClient('Daniela'));
        await f.timers.start(
          f.clients.clients.last.id,
          defaults(
            turns: 6,
            seconds: 900,
            turnDurations: const [900, 900, 600, 600, 1200, 1200],
          ),
        );
      });
      await tester.pumpWidget(const FabiBronze());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Daniela'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Maca 1 • Virada 1 de 6').hitTestable(), findsOneWidget);

      Future<void> flushDb() async {
        for (var i = 0; i < 6; i++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
        }
        await tester.pump();
      }

      // Estende a virada atual em +5m (900s -> 1200s).
      await tester.tap(find.text('+ 5m'));
      await flushDb();
      expect(f.timers.sessions.single.seconds, 1200);
      expect(f.timers.sessions.single.remaining(f.time), 1200);

      // Altera a 3ª virada (Cadeira) para 12 min pela lista da folha.
      await tester.ensureVisible(
        find.text('3 • Cadeira (sentada) • Lado direito'),
      );
      await tester.pump();
      await tester.tap(find.text('3 • Cadeira (sentada) • Lado direito'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ChoiceChip, '12 min'));
      await tester.pump();
      await tester.tap(find.text('Aplicar'));
      await flushDb();
      expect(f.timers.sessions.single.durationForTurn(3), 720);

      await tester.runAsync(
        () => f.timers.stop(f.timers.sessions.single, discard: true),
      );
      await tester.pump();
    },
  );

  testWidgets('opções de tempo nos ajustes separa Maca e Cadeira e permite CRUD', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    await tester.runAsync(() => f.presets.fetch());
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();

    await openSettings(tester);
    await tester.tap(find.text('Tempos e preço'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Opções de tempo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opções de tempo'));
    await tester.pumpAndSettle();
    expect(find.text('25 min'), findsOneWidget);
    expect(find.text('20 min'), findsOneWidget);
    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('12 min'), findsOneWidget);
    expect(find.text('10 min'), findsOneWidget);

    // O botão de cada grupo já abre no tipo certo.
    await tester.tap(find.text('Adicionar').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '14');
    await tester.enterText(find.byType(TextFormField).at(3), 'Nublado');
    await tester.tap(find.text('Salvar opção'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('14 min • Nublado'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Excluir 14 min (Cadeira)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('14 min • Nublado'), findsNothing);
  });

  testWidgets(
    'remover a opção selecionada em Tempos e preço mantém o tempo no modo personalizado',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() => f.presets.fetch());
      f.config.current.value = Config(
        defaultHours: 0,
        defaultMins: 20,
        defaultSecs: 0,
        turnArounds: 6,
        price: Decimal.parse('80.00'),
        turnDurations: const [1200, 1200, 600, 600, 1200, 1200],
      );
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      await openSettings(tester);
      await tester.tap(find.text('Tempos e preço'));
      await tester.pumpAndSettle();
      expect(find.text('20 min'), findsWidgets);

      await tester.ensureVisible(find.text('Opções de tempo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Opções de tempo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Excluir 20 min (Maca)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Outro tempo (definir na hora)'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('nova cliente valida o telefone e mantém os demais campos', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    f.clients.clients.clear();
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova cliente'));
    await tester.pumpAndSettle();
    expect(find.byType(ClientDetails), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Camila');
    await tester.tap(find.text('Salvar cliente'));
    await tester.pumpAndSettle();
    expect(find.text('Digite um número de telefone válido'), findsOneWidget);
    expect(find.text('Camila'), findsOneWidget);
  });

  testWidgets(
    'preço legado com fração de centavo não é arredondado sem aviso',
    (tester) async {
      screen(tester, const Size(390, 844));
      f.config.current.value = Config(
        defaultHours: 0,
        defaultMins: 1,
        defaultSecs: 0,
        turnArounds: 2,
        price: Decimal.parse('1.239'),
      );
      await tester.pumpWidget(
        MaterialApp(home: BedDetails(client: f.clients.clients.single)),
      );
      await tester.pumpAndSettle();
      expect(find.text('1,239'), findsOneWidget);
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
    },
  );

  testWidgets('nome obrigatório continua validado no fim da rolagem', (
    tester,
  ) async {
    screen(tester, const Size(360, 240));
    final client = f.clients.clients.single..observations = 'nota\n' * 6;
    await tester.pumpWidget(MaterialApp(home: ClientDetails(client: client)));
    await tester.enterText(find.byType(TextFormField).first, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salvar cliente'));
    await tester.pumpAndSettle();
    expect(find.text('Salvar cliente').hitTestable(), findsOneWidget);
    expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
  });

  testWidgets('trocar de aba fecha o teclado da busca por cliente', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    Get.find<HomeController>().index.value = 1;
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Macas'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('busca em paisagem com teclado aberto não transborda', (
    tester,
  ) async {
    screen(tester, const Size(744, 360));
    Get.find<HomeController>().index.value = 1;
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 238);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final size in const [
    Size(320, 640),
    Size(412, 915),
    Size(844, 390),
    Size(1024, 720),
  ]) {
    testWidgets(
      'todas as abas em $size com cliente de nome longo e 6 viradas',
      (tester) async {
        screen(tester, size, dark: size.width == 412);
        f.clients.clients[0] = newClient(
          'Ana Clara de Almeida e Souza Fernandes',
        )..id = 1;
        f.packages.packages.add(
          BronzePackage(
            id: 1,
            clientId: 1,
            totalBronzes: 5,
            usedBronzes: 2,
            price: Decimal.parse('300.00'),
            createdAt: f.time,
            observations: 'Pago via Pix',
          ),
        );
        f.timers.sessions.add(
          Session(
            id: 1,
            bed: 1,
            clientId: 1,
            seconds: 600,
            turns: 6,
            price: Decimal.zero,
            startedAt: f.time,
            turn: 3,
            deadline: f.time.add(const Duration(seconds: 600)),
            turnDurations: const [900, 1500, 600, 720, 1200, 1200],
            packageId: 1,
          ),
        );
        f.history.bronzes.add(
          Bronze.toSave(
            clientId: 1,
            totalSecs: 1020,
            turnArounds: 6,
            price: Decimal.zero,
            timestamp: f.time,
            turnDurations: const [900, 1500, 600, 720, 1200, 1200],
            packageId: 1,
            packageSeq: 2,
            packageTotal: 5,
          ),
        );
        await tester.runAsync(() => f.ads.init());
        await tester.pumpWidget(const FabiBronze());
        await tester.pumpAndSettle();
        expect(
          find.byType(size.width >= 760 ? NavigationRail : NavigationBar),
          findsOneWidget,
        );
        for (int i = 0; i < 4; i++) {
          Get.find<HomeController>().index.value = i;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Aba $i');
        }
        await tester.tap(
          size.width >= 760 ? find.text('Ajustes') : find.byTooltip('Ajustes'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Tempos e preço'));
        await tester.pumpAndSettle();
        expect(find.text('Número de viradas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'ajustes permite selecionar toque dentro do app com amostra de som e usa hora 24h',
    (tester) async {
      screen(tester, const Size(390, 844));
      const channel = MethodChannel('fabi_bronze/alarms');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var sound = <String, Object?>{
        'custom': false,
        'title': 'Beeps',
        'uri': null,
      };
      final previewedUris = <Object?>[];
      var stopped = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'alarmSound':
            return sound;
          case 'listAlarmSounds':
            return {
              'selectedUri': sound['uri'],
              'defaultTitle': 'Beeps',
              'items': [
                {
                  'uri': 'content://media/alarm/1',
                  'title': 'Sol Nascente',
                  'category': 'alarm',
                },
                {
                  'uri': 'content://media/notif/2',
                  'title': 'Brisa Suave',
                  'category': 'notification',
                },
              ],
            };
          case 'setAlarmSound':
            final uri = call.arguments as String?;
            sound = uri == null
                ? {'custom': false, 'title': 'Beeps', 'uri': null}
                : {'custom': true, 'title': 'Sol Nascente', 'uri': uri};
            return sound;
          case 'previewAlarmSound':
            previewedUris.add(call.arguments);
            return true;
          case 'stopAlarmPreview':
            stopped = true;
            return null;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      f.timers.sessions.add(active(turns: 6, turn: 1));
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      // 23:59:55 + 10s = 00:00:05 no formato 24h (sem AM/PM).
      expect(find.text('às 00:00'), findsOneWidget);
      await tester.tap(find.text('Ana Clara'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Alerta às 00:00:05'), findsOneWidget);
      Get.find<HomeController>().navigator.currentState!.pop();
      await tester.pumpAndSettle();

      await openSettings(tester);
      expect(find.text('Toque do alarme'), findsOneWidget);
      expect(find.text('Padrão do alarme (Beeps)'), findsOneWidget);

      await tester.tap(find.byTooltip('Testar toque'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Parar prévia'), findsOneWidget);

      // Simula término automático da prévia vindo do código nativo.
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('previewEnded'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Testar toque'), findsOneWidget);

      // O aviso do alarme abre as macas por cima e interrompe a reprodução.
      await tester.tap(find.byTooltip('Testar toque'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Parar prévia'), findsOneWidget);
      Get.find<HomeController>().showBeds();
      await tester.pumpAndSettle();
      expect(stopped, isTrue);
      await tester.tap(find.byTooltip('Voltar').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Testar toque'), findsOneWidget);

      // Abre seleção de toque dentro do app e reproduz amostra.
      await tester.tap(find.text('Toque do alarme'));
      await tester.pumpAndSettle();
      expect(find.text('Padrão do alarme do celular'), findsOneWidget);
      expect(find.text('Sol Nascente'), findsOneWidget);

      // Alterna para a categoria Notificações e volta para Alarmes.
      await tester.tap(find.text('Notificações'));
      await tester.pumpAndSettle();
      expect(find.text('Brisa Suave'), findsOneWidget);
      await tester.tap(find.text('Alarmes'));
      await tester.pumpAndSettle();

      // Toca em Sol Nascente: seleciona e reproduz a amostra.
      await tester.tap(find.text('Sol Nascente'));
      await tester.pumpAndSettle();
      expect(find.text('Reproduzindo amostra…'), findsOneWidget);
      expect(previewedUris.last, {'uri': 'content://media/alarm/1'});

      // Salva o toque selecionado e volta para Ajustes.
      await tester.tap(find.text('Salvar toque'));
      await tester.pumpAndSettle();
      expect(find.text('Sol Nascente'), findsOneWidget);
    },
  );

  testWidgets(
    'pacote de bronze: cria no perfil, sugere automaticamente em Nova maca, contabiliza e exibe na Receita',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() async {
        f.clients.clients.clear();
        await f.clients.save(newClient('Helena'));
      });
      f.config.current.value = defaults(turns: 1, seconds: 600);
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      // Abre aba Clientes -> perfil de Helena -> cadastra pacote de 3 bronzes por R$ 210,00.
      Get.find<HomeController>().index.value = 1;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Helena'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novo pacote'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '3 bronzes'));
      await tester.pumpAndSettle();
      final formFields = find.descendant(
        of: find.byType(FormPage),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(formFields.at(1), '210,00');
      await tester.enterText(formFields.at(2), 'Pago no Pix');
      await tester.pumpAndSettle();
      expect(find.textContaining('R\$ 70,00 por bronze'), findsOneWidget);
      await tester.tap(find.text('Salvar pacote'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pacote de 3 bronzes'), findsOneWidget);
      expect(find.text('3 restantes'), findsOneWidget);

      // Volta para lista de Clientes e vê selo do pacote ativo.
      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Pacote • 3 restantes'), findsOneWidget);

      // Vai para Macas -> Nova maca -> escolhe Helena -> pacote é sugerido automaticamente.
      Get.find<HomeController>().index.value = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova maca'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pacote (3 restantes)'), findsOneWidget);
      await tester.tap(find.text('Helena'));
      await tester.pumpAndSettle();
      expect(find.text('Usar pacote'), findsOneWidget);
      expect(find.textContaining('Usará o bronze 1 de 3'), findsOneWidget);
      expect(find.text('Preço do bronze'), findsNothing);

      // Alternar para Avulso mostra o campo de preço; voltar para Usar pacote oculta.
      await tester.tap(find.text('Avulso'));
      await tester.pumpAndSettle();
      expect(find.text('Preço do bronze'), findsOneWidget);
      await tester.tap(find.text('Usar pacote'));
      await tester.pumpAndSettle();
      expect(find.text('Preço do bronze'), findsNothing);

      // Inicia a maca usando o pacote.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar maca'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text('Helena'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Pacote 1/3'), findsOneWidget);
      Get.find<HomeController>().navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Conclui a virada e salva o bronze.
      f.time = f.time.add(const Duration(seconds: 600));
      f.timers.now.value = f.time;
      await tester.pump();
      expect(find.text('Pacote 1/3'), findsOneWidget);
      await tester.tap(find.text('Salvar bronze'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(f.packages.packages.single.usedBronzes, 1);
      expect(f.packages.packages.single.remainingBronzes, 2);

      // Resumo do mês: receita R$ 210,00 (sem duplicar) e selo Pacote 1/3.
      final created = f.packages.packages.single.createdAt;
      f.timers.today.value = DateTime(created.year, created.month, created.day);
      Get.find<HomeController>().index.value = 3;
      await tester.pumpAndSettle();
      expect(find.text('R\$ 210,00'), findsWidgets);
      expect(find.text('Pacotes fechados (1)'), findsOneWidget);
      await tester.tap(find.text('Tudo'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Pacote 1/3'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Pacote 1/3'), findsOneWidget);
    },
  );

  testWidgets(
    'perfil da cliente com pacote em tela estreita (320px) não transborda e Nova maca permite fechar pacote na hora',
    (tester) async {
      screen(tester, const Size(320, 640));
      await tester.runAsync(() async {
        f.clients.clients.clear();
        await f.clients.save(newClient('Isabela'));
      });
      final isabela = f.clients.clients.single;
      f.config.current.value = defaults(turns: 1, seconds: 600);
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      // Abre Nova maca -> escolhe Isabela (sem pacote) -> fecha pacote direto ali.
      await tester.ensureVisible(find.text('Nova maca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova maca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Isabela'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novo pacote'));
      await tester.pumpAndSettle();

      final formFields = find.descendant(
        of: find.byType(FormPage),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(formFields.at(0), '4');
      await tester.enterText(formFields.at(1), '260,00');
      await tester.tap(find.text('Salvar pacote'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Usar pacote'), findsOneWidget);
      expect(find.textContaining('Usará o bronze 1 de 4'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Abre perfil de Isabela em 320px com o pacote cadastrado e verifica ausência de overflow.
      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      Get.find<HomeController>().index.value = 1;
      await tester.pumpAndSettle();
      await tester.tap(find.text(isabela.name));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('Pacote de 4 bronzes'), findsOneWidget);
      expect(find.text('4 restantes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
