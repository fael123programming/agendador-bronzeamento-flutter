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
      turns: 2,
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
      '$platform não antecipa a virada ao converter o prazo nativo',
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
            return call.arguments == true ? {5: 'maca/1/1/123'} : {};
          }
          if (call.method == 'ringing') return [5];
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
            turns: 2,
            turn: 1,
            price: Decimal.zero,
            startedAt: start,
            deadline: end,
          );
          await alerts.schedule(s);
          final data = schedules.removeLast();
          expect(data['payload'], s.payload);
          final DateTime native;
          if (android) {
            expect(data['action'], 'next');
            expect(data['label'], 'Próxima virada');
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
        expect(await alerts.ringing(), android ? {5} : null);
        await alerts.cancel(5);
        if (android) {
          expect(active[5], 'maca/1/1/123');
          expect(calls.where((c) => c == 'schedule'), hasLength(4));
          expect(calls.last, 'cancel');
        } else {
          expect(calls, isEmpty);
        }
      },
    );
  }

  test('toque do alarme consulta, seleciona e testa via canal nativo', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    var picked = <String, Object?>{'custom': false, 'title': 'Argon'};
    messenger.setMockMethodCallHandler(alarms, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'alarmSound':
          return picked;
        case 'pickAlarmSound':
          picked = {'custom': true, 'title': 'Alvorada'};
          return picked;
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

    final chosen = await NotificationService.pickAlarmSound();
    expect(chosen?.custom, isTrue);
    expect(chosen?.label, 'Alvorada');

    expect(await NotificationService.previewAlarmSound(), isTrue);
    await NotificationService.stopAlarmPreview();
    expect(calls, [
      'alarmSound',
      'pickAlarmSound',
      'previewAlarmSound',
      'stopAlarmPreview',
    ]);
    expect(
      const AlarmSound(custom: false, title: '  ').label,
      'Padrão do alarme do celular',
    );
    expect(const AlarmSound(custom: true).label, 'Toque personalizado');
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
