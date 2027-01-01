import 'dart:io';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeAlerts implements RepeatingAlerts {
  final scheduled = <int, Session>{};
  final clientNames = <int, String?>{};
  final stagePresets = <int, List<int>?>{};
  bool denied = false, fail = false;
  int calls = 0;
  bool failPending = false;
  bool failAfterCancel = false;
  bool repeating = true;
  final silent = <int>{};
  int? failScheduleId, failCancelId;
  @override
  Future<void> check({required bool request}) async {
    if (denied) throw const AlertProblem('Sem permissão');
  }

  @override
  Future<void> schedule(
    Session session, {
    String? clientName,
    List<int>? nextStagePresets,
  }) async {
    calls++;
    if (session.alarmId == failScheduleId) throw StateError('Alarme inválido');
    scheduled[session.alarmId] = session;
    clientNames[session.alarmId] = clientName;
    stagePresets[session.alarmId] = nextStagePresets;
    silent.remove(session.alarmId);
    if (fail) throw StateError('Falha de agendamento');
  }

  @override
  Future<Map<int, String?>> pending({bool includeRinging = false}) async {
    if (failPending) throw StateError('Falha ao consultar alarmes');
    return {for (final s in scheduled.values) s.alarmId: s.payload};
  }

  @override
  Future<Set<int>?> ringing() async =>
      repeating ? scheduled.keys.toSet().difference(silent) : null;

  @override
  Future<void> cancel(int id) async {
    if (id == failCancelId) throw StateError('Erro ao cancelar');
    scheduled.remove(id);
    clientNames.remove(id);
    stagePresets.remove(id);
    if (failAfterCancel) throw StateError('Falha após remover o aviso');
  }
}

Config defaults({int turns = 2, int seconds = 10, List<int>? turnDurations}) =>
    Config(
      defaultHours: seconds ~/ 3600,
      defaultMins: (seconds % 3600) ~/ 60,
      defaultSecs: seconds % 60,
      turnArounds: turns,
      price: Decimal.parse('59.90'),
      turnDurations: turnDurations,
    );

Client newClient(String name) =>
    Client.toSave(name: name, phoneNumber: '(11) 91234-5678');

class Fixture {
  final alerts = FakeAlerts();
  final db = DatabaseHelper();
  final clients = Get.put(ClientController());
  final packages = Get.put(PackageController());
  final history = Get.put(BronzeController());
  final config = Get.put(ConfigController());
  final presets = Get.put(TurnPresetController());
  late AdController ads;
  late WhatsAppController whatsapp;
  DateTime time = DateTime(2026, 2, 28, 23, 59, 55);
  late TimerController timers;
  late Directory dir;

  TimerController register() =>
      Get.put(TimerController(alerts, history, clock: () => time));

  Future<void> init() async {
    dir = await Directory.systemTemp.createTemp('bronze_tests');
    await databaseFactory.setDatabasesPath(dir.path);
    Get.put(HomeController());
    ads = Get.put(
      AdController(clock: () => time, documentsDirectory: () async => dir),
    );
    whatsapp = Get.put(WhatsAppController(clock: () => time));
    timers = register();
  }

  Future<void> reopen() async {
    await Get.delete<TimerController>();
    await db.close();
    timers = register();
    await timers.restore();
  }

  Future<void> dispose() async {
    await Get.delete<TimerController>();
    Get.reset();
    await db.close();
    await dir.delete(recursive: true);
  }
}

void setupSqlite() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
}
