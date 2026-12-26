import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/utils/pt_br_localizations.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  const alarms = MethodChannel('fabi_bronze/alarms');

  test('a migração só retira o aviso antigo após armar o substituto', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final start = DateTime.now().toUtc();
    final s = Session(
      id: 1,
      clientId: 8,
      bed: 2,
      seconds: 120,
      turns: 6,
      turn: 1,
      price: Decimal.zero,
      startedAt: start,
      deadline: start.add(const Duration(minutes: 2)),
    );
    final order = <String>[];
    var denied = true;
    messenger.setMockMethodCallHandler(alarms, (call) async {
      if (call.method == 'pending') return {};
      if (call.method == 'schedule') {
        order.add('novo');
        if (denied) throw PlatformException(code: 'alarm');
      }
      return null;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'initialize') return true;
      if (call.method == 'pendingNotificationRequests') {
        return [
          {'id': s.alarmId, 'payload': s.payload},
        ];
      }
      if (call.method == 'cancel') order.add('remover antigo');
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(alarms, null);
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
    final alerts = NotificationService();
    await alerts.init((_) {});
    expect((await alerts.pending())[s.alarmId], s.payload);
    await expectLater(alerts.schedule(s), throwsA(isA<PlatformException>()));
    expect(order, ['novo']);
    denied = false;
    await alerts.schedule(s);
    await alerts.schedule(s);
    expect(order, ['novo', 'novo', 'remover antigo', 'novo']);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      '$platform não antecipa a virada e inclui o nome da cliente no alerta',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        final android = platform == TargetPlatform.android;
        if (android) {
          AndroidFlutterLocalNotificationsPlugin.registerWith();
        } else {
          IOSFlutterLocalNotificationsPlugin.registerWith();
        }
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final schedules = <Map<Object?, Object?>>[];
        final calls = <String>[];
        messenger.setMockMethodCallHandler(alarms, (call) async {
          calls.add(call.method);
          if (call.method == 'schedule') {
            schedules.add(call.arguments as Map<Object?, Object?>);
          }
          if (call.method == 'pending') {
            return call.arguments == true ? {7: 'maca/1/1/123'} : {};
          }
          if (call.method == 'ringing') return [7];
          return null;
        });
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'initialize') return android;
          if (call.method == 'pendingNotificationRequests') return [];
          if (call.method == 'zonedSchedule') {
            schedules.add(call.arguments as Map<Object?, Object?>);
          }
          return null;
        });
        addTearDown(() {
          messenger.setMockMethodCallHandler(alarms, null);
          messenger.setMockMethodCallHandler(channel, null);
          debugDefaultTargetPlatformOverride = null;
        });
        final alerts = NotificationService();
        await alerts.init((_) {});
        final start = DateTime.now().toUtc();
        final second = DateTime.utc(
          start.year,
          start.month,
          start.day,
          start.hour,
          start.minute + 2,
        );
        for (final fraction in [0, 1, 456789, 999999]) {
          final end = second.add(Duration(microseconds: fraction));
          final s = Session(
            id: 1,
            clientId: 8,
            bed: 2,
            seconds: 120,
            turns: 6,
            turn: 1,
            price: Decimal.zero,
            startedAt: start,
            deadline: end,
          );
          await alerts.schedule(
            s,
            clientName: 'Ana Clara',
            nextStagePresets: const [1500, 1200, 900],
          );
          final data = schedules.removeLast();
          expect(data['payload'], s.payload);
          expect(data['title'], 'Maca 2 • Ana Clara');
          expect(
            data['body'],
            'Hora de virar (1/6) — Próxima: Maca • Lado esquerdo (2 min)',
          );
          final DateTime native;
          if (android) {
            expect(data['action'], 'next');
            expect(data['label'], 'Iniciar 2m');
            expect(data['nextSeconds'], 120);
            expect(data['shorterSeconds'], 60);
            expect(data['longerSeconds'], 900);
            expect(data['shorterLabel'], '− 1m');
            expect(data['longerLabel'], '+ 15m');
            native = DateTime.fromMillisecondsSinceEpoch(
              data['at'] as int,
              isUtc: true,
            );
            expect(
              native.difference(end).inMicroseconds,
              inInclusiveRange(0, 999),
            );
          } else {
            expect(data['timeZoneName'], 'UTC');
            native = DateTime.parse(data['scheduledDateTimeISO8601'] as String);
            expect(
              native,
              fraction == 0 ? second : second.add(const Duration(seconds: 1)),
            );
          }
          expect(s.remaining(native), 0);
        }
        expect(await alerts.pending(), isEmpty);
        final active = await alerts.pending(includeRinging: true);
        expect(await alerts.ringing(), android ? {7} : null);
        await alerts.cancel(7);
        if (android) {
          expect(active[7], 'maca/1/1/123');
          expect(calls.where((c) => c == 'schedule'), hasLength(4));
          expect(calls.last, 'cancel');
        } else {
          expect(calls, isEmpty);
        }
      },
    );
  }

  test('formata todas as 6 etapas reais e calcula passos de ajuste por estágio', () {
    final start = DateTime.utc(2026, 5, 1, 10);
    const durations = [900, 1500, 600, 720, 1200, 1200];
    Session turn(int number) => Session(
      id: 1,
      bed: 3,
      clientId: 1,
      seconds: durations[number - 1],
      turns: 6,
      turn: number,
      price: Decimal.parse('80'),
      startedAt: start,
      deadline: start.add(Duration(seconds: durations[number - 1])),
      turnDurations: durations,
    );

    final expectedBodies = [
      'Hora de virar (1/6) — Próxima: Maca • Lado esquerdo (25 min)',
      'Hora de virar (2/6) — Próxima: Cadeira (sentada) • Lado direito (10 min)',
      'Hora de virar (3/6) — Próxima: Cadeira (sentada) • Lado esquerdo (12 min)',
      'Hora de virar (4/6) — Próxima: Maca (de bruços) • Lado direito (20 min)',
      'Hora de virar (5/6) — Próxima: Maca (de bruços) • Lado esquerdo (20 min)',
      'Fim do bronze (6/6) — Todas as viradas concluídas.',
    ];

    for (var i = 1; i <= 6; i++) {
      final alert = NotificationService.formatAlert(
        turn(i),
        clientName: 'Juliana',
      );
      expect(alert.title, 'Maca 3 • Juliana');
      expect(alert.body, expectedBodies[i - 1]);
    }

    // Passos da Maca (15m, 20m, 25m) e Cadeira (10m, 12m).
    expect(
      stepTurnDuration(
        currentSeconds: 900,
        stagePresets: TurnPreset.defaultMacaSeconds,
        kind: TurnPresetKind.maca,
        direction: 1,
      ),
      1200,
    );
    expect(
      stepTurnDuration(
        currentSeconds: 1500,
        stagePresets: TurnPreset.defaultMacaSeconds,
        kind: TurnPresetKind.maca,
        direction: 1,
      ),
      1800,
    );
    expect(
      stepTurnDuration(
        currentSeconds: 600,
        stagePresets: TurnPreset.defaultCadeiraSeconds,
        kind: TurnPresetKind.cadeira,
        direction: 1,
      ),
      720,
    );
    expect(
      stepTurnDuration(
        currentSeconds: 720,
        stagePresets: TurnPreset.defaultCadeiraSeconds,
        kind: TurnPresetKind.cadeira,
        direction: -1,
      ),
      600,
    );
    expect(
      stepTurnDuration(
        currentSeconds: 600,
        stagePresets: TurnPreset.defaultCadeiraSeconds,
        kind: TurnPresetKind.cadeira,
        direction: -1,
      ),
      480,
    );
    expect(formatCompactTurnDuration(1500), '25m');
    expect(formatCompactTurnDuration(600), '10m');
    expect(formatCompactTurnDuration(5400), '1h30');
  });

  test('toque do alarme lista, reproduz amostra e salva dentro do app', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <(String, Object?)>[];
    var current = <String, Object?>{
      'custom': false,
      'title': 'Argon',
      'uri': null,
    };
    messenger.setMockMethodCallHandler(alarms, (call) async {
      calls.add((call.method, call.arguments));
      switch (call.method) {
        case 'alarmSound':
          return current;
        case 'listAlarmSounds':
          return {
            'selectedUri': current['uri'],
            'defaultTitle': 'Argon',
            'items': [
              {
                'uri': 'content://media/alarm/1',
                'title': 'Alvorada',
                'category': 'alarm',
              },
              {
                'uri': 'content://media/notif/2',
                'title': 'Sino Suave',
                'category': 'notification',
              },
            ],
          };
        case 'setAlarmSound':
          final uri = call.arguments as String?;
          current = uri == null
              ? {'custom': false, 'title': 'Argon', 'uri': null}
              : {'custom': true, 'title': 'Alvorada', 'uri': uri};
          return current;
        case 'previewAlarmSound':
          return true;
        case 'stopAlarmPreview':
          return null;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(alarms, null));

    final initial = await NotificationService.alarmSound();
    expect(initial.custom, isFalse);
    expect(initial.label, 'Padrão do alarme (Argon)');

    final catalog = await NotificationService.listAlarmSounds();
    expect(catalog.defaultTitle, 'Argon');
    expect(catalog.items, hasLength(2));
    expect(catalog.items.first.title, 'Alvorada');
    expect(catalog.items.last.category, 'notification');

    expect(
      await NotificationService.previewAlarmSound(
        uri: 'content://media/alarm/1',
        useSaved: false,
      ),
      isTrue,
    );
    final chosen = await NotificationService.setAlarmSound(
      'content://media/alarm/1',
    );
    expect(chosen.custom, isTrue);
    expect(chosen.label, 'Alvorada');

    await NotificationService.stopAlarmPreview();
    expect(calls.map((c) => c.$1).toList(), [
      'alarmSound',
      'listAlarmSounds',
      'previewAlarmSound',
      'setAlarmSound',
      'stopAlarmPreview',
    ]);
    expect(calls[2].$2, {'uri': 'content://media/alarm/1'});
    expect(
      const AlarmSound(custom: false, title: '  ').label,
      'Padrão do alarme do celular',
    );
    expect(const AlarmSound(custom: true).label, 'Toque personalizado');
  });

  test('recebe evento nativo sessionsChanged e consulta syncVersion', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(alarms, (call) async {
      if (call.method == 'syncVersion') return 3;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(alarms, null));

    expect(await NotificationService.nativeSyncVersion(), 3);
    final seen = <int>[];
    void listener(int version) => seen.add(version);
    NotificationService.addSessionsChangedListener(listener);
    addTearDown(
      () => NotificationService.removeSessionsChangedListener(listener),
    );
    await messenger.handlePlatformMessage(
      alarms.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('sessionsChanged', 4),
      ),
      (_) {},
    );
    expect(seen, [4]);
  });

  test('localização pt-BR formata hora 24h e números corretamente', () {
    const loc = PtBrMaterialLocalizations();
    expect(
      loc.formatTimeOfDay(
        const TimeOfDay(hour: 0, minute: 5),
        alwaysUse24HourFormat: false,
      ),
      '00:05',
    );
    expect(
      loc.formatTimeOfDay(
        const TimeOfDay(hour: 18, minute: 30),
        alwaysUse24HourFormat: false,
      ),
      '18:30',
    );
    expect(loc.formatDecimal(1234567), '1.234.567');
    expect(loc.menuDismissLabel, 'Dispensar menu');
    expect(loc.tabLabel(tabIndex: 1, tabCount: 5), 'Guia 1 de 5');
  });
}
