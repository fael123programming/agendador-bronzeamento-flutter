import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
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
    f.config.current.value = defaults();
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

  Session active() => Session(
    id: 1,
    bed: 1,
    clientId: 1,
    seconds: 10,
    turns: 2,
    price: defaults().price,
    startedAt: f.time,
    turn: 1,
    deadline: f.time.add(const Duration(seconds: 10)),
  );

  testWidgets('boas-vindas abre formulário e não aceita tempo vazio ou zero', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    f.config.current.value = null;
    await tester.pumpWidget(const FabiBronze());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Configurar meu estúdio'));
    await tester.pumpAndSettle();
    expect(find.text('Valores padrão'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '0');
    await tester.enterText(find.byType(TextFormField).last, '59,90');
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(find.text('Tempo zero'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '5');
    await tester.pump();
    expect(find.text('00:20:00'), findsOneWidget);
  });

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
      await tester.tap(find.text('Iniciar maca'));
      await tester.pumpAndSettle();
      expect(find.byType(BedDetails), findsOneWidget);
      expect(find.text('Sem permissão'), findsOneWidget);
      expect(f.timers.sessions, isEmpty);
    },
  );

  testWidgets(
    'cartão sincroniza, muda para a ação correta e não fecha outro diálogo',
    (tester) async {
      screen(tester, const Size(390, 844));
      final s = active();
      f.timers.sessions.add(s);
      await tester.pumpWidget(const FabiBronze());
      await tester.pumpAndSettle();
      expect(find.text('00:00:10'), findsOneWidget);
      await tester.tap(find.byTooltip('Encerrar virada'));
      await tester.pumpAndSettle();
      f.timers.now.value = f.time.add(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Próxima virada'), findsOneWidget);
      f.timers.sessions[0] = s.withTurn(2, null);
      await tester.pumpAndSettle();
      expect(find.text('Salvar bronze'), findsOneWidget);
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
      'todas as abas em $size com cliente de nome longo e histórico',
      (tester) async {
        screen(tester, size, dark: size.width == 412);
        f.clients.clients[0] = newClient(
          'Ana Clara de Almeida e Souza Fernandes',
        )..id = 1;
        f.timers.sessions.add(active());
        f.history.bronzes.add(
          Bronze.toSave(
            clientId: 1,
            totalSecs: 3600,
            turnArounds: 4,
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
      },
    );
  }

  testWidgets('ajustes exibe e atualiza o toque do alarme e usa hora 24h', (
    tester,
  ) async {
    screen(tester, const Size(390, 844));
    const channel = MethodChannel('fabi_bronze/alarms');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var sound = <String, Object?>{'custom': false, 'title': 'Beeps'};
    var stopped = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'alarmSound':
          return sound;
        case 'pickAlarmSound':
          sound = {'custom': true, 'title': 'Sol Nascente'};
          return sound;
        case 'previewAlarmSound':
          return true;
        case 'stopAlarmPreview':
          stopped = true;
          return null;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    f.timers.sessions.add(active());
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

    await tester.tap(find.text('Toque do alarme'));
    await tester.pumpAndSettle();
    expect(find.text('Sol Nascente'), findsOneWidget);
  });
}
