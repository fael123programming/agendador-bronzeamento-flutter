import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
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
      const TurnPreset(id: 1, seconds: 1800),
      const TurnPreset(id: 2, seconds: 1500),
      const TurnPreset(id: 3, seconds: 1200),
      const TurnPreset(id: 4, seconds: 900),
    ]);
    f.clients.clients.add(newClient('Ana Clara')..id = 1);
  });
  tearDown(() => f.dispose());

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

  Session active({int turns = 2, int turn = 1}) => Session(
    id: 1,
    bed: 1,
    clientId: 1,
    seconds: 10,
    turns: turns,
    price: defaults().price,
    startedAt: f.time,
    turn: turn,
    deadline: f.time.add(const Duration(seconds: 10)),
  );

  testWidgets('boas-vindas inicia com 6 viradas e valida tempo personalizado zero', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    f.config.current.value = null;
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Configurar meu estúdio'));
    await tester.pumpAndSettle();
    expect(find.text('Valores padrão'), findsOneWidget);
    expect(find.text('Sequência completa (6 viradas)'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outro tempo (definir na hora)').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(1), '0');
    await tester.enterText(find.byType(TextFormField).last, '59,90');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(find.text('Tempo zero'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), '5');
    await tester.pump();
    expect(find.textContaining('00:30:00'), findsOneWidget);
  });

  testWidgets(
    'nova maca permite escolher opção cadastrada no dropdown ou tempo diferente na hora',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() => f.clients.save(newClient('Beatriz')));
      f.config.current.value = Config(
        defaultHours: 0,
        defaultMins: 30,
        defaultSecs: 0,
        turnArounds: 6,
        price: Decimal.parse('80.00'),
      );
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nova maca'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Escolher cliente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beatriz'));
      await tester.pumpAndSettle();

      // Seleciona 25 min no dropdown de opções cadastradas.
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('25 min').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('02:30:00'), findsOneWidget);

      // Troca para um valor diferente na hora (18 min).
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outro tempo (definir na hora)').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(1), '18');
      await tester.pump();
      expect(find.textContaining('01:48:00'), findsOneWidget);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar maca'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(f.timers.sessions, hasLength(1));
      expect(f.timers.sessions.single.seconds, 18 * 60);
      expect(f.timers.sessions.single.turns, 6);
      expect(find.text('Maca • Lado direito'), findsOneWidget);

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
      await tester.tap(find.text('Escolher cliente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana Clara'));
      await tester.pumpAndSettle();
      expect(find.text('Escolher cliente'), findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar maca'));
      await tester.pumpAndSettle();
      expect(find.byType(BedDetails), findsOneWidget);
      expect(find.text('Sem permissão'), findsOneWidget);
      expect(f.timers.sessions, isEmpty);
    },
  );

  testWidgets(
    'cartão sincroniza, acompanha as 6 viradas reais e não fecha outro diálogo',
    (tester) async {
      screen(tester, const Size(390, 844));
      final s = active(turns: 6, turn: 1);
      f.timers.sessions.add(s);
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      expect(find.text('00:00:10'), findsOneWidget);
      expect(find.text('Maca • Lado direito'), findsOneWidget);
      expect(find.text('Maca'), findsOneWidget);
      expect(find.text('Cadeira'), findsOneWidget);
      expect(find.text('De bruços'), findsOneWidget);

      await tester.tap(find.byTooltip('Encerrar virada'));
      await tester.pumpAndSettle();
      f.timers.now.value = f.time.add(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Próxima: Maca • Lado esquerdo'), findsOneWidget);
      expect(find.text('Próxima virada'), findsOneWidget);

      // Virada 2 concluída -> próxima é Cadeira (sentada) • Lado direito.
      f.timers.sessions[0] = s.withTurn(2, null);
      await tester.pumpAndSettle();
      expect(
        find.text('Próxima: Cadeira (sentada) • Lado direito'),
        findsOneWidget,
      );

      // Virada 3 em andamento -> Cadeira (sentada) • Lado direito.
      f.timers.sessions[0] = s.withTurn(
        3,
        f.timers.now.value.add(const Duration(seconds: 10)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cadeira (sentada) • Lado direito'), findsOneWidget);

      // Virada 4 concluída -> próxima é Maca (de bruços) • Lado direito.
      f.timers.sessions[0] = s.withTurn(4, null);
      await tester.pumpAndSettle();
      expect(
        find.text('Próxima: Maca (de bruços) • Lado direito'),
        findsOneWidget,
      );

      // Virada 5 em andamento -> Maca (de bruços) • Lado direito.
      f.timers.sessions[0] = s.withTurn(
        5,
        f.timers.now.value.add(const Duration(seconds: 10)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Maca (de bruços) • Lado direito'), findsOneWidget);

      // Virada 6 concluída -> Salvar bronze.
      f.timers.sessions[0] = s.withTurn(6, null);
      await tester.pumpAndSettle();
      expect(find.text('Todas as viradas concluídas'), findsOneWidget);
      expect(find.text('Salvar bronze'), findsOneWidget);
    },
  );

  testWidgets('opções de virada nos ajustes permite cadastrar e remover', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    await tester.runAsync(() => f.presets.fetch());
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();

    Get.find<HomeController>().index.value = 4;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opções de virada'));
    await tester.pumpAndSettle();
    expect(find.text('30 min'), findsOneWidget);
    expect(find.text('25 min'), findsOneWidget);

    await tester.tap(find.text('Nova opção'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '35');
    await tester.enterText(find.byType(TextFormField).at(3), 'Sol fraco');
    await tester.tap(find.text('Salvar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('35 min • Sol fraco'), findsOneWidget);

    await tester.tap(find.byTooltip('Excluir 35 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('35 min • Sol fraco'), findsNothing);
  });

  testWidgets(
    'remover a opção selecionada em valores padrão mantém o tempo no modo personalizado',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.runAsync(() => f.presets.fetch());
      f.config.current.value = Config(
        defaultHours: 0,
        defaultMins: 30,
        defaultSecs: 0,
        turnArounds: 6,
        price: Decimal.parse('80.00'),
      );
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();

      Get.find<HomeController>().index.value = 4;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valores padrão'));
      await tester.pumpAndSettle();
      expect(find.text('30 min'), findsOneWidget);

      await tester.tap(find.text('Opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Excluir 30 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Outro tempo (definir na hora)'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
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
      await tester.pumpWidget(const MaterialApp(home: BedDetails()));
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
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.text('Salvar cliente').hitTestable(), findsOneWidget);
    expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
  });

  testWidgets('trocar de aba fecha o teclado da busca por cliente', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    Get.find<HomeController>().index.value = 3;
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
    Get.find<HomeController>().index.value = 3;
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
        f.timers.sessions.add(active(turns: 6, turn: 3));
        f.history.bronzes.add(
          Bronze.toSave(
            clientId: 1,
            totalSecs: 1500,
            turnArounds: 6,
            price: defaults().price,
            timestamp: f.time,
          ),
        );
        await tester.pumpWidget(const FabiBronze());
        await tester.pumpAndSettle();
        expect(
          find.byType(size.width >= 760 ? NavigationRail : NavigationBar),
          findsOneWidget,
        );
        for (int i = 0; i < 5; i++) {
          Get.find<HomeController>().index.value = i;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Aba $i');
        }
        await tester.tap(find.text('Valores padrão'));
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
      expect(find.textContaining('Alerta às 00:00:05'), findsOneWidget);

      Get.find<HomeController>().index.value = 4;
      await tester.pumpAndSettle();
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

      // Iniciar prévia e trocar de aba deve interromper a reprodução.
      await tester.tap(find.byTooltip('Testar toque'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Parar prévia'), findsOneWidget);
      Get.find<HomeController>().index.value = 0;
      await tester.pumpAndSettle();
      expect(stopped, isTrue);

      Get.find<HomeController>().index.value = 4;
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
}
