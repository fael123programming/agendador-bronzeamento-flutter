import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class AlertProblem implements Exception {
  const AlertProblem(this.message);
  final String message;
}

class AlarmSound {
  const AlarmSound({required this.custom, this.title});
  final bool custom;
  final String? title;

  String get label {
    final name = title?.trim();
    if (custom) {
      return (name == null || name.isEmpty) ? 'Toque personalizado' : name;
    }
    return (name == null || name.isEmpty)
        ? 'Padrão do alarme do celular'
        : 'Padrão do alarme ($name)';
  }

  static AlarmSound fromMap(Map<Object?, Object?> map) => AlarmSound(
    custom: map['custom'] == true,
    title: map['title'] as String?,
  );
}

abstract interface class Alerts {
  Future<void> check({required bool request});
  Future<void> schedule(Session session);
  Future<void> cancel(int id);
  Future<Map<int, String?>> pending();
}

// Uma notificação pontual já entregue não deve ser repetida na retomada.
abstract interface class RepeatingAlerts implements Alerts {
  @override
  Future<Map<int, String?>> pending({bool includeRinging = false});

  /// null indica que a plataforma só emite avisos pontuais.
  Future<Set<int>?> ringing();
}

class NotificationService implements RepeatingAlerts {
  static const _alarms = MethodChannel('fabi_bronze/alarms');
  static const _channel = AndroidNotificationChannel(
    'viradas_v1',
    'Temporizadores das macas',
    description: 'Fim de cada virada e do bronze',
    importance: Importance.max,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );
  final _plugin = FlutterLocalNotificationsPlugin();
  final _legacyIds = <int>{};
  bool _initialized = false;
  late void Function(NotificationResponse) _onTap;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<NotificationResponse?> init(
    void Function(NotificationResponse) onTap,
  ) async {
    _onTap = onTap;
    await _initialize();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp == true
        ? launch?.notificationResponse
        : null;
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    DarwinNotificationCategory category(String action, String title) =>
        DarwinNotificationCategory(
          action,
          actions: [
            DarwinNotificationAction.plain(
              action,
              title,
              options: {DarwinNotificationActionOption.foreground},
            ),
          ],
        );
    final ready = await _plugin.initialize(
      InitializationSettings(
        android: const AndroidInitializationSettings('ic_stat_wb_sunny'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            category('next', 'Próxima virada'),
            category('finish', 'Salvar bronze'),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: _onTap,
    );
    // No iOS, initialize retorna false quando a solicitação fica para o início da maca.
    if (_android != null && ready != true) {
      throw const AlertProblem(
        'O sistema não conseguiu iniciar os alertas das macas.',
      );
    }
    await _android?.createNotificationChannel(_channel);
    _initialized = true;
  }

  @override
  Future<void> check({required bool request}) async {
    await _initialize();
    const denied = AlertProblem(
      'Ative as notificações com som para o Fabi Bronze nos ajustes do celular.',
    );
    final android = _android;
    if (android != null) {
      if (await android.areNotificationsEnabled() != true &&
          (!request ||
              await android.requestNotificationsPermission() != true)) {
        throw denied;
      }
      final channels = await android.getNotificationChannels();
      if (channels != null &&
          channels.any(
            (c) =>
                c.id == _channel.id &&
                (!c.playSound ||
                    c.importance.value < Importance.defaultImportance.value),
          )) {
        throw const AlertProblem(
          'Ative o som do canal “Temporizadores das macas” nas notificações do Fabi Bronze.',
        );
      }
      if (await android.canScheduleExactNotifications() != true &&
          (!request || await android.requestExactAlarmsPermission() != true)) {
        throw const AlertProblem(
          'Permita “Alarmes e lembretes” para o Fabi Bronze nos ajustes do Android.',
        );
      }
      return;
    }
    final ios = _ios;
    if (ios == null) {
      throw const AlertProblem('Os alertas das macas exigem Android ou iOS.');
    }
    if (request) await ios.requestPermissions(alert: true, sound: true);
    final settings = await ios.checkPermissions();
    if (settings == null ||
        !settings.isEnabled ||
        !settings.isSoundEnabled ||
        !settings.isAlertEnabled) {
      throw denied;
    }
  }

  @override
  Future<void> schedule(Session session) async {
    final title =
        'Maca ${session.bed} • ${session.last ? "Fim do bronze" : "Hora de virar"}';
    final body = 'Virada ${session.turn} de ${session.turns} concluída.';
    final end = session.deadline!.toUtc();
    if (_android != null) {
      await _alarms.invokeMethod<void>('schedule', {
        'id': session.alarmId,
        'at': (end.microsecondsSinceEpoch + 999) ~/ 1000,
        'payload': session.payload,
        'title': title,
        'body': body,
        'action': session.action,
        'label': session.actionLabel,
      });
      // O plugin também apaga o aviso visível com esse ID. Só o use na
      // migração e mantenha o agendamento antigo se o Android rejeitar o novo.
      if (_legacyIds.contains(session.alarmId)) {
        await _plugin.cancel(session.alarmId);
        _legacyIds.remove(session.alarmId);
      }
      return;
    }
    if (_ios != null) {
      final alarms = await pending();
      if (alarms.length >= 64 && !alarms.containsKey(session.alarmId)) {
        throw const AlertProblem(
          'O iPhone atingiu o limite de alertas agendados.',
        );
      }
    }
    final details = NotificationDetails(
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
        categoryIdentifier: session.action,
      ),
    );
    if (!end.isAfter(DateTime.now())) {
      await _plugin.show(
        session.alarmId,
        title,
        body,
        details,
        payload: session.payload,
      );
      return;
    }
    // O gatilho de calendário do iOS tem precisão de segundos. Nunca antecipe.
    final scheduled = end.millisecond == 0 && end.microsecond == 0
        ? end
        : DateTime.utc(
            end.year,
            end.month,
            end.day,
            end.hour,
            end.minute,
            end.second + 1,
          );
    await _plugin.zonedSchedule(
      session.alarmId,
      title,
      body,
      tz.TZDateTime.from(scheduled, tz.UTC),
      details,
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      payload: session.payload,
    );
  }

  @override
  Future<Map<int, String?>> pending({bool includeRinging = false}) async {
    await _initialize();
    final requests = await _plugin.pendingNotificationRequests();
    final result = {
      for (final notification in requests)
        notification.id: notification.payload,
    };
    if (_android != null) {
      _legacyIds
        ..clear()
        ..addAll(result.keys);
      final alarms = await _alarms.invokeMapMethod<int, String>(
        'pending',
        includeRinging,
      );
      if (alarms == null) throw StateError('Serviço de alarmes indisponível');
      result.addAll(alarms);
    }
    return result;
  }

  @override
  Future<Set<int>?> ringing() async {
    if (_android == null) return null;
    final ids = await _alarms.invokeListMethod<int>('ringing');
    if (ids == null) throw StateError('Serviço de alarmes indisponível');
    return ids.toSet();
  }

  static Future<AlarmSound> alarmSound() async {
    try {
      final raw = await _alarms.invokeMapMethod<Object?, Object?>('alarmSound');
      return raw == null
          ? const AlarmSound(custom: false)
          : AlarmSound.fromMap(raw);
    } on MissingPluginException {
      return const AlarmSound(custom: false);
    }
  }

  static Future<AlarmSound?> pickAlarmSound() async {
    final raw = await _alarms.invokeMapMethod<Object?, Object?>(
      'pickAlarmSound',
    );
    return raw == null ? null : AlarmSound.fromMap(raw);
  }

  static Future<bool> previewAlarmSound() async {
    try {
      return await _alarms.invokeMethod<bool>('previewAlarmSound') == true;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> stopAlarmPreview() async {
    try {
      await _alarms.invokeMethod<void>('stopAlarmPreview');
    } on MissingPluginException {
      return;
    }
  }

  static void setPreviewEndedHandler(void Function()? onEnded) {
    _alarms.setMethodCallHandler(
      onEnded == null
          ? null
          : (call) async {
              if (call.method == 'previewEnded') onEnded();
            },
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (_android != null) await _alarms.invokeMethod<void>('cancel', id);
    await _plugin.cancel(id);
    _legacyIds.remove(id);
  }
}
