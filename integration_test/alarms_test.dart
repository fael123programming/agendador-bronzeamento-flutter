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
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart';

// Executar em um emulador Android 15 exclusivo com tool/test_locked.ps1.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'entrega duas viradas próximas com a tela apagada e cancela a terceira',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('Teste dos alarmes'))),
      );
      final alerts = NotificationService();
      await alerts.init((_) {});
      await alerts.check(request: false);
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
      final first = stub(1, 14);
      final second = stub(2, 19);
      final canceled = stub(3, 12);
      final items = [first, second, canceled];
      addTearDown(() async {
        for (final s in items) {
          await alerts.cancel(s.alarmId);
        }
      });
      for (final s in items) {
        await alerts.schedule(s);
      }
      await alerts.cancel(canceled.alarmId);
      final pending = await alerts.pending();
      expect(pending[first.alarmId], first.payload);
      expect(pending[second.alarmId], second.payload);
      expect(pending, isNot(contains(canceled.alarmId)));
      debugPrint('FABIBRONZE_ARMED');
      await Future<void>.delayed(const Duration(seconds: 24));
      final active = await FlutterLocalNotificationsPlugin()
          .getActiveNotifications();
      final messages = {for (final item in active) item.id: item.title};
      expect(messages[first.alarmId], contains('Fim do bronze'));
      expect(messages[second.alarmId], contains('Hora de virar'));
      expect(messages, isNot(contains(canceled.alarmId)));
      expect(await alerts.pending(), isNot(contains(first.alarmId)));
    },
  );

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
      await tap('Salvar bronze');
      await tester.pump(const Duration(milliseconds: 700));
      expect(await db.sessions(), isEmpty);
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
}
