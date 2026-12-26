import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class AlertProblem implements Exception {
  const AlertProblem(this.message);
  final String message;
}

class AlarmSound {
  const AlarmSound({required this.custom, this.title, this.uri});
  final bool custom;
  final String? title;
  final String? uri;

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
    uri: map['uri'] as String?,
  );
}

class AlarmSoundOption {
  const AlarmSoundOption({
    required this.uri,
    required this.title,
    required this.category,
  });

  final String uri;
  final String title;
  final String category;

  static AlarmSoundOption? fromMap(Map<Object?, Object?> map) {
    final uri = (map['uri'] as String?)?.trim();
    final title = (map['title'] as String?)?.trim();
    if (uri == null || uri.isEmpty || title == null || title.isEmpty) {
      return null;
    }
    final category = (map['category'] as String?) == 'notification'
        ? 'notification'
        : 'alarm';
    return AlarmSoundOption(uri: uri, title: title, category: category);
  }
}

class AlarmSoundCatalog {
  const AlarmSoundCatalog({
    this.selectedUri,
    this.defaultTitle,
    required this.items,
  });

  final String? selectedUri;
  final String? defaultTitle;
  final List<AlarmSoundOption> items;

  static AlarmSoundCatalog fromMap(Map<Object?, Object?> map) {
    final rawItems = map['items'] as List<Object?>? ?? const [];
    final items = <AlarmSoundOption>[];
    for (final entry in rawItems) {
      if (entry is Map<Object?, Object?>) {
        final option = AlarmSoundOption.fromMap(entry);
        if (option != null) items.add(option);
      }
    }
    final selected = (map['selectedUri'] as String?)?.trim();
    final defaultTitle = (map['defaultTitle'] as String?)?.trim();
    return AlarmSoundCatalog(
      selectedUri: (selected == null || selected.isEmpty) ? null : selected,
      defaultTitle:
          (defaultTitle == null || defaultTitle.isEmpty) ? null : defaultTitle,
      items: items,
    );
  }
}

abstract interface class Alerts {
  Future<void> check({required bool request});
  Future<void> schedule(
    Session session, {
    String? clientName,
    List<int>? nextStagePresets,
  });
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
  static final _previewEndedListeners = <void Function()>{};
  static final _sessionsChangedListeners = <void Function(int)>{};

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

  static ({String title, String body}) formatAlert(
    Session session, {
    String? clientName,
  }) {
    final cleanName = clientName?.trim();
    final hasName = cleanName != null && cleanName.isNotEmpty;
    final status = session.last ? 'Fim do bronze' : 'Hora de virar';
    final title = hasName
        ? 'Maca ${session.bed} • $cleanName'
        : 'Maca ${session.bed} • $status';
    final next = session.nextStep;
    final nextSeconds = session.nextTurnSeconds;
    final String body;
    if (session.last) {
      body = hasName
          ? 'Fim do bronze (${session.turn}/${session.turns}) — Todas as viradas concluídas.'
          : 'Virada ${session.turn} de ${session.turns} concluída.';
    } else if (next != null) {
      final durationSuffix = nextSeconds != null
          ? ' (${formatTurnDuration(nextSeconds)})'
          : '';
      body = hasName
          ? 'Hora de virar (${session.turn}/${session.turns}) — Próxima: ${next.label}$durationSuffix'
          : 'Virada ${session.turn} de ${session.turns} concluída — Próxima: ${next.label}$durationSuffix';
    } else {
      body = hasName
          ? 'Hora de virar (${session.turn}/${session.turns}).'
          : 'Virada ${session.turn} de ${session.turns} concluída.';
    }
    return (title: title, body: body);
  }

  @override
  Future<void> schedule(
    Session session, {
    String? clientName,
    List<int>? nextStagePresets,
  }) async {
    final content = formatAlert(session, clientName: clientName);
    final title = content.title;
    final body = content.body;
    final end = session.deadline!.toUtc();
    if (_android != null) {
      String label = session.actionLabel;
      int? nextSeconds;
      int? shorterSeconds;
      int? longerSeconds;
      String? shorterLabel;
      String? longerLabel;
      if (!session.last) {
        final plannedNext = session.nextTurnSeconds ?? session.seconds;
        nextSeconds = plannedNext;
        label = 'Iniciar ${formatCompactTurnDuration(plannedNext)}';
        final nextKind = session.nextStep?.presetKind ?? TurnPresetKind.maca;
        final stagePresets =
            nextStagePresets ??
            (nextKind == TurnPresetKind.cadeira
                ? TurnPreset.defaultCadeiraSeconds
                : TurnPreset.defaultMacaSeconds);
        final shorter = stepTurnDuration(
          currentSeconds: plannedNext,
          stagePresets: stagePresets,
          kind: nextKind,
          direction: -1,
        );
        final longer = stepTurnDuration(
          currentSeconds: plannedNext,
          stagePresets: stagePresets,
          kind: nextKind,
          direction: 1,
        );
        if (shorter < plannedNext) {
          shorterSeconds = shorter;
          shorterLabel = '− ${formatCompactTurnDuration(shorter)}';
        }
        if (longer > plannedNext) {
          longerSeconds = longer;
          longerLabel = '+ ${formatCompactTurnDuration(longer)}';
        }
      }
      await _alarms.invokeMethod<void>('schedule', {
        'id': session.alarmId,
        'at': (end.microsecondsSinceEpoch + 999) ~/ 1000,
        'payload': session.payload,
        'title': title,
        'body': body,
        'action': session.action,
        'label': label,
        if (nextSeconds != null) 'nextSeconds': nextSeconds,
        if (shorterSeconds != null) 'shorterSeconds': shorterSeconds,
        if (longerSeconds != null) 'longerSeconds': longerSeconds,
        if (shorterLabel != null) 'shorterLabel': shorterLabel,
        if (longerLabel != null) 'longerLabel': longerLabel,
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

  static Future<AlarmSoundCatalog> listAlarmSounds() async {
    try {
      final raw = await _alarms.invokeMapMethod<Object?, Object?>(
        'listAlarmSounds',
      );
      return raw == null
          ? const AlarmSoundCatalog(items: [])
          : AlarmSoundCatalog.fromMap(raw);
    } on MissingPluginException {
      return const AlarmSoundCatalog(items: []);
    }
  }

  static Future<AlarmSound> setAlarmSound(String? uri) async {
    final raw = await _alarms.invokeMapMethod<Object?, Object?>(
      'setAlarmSound',
      uri,
    );
    return raw == null
        ? const AlarmSound(custom: false)
        : AlarmSound.fromMap(raw);
  }

  static Future<bool> previewAlarmSound({
    String? uri,
    bool useSaved = true,
  }) async {
    try {
      final args = useSaved ? null : {'uri': uri};
      return await _alarms.invokeMethod<bool>('previewAlarmSound', args) ==
          true;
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

  static Future<int> nativeSyncVersion() async {
    try {
      return await _alarms.invokeMethod<int>('syncVersion') ?? 0;
    } on MissingPluginException {
      return 0;
    }
  }

  static Future<void> _handleAlarmsCallback(MethodCall call) async {
    if (call.method == 'previewEnded') {
      for (final listener in List<void Function()>.of(_previewEndedListeners)) {
        listener();
      }
    } else if (call.method == 'sessionsChanged') {
      final version = call.arguments as int? ?? 0;
      for (final listener in List<void Function(int)>.of(
        _sessionsChangedListeners,
      )) {
        listener(version);
      }
    }
  }

  static void _syncAlarmsCallback() {
    final active =
        _previewEndedListeners.isNotEmpty ||
        _sessionsChangedListeners.isNotEmpty;
    _alarms.setMethodCallHandler(active ? _handleAlarmsCallback : null);
  }

  static void addPreviewEndedListener(void Function() listener) {
    _previewEndedListeners.add(listener);
    _syncAlarmsCallback();
  }

  static void removePreviewEndedListener(void Function() listener) {
    _previewEndedListeners.remove(listener);
    _syncAlarmsCallback();
  }

  static void addSessionsChangedListener(void Function(int) listener) {
    _sessionsChangedListeners.add(listener);
    _syncAlarmsCallback();
  }

  static void removeSessionsChangedListener(void Function(int) listener) {
    _sessionsChangedListeners.remove(listener);
    _syncAlarmsCallback();
  }

  @override
  Future<void> cancel(int id) async {
    if (_android != null) await _alarms.invokeMethod<void>('cancel', id);
    await _plugin.cancel(id);
    _legacyIds.remove(id);
  }
}
