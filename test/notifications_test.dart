import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');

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
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'initialize') return android;
          if (call.method == 'pendingNotificationRequests') return [];
          if (call.method == 'zonedSchedule') {
            schedules.add(call.arguments as Map<Object?, Object?>);
          }
          return null;
        });
        addTearDown(() {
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
          expect(data['timeZoneName'], 'UTC');
          expect(data['payload'], s.payload);
          final date = android
              ? "${data['scheduledDateTime']}Z"
              : data['scheduledDateTimeISO8601'] as String;
          final native = DateTime.parse(date);
          expect(
            native,
            fraction == 0 ? second : second.add(const Duration(seconds: 1)),
          );
          expect(s.remaining(native), 0);
        }
      },
    );
  }
}
