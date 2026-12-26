import 'dart:io';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/main.dart' as app;
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart';

// Executar em um emulador Android 15 exclusivo com tool/test_locked.ps1.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.allTestsPassed.future.then((passed) {
    debugPrint('FABIBRONZE_DONE $passed ${binding.results.length}');
  });
  const alarms = MethodChannel('fabi_bronze/alarms');
  Future<bool?> playing() => alarms.invokeMethod<bool>('playing');
  // Execute a navegação antes do bloqueio. A retomada da superfície gráfica
  // pelo emulador não deve ser uma pré-condição do teste do formulário.
  testWidgets(
    'inicia e salva o bronze pelo aplicativo com SQLite e alarme nativos',
    (tester) async {
      final original = await getDatabasesPath();
      final temp = await Directory.systemTemp.createTemp('fabi_test');
      await databaseFactory.setDatabasesPath(temp.path);
      final db = DatabaseHelper();
      addTearDown(() async {
        if (Get.isRegistered<TimerController>()) {
          final timers = Get.find<TimerController>();
          for (final s in timers.sessions.toList()) {
            await timers.stop(s, discard: true);
          }
          await Get.delete<TimerController>();
        }
        Get.reset();
        await db.close();
        await databaseFactory.setDatabasesPath(original);
        await temp.delete(recursive: true);
      });
      await db.saveConfig(
        Config(
          defaultHours: 0,
          defaultMins: 0,
          defaultSecs: 6,
          turnArounds: 1,
          price: Decimal.parse('49.9'),
        ),
      );
      await db.saveClient(
        Client.toSave(name: 'Cliente de teste', phoneNumber: '(11) 90000-0000'),
      );
      await app.main();
      await tester.pumpAndSettle();
      Future<void> tap(String title) async {
        final label = find.text(title);
        await tester.ensureVisible(label);
        await tester.tap(label);
        await tester.pumpAndSettle();
      }

      await tap('Nova maca');
      await tap('Escolher cliente');
      await tap('Cliente de teste');
      await tap('Iniciar maca');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      final session = (await db.sessions()).single;
      final timers = Get.find<TimerController>();
      expect((await timers.alerts.pending())[session.alarmId], session.payload);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(await playing(), isTrue);
      // Simule a perda do alarme nativo sem alterar a sessão já vencida.
      await timers.alerts.cancel(session.alarmId);
      expect(await playing(), isFalse);
      await timers.reconcile();
      for (var i = 0; i < 20 && await playing() != true; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(await playing(), isTrue);
      expect((await db.sessions()).single.payload, session.payload);
      expect(await db.selectAllBronzes(), isEmpty);
      await tap('Salvar bronze');
      await tester.pump(const Duration(milliseconds: 700));
      expect(await db.sessions(), isEmpty);
      expect(await playing(), isFalse);
      expect((await db.selectAllBronzes()).single.price, Decimal.parse('49.9'));
      expect((await db.selectAllClients()).single.bronzes.value, 1);
      expect(find.text('Nenhuma maca em uso'), findsOneWidget);

      final backup = '${temp.path}/copia.db';
      await db.exportTo(backup);
      await db.deleteYear(session.startedAt.year);
      expect(await db.selectAllBronzes(), isEmpty);
      await db.importFrom(backup);
      expect((await db.selectAllBronzes()).single.price, Decimal.parse('49.9'));
      expect((await db.selectAllClients()).single.bronzes.value, 1);
    },
  );

  testWidgets(
    'mantém o toque em repetição até confirmar as duas macas e ignora a cancelada',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('Teste dos alarmes'))),
      );
      final alerts = NotificationService();
      await alerts.init((_) {});
      await alerts.check(request: false);
      expect(
        await alerts.pending(includeRinging: true),
        isEmpty,
        reason:
            'O emulador de teste ainda tem alarmes de uma execução anterior.',
      );
      final start = DateTime.now();
      Session stub(int bed, int seconds) => Session(
        id: 50000 + bed,
        bed: bed,
        clientId: bed,
        seconds: seconds,
        turns: bed,
        turn: 1,
        price: Decimal.zero,
        startedAt: start,
        deadline: start.toUtc().add(Duration(seconds: seconds)),
      );
      final first = stub(1, 24);
      final second = stub(2, 29);
      final canceled = stub(3, 22);
      final items = [
        (first, 'Ana Clara'),
        (second, 'Beatriz'),
        (canceled, 'Camila'),
      ];
      addTearDown(() async {
        for (final (s, _) in items) {
          await alerts.cancel(s.alarmId);
        }
      });
      for (final (s, name) in items) {
        await alerts.schedule(s, clientName: name);
      }
      // A tentativa de substituir um alarme por uma ação de outra virada
      // não deve criar uma pendência impossível de confirmar.
      await expectLater(
        alarms.invokeMethod<void>('schedule', {
          'id': first.alarmId,
          'at': (first.deadline!.microsecondsSinceEpoch + 999) ~/ 1000,
          'payload': second.payload,
          'title': 'Maca',
          'body': 'Virada',
          'action': first.action,
          'label': first.actionLabel,
        }),
        throwsA(isA<PlatformException>()),
      );
      await alerts.cancel(canceled.alarmId);
      final pending = await alerts.pending();
      expect(pending[first.alarmId], first.payload);
      expect(pending[second.alarmId], second.payload);
      expect(pending, isNot(contains(canceled.alarmId)));
      expect(await playing(), isFalse);
      expect(await alerts.ringing(), isEmpty);
      debugPrint('FABIBRONZE_ARMED ${start.millisecondsSinceEpoch}');
      await Future<void>.delayed(const Duration(seconds: 58));
      final active = await FlutterLocalNotificationsPlugin()
          .getActiveNotifications();
      final titles = {for (final item in active) item.id: item.title};
      final bodies = {for (final item in active) item.id: item.body};
      expect(titles[first.alarmId], contains('Ana Clara'));
      expect(titles[second.alarmId], contains('Beatriz'));
      expect(bodies[first.alarmId], contains('Fim do bronze'));
      expect(bodies[second.alarmId], contains('Hora de virar'));
      expect(titles, isNot(contains(canceled.alarmId)));
      expect(await alerts.pending(), isNot(contains(first.alarmId)));
      expect(await playing(), isTrue);
      expect(await alerts.ringing(), {first.alarmId, second.alarmId});
      await alerts.cancel(first.alarmId);
      await tester.pump(const Duration(milliseconds: 600));
      expect(await playing(), isTrue);
      expect(await alerts.ringing(), {second.alarmId});
      final remaining = await FlutterLocalNotificationsPlugin()
          .getActiveNotifications();
      expect(remaining.map((n) => n.id), contains(second.alarmId));
      expect(remaining.map((n) => n.id), isNot(contains(first.alarmId)));
      await alerts.cancel(second.alarmId);
      await tester.pump(const Duration(milliseconds: 600));
      expect(await playing(), isFalse);
      expect(await alerts.ringing(), isEmpty);
      expect(await alerts.pending(includeRinging: true), isEmpty);
    },
  );
}
