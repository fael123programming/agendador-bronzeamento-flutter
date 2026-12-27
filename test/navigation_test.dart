import 'dart:async';
import 'dart:io';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/main.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/beds/beds.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_page.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/settings/screens/default_values/default_values.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'support.dart';

void main() {
  setupSqlite();
  late Fixture f;
  late HomeController home;
  setUp(() async {
    f = Fixture();
    f.time = DateTime(2026, 12, 26, 9);
    await f.init();
    home = Get.find();
    await f.config.save(defaults(turns: 6, seconds: 1200));
    for (final name in ['Ana', 'Bia', 'Carla', 'Dani']) {
      await f.clients.save(newClient(name));
    }
  });
  tearDown(() => f.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    int tab = 0,
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    home.index.value = tab;
    await tester.pumpWidget(const FabiBronze());
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  // O relógio da interface não para enquanto houver maca.
  Future<void> close(WidgetTester tester) async {
    f.timers.sessions.clear();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  }

  int id(String name) => f.clients.clients.firstWhere((c) => c.name == name).id;

  Session session(int bed, String name, int left, {int turn = 1}) => Session(
    id: 100 + bed,
    bed: bed,
    clientId: id(name),
    seconds: 1200,
    turns: 6,
    price: Decimal.parse('80'),
    startedAt: f.time,
    turn: turn,
    deadline: f.time.toUtc().add(Duration(seconds: left)),
  );

  group('macas', () {
    testWidgets('a que vence antes vem primeiro e o novo alarme entra no fim', (
      tester,
    ) async {
      await open(tester);
      f.timers.sessions.assignAll([
        session(1, 'Ana', 900),
        session(2, 'Bia', 300),
        session(3, 'Carla', 0),
      ]);
      await settle(tester);
      double y(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(y('Carla'), lessThan(y('Bia')));
      expect(y('Bia'), lessThan(y('Ana')));

      final before = y('Carla');
      f.time = f.time.add(const Duration(seconds: 301));
      f.timers.now.value = f.time;
      await settle(tester);
      expect(find.text('Precisam de você (2)'), findsOneWidget);
      // O botão que a pessoa ia tocar continua no mesmo lugar.
      expect(y('Carla'), before);
      expect(y('Bia'), greaterThan(before));
      await close(tester);
    });

    testWidgets('a folha fecha sozinha quando o bronze é salvo fora dela', (
      tester,
    ) async {
      await open(tester);
      f.timers.sessions.add(session(1, 'Ana', 900));
      await settle(tester);
      await tap(tester, find.text('Ana'));
      expect(find.text('Cancelar maca'), findsOneWidget);
      f.timers.sessions.clear();
      await settle(tester);
      expect(find.text('Cancelar maca'), findsNothing);
      expect(find.text('Nenhuma maca em uso'), findsOneWidget);
      await close(tester);
    });

    testWidgets('cancelar pede confirmação e descarta sem salvar', (
      tester,
    ) async {
      await tester.runAsync(
        () => f.timers.start(id('Ana'), f.config.current.value!),
      );
      await open(tester);
      await tap(tester, find.text('Ana'));
      // Os dois ficam à vista sem rolar, mesmo com cinco viradas na lista.
      expect(find.text('Encerrar virada agora').hitTestable(), findsOneWidget);
      expect(find.text('Cancelar maca').hitTestable(), findsOneWidget);
      await tap(tester, find.text('Cancelar maca'));
      expect(find.text('Cancelar maca 1?'), findsOneWidget);
      await tap(tester, find.text('Descartar sessão'));
      expect(f.timers.sessions, isEmpty);
      expect(f.history.bronzes, isEmpty);
      expect(find.text('Nenhuma maca em uso').hitTestable(), findsOneWidget);
      await close(tester);
    });

    testWidgets('ação feita na tela bloqueada não fecha a folha das outras', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await f.timers.start(id('Ana'), f.config.current.value!);
        await f.timers.start(id('Bia'), f.config.current.value!);
      });
      await open(tester);
      await tap(tester, find.text('Bia'));
      await tester.runAsync(() => f.timers.syncFromNative());
      await settle(tester);
      expect(find.text('Cancelar maca').hitTestable(), findsOneWidget);
      await tester.runAsync(
        () => f.timers.stop(f.timers.sessions.first, discard: true),
      );
      await settle(tester);
      expect(find.text('Cancelar maca').hitTestable(), findsOneWidget);
      await tester.runAsync(
        () => f.timers.stop(f.timers.sessions.single, discard: true),
      );
      await settle(tester);
      expect(find.text('Nenhuma maca em uso').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('a falha de um alarme aparece por cima da folha', (
      tester,
    ) async {
      await tester.runAsync(
        () => f.timers.start(id('Ana'), f.config.current.value!),
      );
      await open(tester);
      await tap(tester, find.text('Ana'));
      f.alerts.denied = true;
      await tap(tester, find.text('+ 5m'));
      expect(find.text('Sem permissão').hitTestable(), findsOneWidget);
      await close(tester);
    });

    testWidgets('os botões da folha ficam acima da barra do celular', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 30, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 30, bottom: 48);
      await open(tester);
      f.timers.sessions.add(session(1, 'Ana', 900));
      await settle(tester);
      await tap(tester, find.text('Ana'));
      for (final label in ['Cancelar maca', 'Encerrar virada agora']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(
          tester.getBottomLeft(button.first).dy,
          lessThanOrEqualTo(844 - 48),
        );
      }
      await close(tester);
    });

    testWidgets('o aviso do alarme fecha a folha e mostra a lista', (
      tester,
    ) async {
      await open(tester);
      f.timers.sessions.add(session(1, 'Ana', 900));
      await settle(tester);
      await tap(tester, find.text('Ana'));
      home.showBeds();
      await settle(tester);
      expect(find.text('Cancelar maca'), findsNothing);
      expect(find.byTooltip('Voltar'), findsNothing);
      expect(find.byType(Beds, skipOffstage: false), findsOneWidget);
      await close(tester);
    });
  });

  group('nova maca', () {
    testWidgets('cadastra a cliente na hora com o nome já buscado', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Nova maca'));
      await tester.enterText(find.byType(TextField), 'Elisa');
      await settle(tester);
      await tap(tester, find.text('Cadastrar nova cliente'));
      final fields = find.descendant(
        of: find.byType(ClientDetails),
        matching: find.byType(TextFormField),
      );
      expect(
        find.descendant(
          of: find.byType(ClientDetails),
          matching: find.text('Elisa'),
        ),
        findsOneWidget,
      );
      await tester.enterText(fields.at(1), '(64) 99999-0000');
      await tap(tester, find.text('Salvar cliente'));

      // Volta para a mesma maca, com a cliente nova escolhida.
      expect(find.text('Iniciar maca').hitTestable(), findsOneWidget);
      expect(find.text('Elisa'), findsOneWidget);
      await tap(tester, find.text('Iniciar maca'));
      expect(f.timers.sessions.single.clientId, id('Elisa'));
      expect(f.timers.sessions.single.price, defaults().price);
      expect(find.byType(BedDetails), findsNothing);
      await close(tester);
    });

    testWidgets('mostra quem já está em atendimento, sem deixar escolher', (
      tester,
    ) async {
      await open(tester);
      f.timers.sessions.add(session(2, 'Ana', 900));
      await settle(tester);
      await tap(tester, find.text('Nova maca'));
      expect(find.text('Em atendimento na maca 2'), findsOneWidget);
      await tester.tap(find.text('Ana').hitTestable());
      await settle(tester);
      expect(find.text('Iniciar maca'), findsNothing);
      await close(tester);
    });

    testWidgets('trocar a cliente e voltar mantém a escolha anterior', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tester.enterText(find.byType(TextFormField), '95,50');
      await tap(tester, find.text('Trocar'));
      await tap(tester, find.byTooltip('Voltar'));
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('95,50'), findsOneWidget);
      await tap(tester, find.text('Iniciar maca'));
      expect(f.timers.sessions.single.price, Decimal.parse('95.50'));
      await close(tester);
    });

    testWidgets('trocar a cliente mantém os tempos ajustados', (tester) async {
      await open(tester);
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tap(tester, find.text('Ajustar'));
      await tap(tester, find.text('3'));
      await tap(tester, find.text('Trocar'));
      await tap(tester, find.text('Carla'));
      expect(
        tester
            .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
            .selected,
        {3},
      );
      await tap(tester, find.text('Iniciar maca'));
      expect(f.timers.sessions.single.turns, 3);
      await close(tester);
    });

    testWidgets('tempo inválido não fica escondido ao trocar a cliente', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tap(tester, find.text('Ajustar'));
      await tap(tester, find.byType(DropdownButtonFormField<int>).first);
      await tap(tester, find.text('Outro tempo (definir na hora)').last);
      await tester.enterText(find.byType(TextFormField).at(2), '');
      await tap(tester, find.text('Trocar'));
      await tap(tester, find.byTooltip('Voltar'));
      await tap(tester, find.text('Iniciar maca'));
      expect(f.timers.sessions.single.turns, 6);
      await close(tester);
    });

    testWidgets('campo inválido fora da vista volta para a tela', (
      tester,
    ) async {
      await open(tester, size: const Size(390, 560));
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tester.enterText(find.byType(TextFormField), '');
      await tap(tester, find.text('Ajustar'));
      await tester.ensureVisible(find.text('Mudar uma virada'));
      await settle(tester);
      expect(find.byType(PriceField).hitTestable(), findsNothing);
      await tester.tap(find.text('Iniciar maca'));
      await settle(tester);
      expect(
        find.textContaining('Informe um preço').hitTestable(),
        findsOneWidget,
      );
      await close(tester);
    });

    testWidgets('preço ou tempo inválido não inicia e mostra o motivo', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tester.enterText(find.byType(TextFormField), '');
      await tap(tester, find.text('Iniciar maca'));
      expect(find.textContaining('Informe um preço'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '80');

      await tap(tester, find.text('Ajustar'));
      await tap(tester, find.byType(DropdownButtonFormField<int>).first);
      await tap(tester, find.text('Outro tempo (definir na hora)').last);
      await tester.enterText(find.byType(TextFormField).at(2), '0');
      await tap(tester, find.text('Iniciar maca'));
      expect(find.text('Confira os tempos'), findsOneWidget);
      expect(find.text('Tempo zero'), findsOneWidget);
      expect(f.timers.sessions, isEmpty);
      await close(tester);
    });

    testWidgets('alarme aberto por cima durante o início não é fechado', (
      tester,
    ) async {
      f.clients.clients.firstWhere((c) => c.name == 'Bia').observations =
          'Pele sensível';
      await open(tester);
      f.timers.sessions.add(session(1, 'Ana', 900));
      await settle(tester);
      await tap(tester, find.text('Nova maca'));
      await tap(tester, find.text('Bia'));
      await tap(tester, find.text('Iniciar maca'));
      expect(find.text('Pele sensível'), findsOneWidget);
      await tester.tap(find.text('Iniciar maca').last);
      home.showBeds(); // o aviso é tocado enquanto a maca é gravada
      await settle(tester);
      expect(f.timers.sessions, hasLength(2));
      expect(find.byType(BedDetails, skipOffstage: false), findsNothing);
      expect(find.text('Em andamento (2)').hitTestable(), findsOneWidget);
      await close(tester);
    });
  });

  group('ficha da cliente', () {
    testWidgets('inicia a maca e volta para as macas', (tester) async {
      await open(tester, tab: 1);
      await tap(tester, find.text('Carla'));
      expect(find.byType(ClientPage), findsOneWidget);
      await tap(tester, find.text('Iniciar maca'));
      expect(find.text('Trocar'), findsOneWidget); // já veio escolhida
      await tap(tester, find.text('Iniciar maca'));
      expect(f.timers.sessions.single.clientId, id('Carla'));
      expect(home.index.value, 0);
      expect(find.text('Em andamento (1)').hitTestable(), findsOneWidget);

      // Com a maca em uso, a ficha leva até ela em vez de iniciar outra.
      home.index.value = 1;
      await settle(tester);
      await tap(tester, find.text('Carla').hitTestable());
      expect(find.text('Iniciar maca'), findsNothing);
      await tap(tester, find.text('Ver maca 1'));
      expect(home.index.value, 0);
      expect(find.text('Em andamento (1)').hitTestable(), findsOneWidget);
      await close(tester);
    });

    testWidgets('avisa antes de descartar a edição e mostra o que foi salvo', (
      tester,
    ) async {
      await open(tester, tab: 1);
      await tap(tester, find.text('Bia'));
      await tap(tester, find.text('Editar'));
      // Sem mudança, sai direto.
      await tap(tester, find.byTooltip('Voltar'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(ClientDetails), findsNothing);

      await tap(tester, find.text('Editar'));
      await tester.enterText(find.byType(TextFormField).first, 'Bianca');
      await tap(tester, find.byTooltip('Voltar'));
      expect(find.text('Descartar alterações?'), findsOneWidget);
      await tap(tester, find.text('Continuar editando'));
      expect(find.text('Bianca'), findsOneWidget);
      await tap(tester, find.text('Salvar cliente'));
      expect(find.byType(ClientDetails), findsNothing);
      expect(find.text('Bianca'), findsOneWidget);
      await close(tester);
    });

    testWidgets('some junto com o cadastro excluído', (tester) async {
      await open(tester, tab: 1);
      await tap(tester, find.text('Dani'));
      await tap(tester, find.text('Editar'));
      await tap(tester, find.byTooltip('Excluir cliente'));
      await tap(tester, find.text('Excluir'));
      expect(find.byType(ClientPage, skipOffstage: false), findsNothing);
      expect(find.text('3 clientes').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('excluir quem está no meio da lista apaga tudo dela', (
      tester,
    ) async {
      await tester.runAsync(
        () => f.packages.save(
          BronzePackage(
            id: 0,
            clientId: id('Ana'),
            totalBronzes: 3,
            usedBronzes: 0,
            price: Decimal.parse('200'),
            createdAt: f.time,
          ),
        ),
      );
      await open(tester, tab: 1);
      await tap(tester, find.text('Ana'));
      await tap(tester, find.text('Editar'));
      await tap(tester, find.byTooltip('Excluir cliente'));
      await tap(tester, find.text('Excluir'));
      expect(find.textContaining('Não foi possível'), findsNothing);
      expect(find.text('3 clientes').hitTestable(), findsOneWidget);
      expect(f.clients.clients.map((c) => c.name), ['Bia', 'Carla', 'Dani']);
      expect(f.packages.packages, isEmpty);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('espaço sobrando num cadastro antigo não é uma mudança', (
      tester,
    ) async {
      await tester.runAsync(() => f.clients.save(newClient('Eva ')));
      await open(tester, tab: 1);
      await tap(tester, find.text('Eva '));
      await tap(tester, find.text('Editar'));
      await tap(tester, find.byTooltip('Voltar'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(ClientDetails), findsNothing);
      await close(tester);
    });

    testWidgets('o teclado aberto não esconde o botão de salvar', (
      tester,
    ) async {
      await open(tester, tab: 1);
      await tap(tester, find.text('Nova cliente'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await settle(tester);
      await tester.showKeyboard(find.byType(TextFormField).last);
      await settle(tester);
      final button = find.text('Salvar cliente');
      expect(tester.getBottomLeft(button).dy, lessThan(844 - 336));
      expect(find.byType(TextFormField).last.hitTestable(), findsOneWidget);

      // Deitado, quase não sobra altura: o campo tem prioridade.
      tester.view.physicalSize = const Size(844, 390);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await settle(tester);
      expect(tester.getBottomLeft(button).dy, greaterThan(390 - 200));
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('cadastro novo abre a ficha, e a lista ordena num botão só', (
      tester,
    ) async {
      await open(tester, tab: 1);
      await tap(tester, find.text('Nova cliente'));
      await tester.enterText(find.byType(TextFormField).first, 'Zilda');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        '(64) 99999-0000',
      );
      await tap(tester, find.text('Salvar cliente'));
      expect(find.byType(ClientPage), findsOneWidget);
      expect(find.text('Zilda'), findsOneWidget);
      await tap(tester, find.byTooltip('Voltar'));

      expect(f.clients.clients.first.name, 'Ana');
      await tap(tester, find.byTooltip('Ordenar clientes'));
      await tap(tester, find.text('Inverter ordem'));
      expect(f.clients.clients.first.name, 'Zilda');
      expect(find.textContaining('Cliente desde'), findsNothing);
      await tap(tester, find.byTooltip('Ordenar clientes'));
      await tap(
        tester,
        find.widgetWithText(
          CheckedPopupMenuItem<VoidCallback>,
          'Data de cadastro',
        ),
      );
      expect(find.textContaining('Cliente desde'), findsWidgets);
      await close(tester);
    });
  });

  group('resumo', () {
    Bronze bronze(String name, String price, DateTime date) => Bronze.toSave(
      clientId: id(name),
      totalSecs: 1200,
      turnArounds: 6,
      price: Decimal.parse(price),
      timestamp: date,
    );

    testWidgets('mês, ano e tudo somam só o próprio período', (tester) async {
      for (final c in f.clients.clients) {
        c.since = DateTime(2025, 11, 3);
      }
      f.clients.clients.last.since = DateTime(2026, 12, 1);
      f.history.bronzes.addAll([
        bronze('Ana', '80', DateTime(2026, 12, 20)),
        bronze('Bia', '70', DateTime(2026, 10, 5)),
        bronze('Bia', '60', DateTime(2025, 12, 5)),
      ]);
      f.packages.packages.add(
        BronzePackage(
          id: 1,
          clientId: id('Ana'),
          totalBronzes: 3,
          usedBronzes: 0,
          price: Decimal.parse('200'),
          createdAt: DateTime(2026, 12, 2),
        ),
      );
      await open(tester, tab: 3, size: const Size(390, 1800));
      expect(find.text('Dezembro de 2026'), findsOneWidget);
      expect(find.text('R\$ 280,00'), findsOneWidget);
      expect(
        find.text('Avulsos R\$ 80,00\nPacotes R\$ 200,00'),
        findsOneWidget,
      );
      expect(find.text('Atendimentos (1)'), findsOneWidget);
      expect(find.text('02:00:00'), findsOneWidget); // tempo previsto
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.chevron_right_rounded),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
        reason: 'Não há mês depois do corrente',
      );
      await tap(tester, find.byTooltip('Mês anterior'));
      expect(find.text('Novembro de 2026'), findsOneWidget);
      expect(find.text('Nenhum bronze neste período'), findsOneWidget);

      await tap(tester, find.text('Ano'));
      expect(find.text('R\$ 350,00'), findsOneWidget);
      expect(find.text('Mês a mês'), findsOneWidget);
      await tap(tester, find.byTooltip('Ano anterior'));
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('R\$ 60,00'), findsWidgets);
      await tap(tester, find.text('Dez'));
      expect(find.text('Dezembro de 2025'), findsOneWidget);

      await tap(tester, find.text('Tudo'));
      expect(find.text('R\$ 410,00'), findsOneWidget);
      expect(find.text('Atendimentos (3)'), findsOneWidget);

      // Tocar num atendimento abre a ficha, não a edição.
      await tap(tester, find.text('20/12/2026 às 00:00'));
      expect(find.byType(ClientPage), findsOneWidget);
      expect(find.byType(ClientDetails), findsNothing);
      await close(tester);
    });
  });

  group('anúncios', () {
    testWidgets('exporta a arte inteira mesmo com ela fora da vista', (
      tester,
    ) async {
      const share = MethodChannel('fabi_bronze/social_share');
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      final shared = <String>[];
      messenger
        ..setMockMethodCallHandler(paths, (_) async => f.dir.path)
        ..setMockMethodCallHandler(share, (call) async {
          shared.add((call.arguments as Map)['path'] as String);
          return 'launched';
        });
      addTearDown(() {
        messenger
          ..setMockMethodCallHandler(paths, null)
          ..setMockMethodCallHandler(share, null);
      });
      await tester.runAsync(() => f.ads.init());
      await open(tester, tab: 2, size: const Size(740, 360));
      expect(find.text('Editar arte').hitTestable(), findsNothing);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.tap(find.text('Instagram'));
        // A imagem é gerada e gravada fora do relógio do teste.
        for (var i = 0; i < 100 && f.ads.publishedCount == 0; i++) {
          await settle(tester);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      expect(find.textContaining('Não foi possível'), findsNothing);
      final png = ByteData.sublistView(File(shared.single).readAsBytesSync());
      expect((png.getUint32(16), png.getUint32(20)), (1080, 1920));
      expect(f.ads.publishedCount, 1);
      await close(tester);
    });

    test('nenhuma tela depende de recursos que só existem na depuração', () {
      // Em produção, `debugNeedsPaint` e parecidos lançam erro.
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        expect(
          RegExp(r'\.debugNeeds\w+').hasMatch(file.readAsStringSync()),
          isFalse,
          reason: file.path,
        );
      }
    });
  });

  group('formulários em tela cheia', () {
    Future<void> openAds(WidgetTester tester) async {
      await tester.runAsync(() => f.ads.init());
      home.index.value = 2;
      await settle(tester);
    }

    // Título, como chegar, o botão que abre de novo a partir da tela anterior
    // (vazio repete o caminho), um campo de texto e o botão de salvar.
    final forms = <(String, Future<void> Function(WidgetTester), String, int, String)>[
      (
        'Novo pacote',
        (tester) async {
          home.index.value = 1;
          await settle(tester);
          await tap(tester, find.text('Bia'));
          await tap(tester, find.text('Novo pacote'));
        },
        'Novo pacote',
        2,
        'Salvar pacote',
      ),
      (
        'Textos da arte',
        (tester) async {
          await openAds(tester);
          await tap(tester, find.text('Editar arte'));
          await tap(tester, find.text('Editar textos'));
        },
        'Editar textos',
        1,
        'Salvar textos',
      ),
      (
        'Dados da marca',
        (tester) async {
          await openAds(tester);
          await tap(tester, find.byTooltip('Mais opções'));
          await tap(tester, find.text('Dados da marca'));
        },
        '',
        0,
        'Salvar dados',
      ),
      (
        'Nova opção de virada',
        (tester) async {
          await tap(tester, find.byTooltip('Ajustes').hitTestable());
          await tap(tester, find.text('Tempos e preço'));
          await tap(tester, find.text('Opções de tempo'));
          await tap(tester, find.text('Adicionar').first);
        },
        'Adicionar',
        3,
        'Salvar opção',
      ),
      (
        'Virada 1',
        (tester) async {
          await tap(tester, find.byTooltip('Ajustes').hitTestable());
          await tap(tester, find.text('Tempos e preço'));
          await tap(tester, find.text('Mudar uma virada'));
          await tap(tester, find.text('1 • Maca • Lado direito'));
        },
        '1 • Maca • Lado direito',
        1,
        'Aplicar',
      ),
    ];

    for (final (title, openForm, opener, field, action) in forms) {
      testWidgets('$title ocupa a tela e avisa antes de descartar', (
        tester,
      ) async {
        await open(tester);
        await openForm(tester);
        final page = find.byType(FormPage);
        expect(find.byType(Dialog), findsNothing);
        expect(tester.getSize(page), const Size(390, 844));
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(title)),
          findsOneWidget,
        );
        expect(find.text(action).hitTestable(), findsOneWidget);

        // Sem mudança, sai direto.
        await tap(tester, find.byTooltip('Voltar').hitTestable());
        expect(page, findsNothing);
        if (opener.isEmpty) {
          await openForm(tester);
        } else {
          await tap(tester, find.text(opener).first);
        }
        await tester.enterText(find.byType(TextFormField).at(field), '7');
        await tester.pump();
        await tap(tester, find.byTooltip('Voltar').hitTestable());
        expect(find.text('Descartar alterações?'), findsOneWidget);
        await tap(tester, find.text('Continuar editando'));
        expect(find.widgetWithText(TextFormField, '7'), findsOneWidget);
        await tap(tester, find.byTooltip('Voltar').hitTestable());
        await tap(tester, find.text('Descartar'));
        expect(page, findsNothing);
        expect(tester.takeException(), isNull);
        await close(tester);
      });

      testWidgets('$title cabe numa tela pequena com letra grande', (
        tester,
      ) async {
        await open(tester);
        await openForm(tester);
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.physicalSize = const Size(320, 640);
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await settle(tester);
        expect(find.text(action).hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(find.text(action)).dy, lessThan(640 - 260));
        await tester.showKeyboard(find.byType(TextFormField).last);
        await settle(tester);
        // Um campo de várias linhas pode ser mais alto do que o que sobra.
        final seen = tester
            .getRect(find.byType(TextFormField).last)
            .intersect(tester.getRect(find.byType(SingleChildScrollView)));
        expect(seen.height, greaterThan(48));
        expect(tester.takeException(), isNull);
        await close(tester);
      });
    }

    testWidgets('o aviso do alarme não perde o tempo que estava na tela', (
      tester,
    ) async {
      await tester.runAsync(
        () => f.timers.start(id('Ana'), f.config.current.value!),
      );
      await open(tester);
      await tap(tester, find.text('Ana'));
      await tap(tester, find.text('Outro tempo'));
      await tester.enterText(find.byType(TextFormField).at(1), '33');
      await tester.pump();
      home.showBeds();
      await settle(tester);
      expect(find.byType(FormPage), findsNothing);
      await tap(tester, find.byTooltip('Voltar').hitTestable());
      expect(find.widgetWithText(TextFormField, '33'), findsOneWidget);
      await tap(tester, find.text('Aplicar'));
      // Volta para a folha da maca, já com o tempo novo.
      expect(find.byType(FormPage), findsNothing);
      expect(find.text('Cancelar maca').hitTestable(), findsOneWidget);
      expect(f.timers.sessions.single.remaining(f.time), 33 * 60);
      await close(tester);
    });
  });

  group('ajustes', () {
    testWidgets('fica na engrenagem de todas as abas', (tester) async {
      await tester.runAsync(() => f.ads.init());
      await open(tester);
      for (var i = 0; i < Home.tabs.length; i++) {
        home.index.value = i;
        await settle(tester);
        await tap(tester, find.byTooltip('Ajustes').hitTestable());
        for (final group in ['Atendimento', 'Dados', 'Aplicativo']) {
          expect(find.text(group), findsOneWidget, reason: 'Aba $i');
        }
        await tap(tester, find.byTooltip('Voltar').hitTestable());
        expect(home.index.value, i);
      }
      await close(tester);
    });

    testWidgets('em tela larga fica só na barra lateral', (tester) async {
      await open(tester, size: const Size(1024, 720));
      expect(find.byTooltip('Ajustes'), findsNothing);
      await tap(tester, find.text('Ajustes'));
      expect(find.text('Tempos e preço'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Tempos e preço avisa antes de descartar', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Ajustes'));
      await tap(tester, find.text('Tempos e preço'));
      await tester.enterText(find.byType(TextFormField).last, '99,90');
      await tester.pump();
      // O botão voltar do celular segue a mesma regra.
      unawaited(
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          const JSONMethodCodec().encodeMethodCall(
            const MethodCall('popRoute'),
          ),
          (_) {},
        ),
      );
      await settle(tester);
      expect(find.text('Descartar alterações?'), findsOneWidget);
      await tap(tester, find.text('Descartar'));
      expect(find.byType(DefaultValues), findsNothing);
      expect(f.config.current.value!.price, defaults().price);
      await close(tester);
    });
  });
}
