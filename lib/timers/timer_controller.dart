import 'dart:async';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class TimerController extends GetxController with WidgetsBindingObserver {
  TimerController(this.alerts, this.history, {this.clock = DateTime.now});

  final Alerts alerts;
  final BronzeController history;
  final DateTime Function() clock;
  final _db = DatabaseHelper();
  final sessions = <Session>[].obs;
  final warning = RxnString();
  late final now = clock().obs;

  /// Só avisa quando o dia muda, para telas que não precisam de cada segundo.
  late final today = DateUtils.dateOnly(clock()).obs;

  Timer? _tick;
  bool _visible = true;
  int _lastSyncVersion = 0;
  late Future<void> _tail = Future.value();

  // Toques no cartão, respostas de notificação e retomadas podem coincidir.
  Future<T> _serialize<T>(Future<T> Function() task) {
    final work = _tail.then((_) => task());
    _tail = work.then<void>((_) {}, onError: (Object _) {});
    return work;
  }

  bool busy(int id) => sessions.any((s) => s.clientId == id);
  bool usingPackage(int packageId) =>
      sessions.any((s) => s.packageId == packageId);

  String? _clientName(int clientId) => Get.isRegistered<ClientController>()
      ? Get.find<ClientController>().findById(clientId)?.name.trim()
      : null;

  List<int>? _nextStagePresets(Session session) {
    final next = session.nextStep;
    if (next == null || !Get.isRegistered<TurnPresetController>()) return null;
    final items = Get.find<TurnPresetController>()
        .forKind(next.presetKind)
        .map((preset) => preset.seconds)
        .toList();
    return items.isEmpty ? null : items;
  }

  Future<void> _scheduleAlert(Session session) => alerts.schedule(
    session,
    clientName: _clientName(session.clientId),
    nextStagePresets: _nextStagePresets(session),
  );

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    if (alerts is NotificationService) {
      NotificationService.addSessionsChangedListener(_onNativeSessionsChanged);
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    if (alerts is NotificationService) {
      NotificationService.removeSessionsChangedListener(
        _onNativeSessionsChanged,
      );
    }
    _tick?.cancel();
    super.onClose();
  }

  void _onNativeSessionsChanged(int version) {
    if (version > _lastSyncVersion) _lastSyncVersion = version;
    unawaited(syncFromNative());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    _refresh();
    if (!_visible) return;
    if (alerts is NotificationService) {
      unawaited(_resumeNative());
    } else if (sessions.isNotEmpty || warning.value != null) {
      // A remoção do último aviso pode falhar mesmo depois de salvar o bronze.
      unawaited(reconcile());
    }
  }

  Future<void> _resumeNative() async {
    var version = _lastSyncVersion;
    try {
      version = await NotificationService.nativeSyncVersion();
    } catch (_) {
      // Se a consulta falhar, siga com a reconciliação padrão.
    }
    if (version > _lastSyncVersion) {
      _lastSyncVersion = version;
      await syncFromNative();
    } else if (sessions.isNotEmpty || warning.value != null) {
      await reconcile();
    }
  }

  // O relógio da interface nunca entrega notificações nem contabiliza viradas.
  void _refresh() {
    _tick?.cancel();
    if (isClosed) return;
    final time = now.value = clock();
    today.value = DateUtils.dateOnly(time);
    if (!_visible) return;
    int? next;
    for (final s in sessions) {
      final us = s.deadline?.difference(time).inMicroseconds ?? 0;
      if (us <= 0) continue;
      final delay = (us - 1) % 1000000 + 1;
      if (next == null || delay < next) next = delay;
    }
    if (next != null) {
      // Timer trunca frações de milissegundo. Evite ciclos de duração zero.
      _tick = Timer(Duration(milliseconds: (next + 999) ~/ 1000), _refresh);
    }
  }

  Future<void> restore() => _serialize(() async {
    if (alerts is NotificationService) {
      try {
        _lastSyncVersion = await NotificationService.nativeSyncVersion();
      } catch (_) {}
    }
    sessions.assignAll(await _db.sessions());
    _refresh();
    await _reconcile(rearm: true);
  });

  /// Recarrega macas e histórico após confirmação executada em segundo plano
  /// pela barra de notificações com a tela bloqueada.
  Future<void> syncFromNative() => _serialize(() async {
    if (Get.isRegistered<ClientController>()) {
      await Get.find<ClientController>().fetch();
    }
    if (Get.isRegistered<PackageController>()) {
      await Get.find<PackageController>().fetch();
    }
    await history.fetch();
    sessions.assignAll(await _db.sessions());
    _refresh();
    await _reconcile();
  });

  Future<void> reconcile({bool rearm = false, bool request = false}) =>
      _serialize(() => _reconcile(rearm: rearm, request: request));

  Future<Set<int>?> _ringing() async {
    final service = alerts;
    if (service is RepeatingAlerts) return service.ringing();
    return null;
  }

  Future<void> _reconcile({bool rearm = false, bool request = false}) async {
    Object? failure;
    Map<int, String?> pending = const {};
    try {
      final service = alerts;
      pending = service is RepeatingAlerts
          ? await service.pending(includeRinging: true)
          : await service.pending();
    } catch (error) {
      // Sem inventário, os mesmos IDs permitem repor os alarmes das macas.
      failure = error;
    }
    final active = {
      for (final s in sessions)
        if (s.deadline != null) s.alarmId: s.payload,
    };
    for (final entry in pending.entries) {
      if (entry.value?.startsWith('maca/') == true &&
          active[entry.key] != entry.value) {
        try {
          await alerts.cancel(entry.key);
        } catch (error) {
          failure ??= error;
        }
      }
    }
    final time = clock();
    final due = sessions.where(
      (s) => s.deadline != null && s.remaining(time) == 0,
    );
    Set<int>? ringing;
    if (due.isNotEmpty) {
      try {
        ringing = await _ringing();
      } catch (error) {
        failure ??= error;
      }
    }
    final missing = {
      if (ringing != null)
        for (final s in due)
          if (!ringing.contains(s.alarmId)) s.alarmId,
    };
    if (request ||
        missing.isNotEmpty ||
        sessions.any((s) => s.remaining(time) > 0)) {
      try {
        await alerts.check(request: request);
        for (final s in sessions) {
          final needsRepair =
              rearm || warning.value != null || pending[s.alarmId] != s.payload;
          if (!missing.contains(s.alarmId) &&
              !(needsRepair && s.remaining(time) > 0)) {
            continue;
          }
          try {
            await _scheduleAlert(s);
          } catch (error) {
            failure ??= error;
          }
        }
      } catch (error) {
        failure = error;
      }
    }
    warning.value = failure == null ? null : describe(failure);
    _refresh();
  }

  static String describe(Object error) => error is AlertProblem
      ? error.message
      : 'Não foi possível confirmar o alarme. Verifique as permissões e tente novamente.';

  Future<Session> _arm(Session session) async {
    Session? scheduled;
    try {
      final saved = await _db.arm(session, (s) async {
        scheduled = s;
        await _scheduleAlert(s);
      });
      return saved;
    } catch (_) {
      if (scheduled != null) await _cleanUp(scheduled!);
      rethrow;
    }
  }

  Future<void> _cleanUp(Session s) async {
    try {
      await alerts.cancel(s.alarmId);
    } catch (_) {
      warning.value =
          'Não foi possível remover um alerta antigo. Tente novamente.';
    }
  }

  Future<void> start(int clientId, Config config, {int? packageId}) =>
      _serialize(() async {
        if (!config.valid) {
          throw const AlertProblem('Confira a duração, as viradas e o preço.');
        }
        if (busy(clientId)) {
          throw const AlertProblem('Esta cliente já está em uma maca.');
        }
        if (packageId != null && Get.isRegistered<PackageController>()) {
          final pkg = Get.find<PackageController>().findById(packageId);
          if (pkg == null || pkg.clientId != clientId || !pkg.isActive) {
            throw const AlertProblem(
              'O pacote selecionado não tem bronzes disponíveis.',
            );
          }
        }
        await alerts.check(request: true);
        var bed = 1;
        while (sessions.any((s) => s.bed == bed)) {
          bed++;
        }
        final time = clock();
        final durations = config.durations;
        final firstSeconds = durations.first;
        final session = await _arm(
          Session(
            id: 0,
            bed: bed,
            clientId: clientId,
            seconds: firstSeconds,
            turns: config.turnArounds,
            price: packageId != null ? Decimal.zero : config.price,
            startedAt: time,
            turn: 1,
            deadline: time.toUtc().add(Duration(seconds: firstSeconds)),
            turnDurations: durations,
            packageId: packageId,
          ),
        );
        sessions.add(session);
        sessions.sort((a, b) => a.bed.compareTo(b.bed));
        _refresh();
      });

  Future<void> stop(Session s, {required bool discard}) => _serialize(() async {
    final index = sessions.indexOf(s);
    if (index < 0 || (!discard && s.remaining(clock()) == 0)) return;
    try {
      await alerts.cancel(s.alarmId);
      await _db.stop(s, discard: discard);
    } catch (_) {
      try {
        if (s.remaining(clock()) > 0 ||
            (s.deadline != null &&
                (await _ringing())?.contains(s.alarmId) == false)) {
          await alerts.check(request: false);
          await _scheduleAlert(s);
        }
      } catch (error) {
        warning.value = describe(error);
      }
      rethrow;
    }
    if (discard) {
      sessions.removeAt(index);
    } else {
      sessions[index] = s.withTurn(s.turn, null);
    }
    _refresh();
  });

  Future<void> updateTurnDuration(
    Session s,
    int targetTurn,
    int newSeconds,
  ) => _serialize(() async {
    if (newSeconds < 1 || newSeconds > 86399) {
      throw const AlertProblem('Informe um tempo válido para a virada.');
    }
    final index = sessions.indexWhere((x) => x.id == s.id && x.turn == s.turn);
    if (index < 0) return;
    final current = sessions[index];
    if (targetTurn <= current.turn || targetTurn > current.turns) return;
    if (current.durationForTurn(targetTurn) == newSeconds) return;
    final updated = current.withTurnDuration(targetTurn, newSeconds);
    final isUpcomingAlarm =
        updated.deadline != null &&
        targetTurn == updated.turn + 1 &&
        updated.remaining(clock()) > 0;
    await _db.updateSession(updated, (saved) async {
      if (isUpcomingAlarm) {
        await _scheduleAlert(saved);
      }
    });
    sessions[index] = updated;
    if (!isUpcomingAlarm &&
        updated.deadline != null &&
        targetTurn == updated.turn + 1) {
      try {
        final ringing = await _ringing();
        if (ringing != null && ringing.contains(updated.alarmId)) {
          await _scheduleAlert(updated);
        }
      } catch (_) {
        // O novo tempo já foi salvo no banco; falha ao atualizar o banner
        // em andamento não deve desfazer nem bloquear o ajuste feito no app.
      }
    }
    _refresh();
  });

  Future<void> adjustCurrentTurn(Session s, int newRemainingSeconds) =>
      _serialize(() async {
        if (newRemainingSeconds < 1 || newRemainingSeconds > 86399) {
          throw const AlertProblem('Informe um tempo válido para a virada.');
        }
        final index = sessions.indexWhere(
          (x) => x.id == s.id && x.turn == s.turn,
        );
        if (index < 0) return;
        final current = sessions[index];
        if (current.deadline == null) return;
        await alerts.check(request: true);
        final time = clock();
        final elapsed = (current.seconds - current.remaining(time)).clamp(
          0,
          86399,
        );
        final newTotalSeconds = (elapsed + newRemainingSeconds).clamp(
          newRemainingSeconds,
          86399,
        );
        final updated = current.withDeadline(
          time.toUtc().add(Duration(seconds: newRemainingSeconds)),
          turnSeconds: newTotalSeconds,
        );
        await _db.updateSession(updated, _scheduleAlert);
        sessions[index] = updated;
        _refresh();
      });

  Future<void> advance(Session s, {int? nextSeconds}) =>
      _serialize(() => _advance(s, nextSeconds: nextSeconds));

  Future<void> _advance(Session s, {int? nextSeconds}) async {
    final index = sessions.indexOf(s);
    if (index < 0 || s.remaining(clock()) > 0) return;
    if (s.last) {
      final item = await _db.finish(s);
      sessions.removeAt(index);
      history.recorded(item);
      if (item.packageId != null &&
          item.packageSeq != null &&
          Get.isRegistered<PackageController>()) {
        Get.find<PackageController>().consumed(item.packageId!);
      }
    } else {
      final chosen = nextSeconds ?? s.durationForTurn(s.turn + 1);
      if (chosen < 1 || chosen > 86399) {
        throw const AlertProblem('Informe um tempo válido para a virada.');
      }
      await alerts.check(request: true);
      final next = s.withTurn(
        s.turn + 1,
        clock().toUtc().add(Duration(seconds: chosen)),
        turnSeconds: chosen,
      );
      sessions[index] = await _arm(next);
    }
    _refresh();
    await _cleanUp(s);
  }

  Future<void> respond(int? id, String? payload, String? action) =>
      _serialize(() async {
        for (final s in sessions) {
          if (s.alarmId == id &&
              s.payload == payload &&
              s.action == action &&
              s.deadline != null) {
            try {
              await _advance(s);
            } catch (error) {
              warning.value = describe(error);
            }
            return;
          }
        }
      });
}
