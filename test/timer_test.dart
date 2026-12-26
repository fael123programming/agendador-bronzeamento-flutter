import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'support.dart';

void main() {
  setupSqlite();
  late Fixture f;
  setUp(() async {
    f = Fixture();
    await f.init();
    await f.clients.save(newClient('Ana'));
    await f.clients.save(newClient('Bia'));
  });
  tearDown(() => f.dispose());

  test(
    'consulta indisponível tenta repor alarmes sem ignorar a permissão',
    () async {
      await f.timers.start(1, defaults());
      final s = f.timers.sessions.single;
      f.alerts.scheduled.clear();
      f.alerts.failPending = true;
      f.alerts.denied = true;
      await f.timers.reconcile();
      expect(f.alerts.scheduled, isEmpty);
      expect(f.timers.warning.value, 'Sem permissão');
      f.alerts.denied = false;
      await f.timers.reconcile();
      expect(f.alerts.scheduled[s.alarmId], s);
      expect(f.timers.warning.value, isNotNull);
      f.alerts.failPending = false;
      await f.timers.reconcile();
      expect(f.timers.warning.value, isNull);
    },
  );

  test('falha de uma maca não impede a recuperação das demais', () async {
    await f.timers.start(1, defaults());
    await f.timers.start(2, defaults());
    final first = f.timers.sessions.first;
    final second = f.timers.sessions.last;
    f.alerts.scheduled.clear();
    f.alerts.failScheduleId = first.alarmId;
    await f.timers.reconcile();
    expect(f.alerts.scheduled.keys, [second.alarmId]);
    expect(f.timers.warning.value, isNotNull);
    f.alerts.failScheduleId = null;
    await f.timers.reconcile();
    expect(f.alerts.scheduled, hasLength(2));
    expect(f.timers.warning.value, isNull);
  });

  test('falha ao remover órfão não bloqueia um alarme necessário', () async {
    await f.timers.start(1, defaults());
    final s = f.timers.sessions.single;
    final orphan = s.withTurn(2, s.deadline);
    f.alerts.scheduled
      ..clear()
      ..[orphan.alarmId] = orphan;
    f.alerts.failCancelId = orphan.alarmId;
    await f.timers.reconcile();
    expect(f.alerts.scheduled[s.alarmId], s);
    expect(f.timers.warning.value, isNotNull);
  });

  test('ação recebida durante a restauração é processada uma vez', () async {
    await f.timers.start(1, defaults(turns: 1));
    final s = f.timers.sessions.single;
    f.time = s.deadline!;
    f.timers.sessions.clear();
    await Future.wait([
      f.timers.restore(),
      f.timers.respond(s.alarmId, s.payload, s.action),
      f.timers.respond(s.alarmId, s.payload, s.action),
    ]);
    expect(f.history.bronzes, hasLength(1));
    expect(await f.db.sessions(), isEmpty);
  });

  test(
    'avisa se a persistência falhar e o alarme não for recuperado',
    () async {
      await f.timers.start(1, defaults());
      final s = f.timers.sessions.single;
      await (await f.db.database).execute("""
      CREATE TRIGGER falha BEFORE DELETE ON ActiveSession
      BEGIN SELECT RAISE(ABORT, 'falha de escrita'); END
    """);
      f.alerts.failScheduleId = s.alarmId;
      await expectLater(
        f.timers.stop(s, discard: true),
        throwsA(isA<DatabaseException>()),
      );
      expect(f.timers.warning.value, isNotNull);
      expect(await f.db.sessions(), hasLength(1));
      f.alerts.failScheduleId = null;
      await f.timers.reconcile();
      expect(f.alerts.scheduled[s.alarmId], s);
    },
  );

  test(
    'exibe o tempo inicial, arredonda para cima e encerra no instante exato',
    () async {
      await f.timers.start(1, defaults());
      final s = f.timers.sessions.single;
      expect(s.remaining(f.time), 10);
      expect(s.remaining(f.time.add(const Duration(milliseconds: 1))), 10);
      expect(s.remaining(f.time.add(const Duration(milliseconds: 9999))), 1);
      expect(s.remaining(f.time.add(const Duration(seconds: 10))), 0);
      expect(f.alerts.scheduled[s.alarmId]!.deadline, s.deadline);
      expect(s.deadline!.toLocal().month, 3);
    },
  );

  test('ao reabrir, recupera só o toque perdido das macas vencidas', () async {
    await f.timers.start(1, defaults());
    await f.timers.start(2, defaults());
    final first = f.timers.sessions.first;
    final other = f.timers.sessions.last;
    f.time = first.deadline!;
    f.alerts.scheduled.remove(first.alarmId);
    await f.reopen();
    expect(f.alerts.scheduled[first.alarmId]?.payload, first.payload);
    expect(f.alerts.scheduled[other.alarmId], same(other));
    expect(f.alerts.calls, 3);
    expect(f.history.bronzes, isEmpty);
    await f.timers.reconcile();
    expect(f.alerts.calls, 3);
  });

  test('um registro persistido não comprova que ainda há som', () async {
    await f.timers.start(1, defaults());
    final s = f.timers.sessions.single;
    f.time = s.deadline!;
    f.alerts.silent.add(s.alarmId);
    f.alerts.denied = true;
    await f.timers.reconcile();
    expect(f.timers.warning.value, 'Sem permissão');
    expect(f.alerts.calls, 1);
    f.alerts.denied = false;
    await f.timers.reconcile(request: true);
    expect(f.alerts.calls, 2);
    expect(f.alerts.silent, isEmpty);
    expect(f.timers.warning.value, isNull);
    await f.timers.reconcile();
    expect(f.alerts.calls, 2);
  });

  test(
    'avisos pontuais e viradas encerradas à mão não voltam a tocar',
    () async {
      await f.timers.start(1, defaults());
      await f.timers.stop(f.timers.sessions.single, discard: false);
      await f.reopen();
      expect(f.alerts.scheduled, isEmpty);
      f.alerts.repeating = false;
      await f.timers.start(2, defaults());
      f.time = f.timers.sessions.last.deadline!;
      f.alerts.scheduled.clear();
      await f.reopen();
      expect(f.alerts.scheduled, isEmpty);
      expect(f.alerts.calls, 2);
    },
  );

  test(
    'falha ao descartar a maca vencida não pode silenciar o alarme',
    () async {
      await f.timers.start(1, defaults());
      final s = f.timers.sessions.single;
      f.time = s.deadline!;
      await (await f.db.database).execute("""
      CREATE TRIGGER falha BEFORE DELETE ON ActiveSession
      BEGIN SELECT RAISE(ABORT, 'falha de escrita'); END
    """);
      await expectLater(
        f.timers.stop(s, discard: true),
        throwsA(isA<DatabaseException>()),
      );
      expect((await f.db.sessions()).single.payload, s.payload);
      expect(f.alerts.scheduled[s.alarmId]?.payload, s.payload);
    },
  );

  test('falha parcial do cancelamento não deixa a maca sem alerta', () async {
    await f.timers.start(1, defaults());
    final s = f.timers.sessions.single;
    f.alerts.failAfterCancel = true;
    await expectLater(f.timers.stop(s, discard: false), throwsStateError);
    expect((await f.db.sessions()).single.payload, s.payload);
    expect(f.alerts.scheduled[s.alarmId]?.payload, s.payload);
  });

  test('retoma a limpeza se a última maca foi salva e ainda toca', () async {
    await f.timers.start(1, defaults(turns: 1));
    final s = f.timers.sessions.single;
    f.time = s.deadline!;
    f.alerts.failCancelId = s.alarmId;
    await f.timers.advance(s);
    expect(f.timers.sessions, isEmpty);
    expect(f.timers.warning.value, isNotNull);
    expect(f.alerts.scheduled, isNotEmpty);
    f.alerts.failCancelId = null;
    f.timers.didChangeAppLifecycleState(AppLifecycleState.paused);
    f.timers.didChangeAppLifecycleState(AppLifecycleState.resumed);
    // Enfileira uma resposta antiga para aguardar a retomada sem forçar
    // outra reconciliação e sem repetir o lançamento no histórico.
    await f.timers.respond(s.alarmId, s.payload, s.action);
    expect(f.alerts.scheduled, isEmpty);
    expect(f.timers.warning.value, isNull);
    expect(await f.db.selectAllBronzes(), hasLength(1));
  });

  test('suspensão longa sincroniza sem reiniciar ou pular viradas', () async {
    await f.timers.start(1, defaults());
    f.timers.didChangeAppLifecycleState(AppLifecycleState.paused);
    f.time = f.time.add(const Duration(minutes: 45));
    f.timers.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await f.timers.reconcile();
    final s = f.timers.sessions.single;
    expect(s.remaining(f.timers.now.value), 0);
    expect(s.turn, 1);
    expect(f.alerts.calls, 1);
    expect(f.history.bronzes, isEmpty);
    await f.timers.advance(s);
    expect(f.timers.sessions.single.remaining(f.time), 10);
  });

  test(
    'restaura processo, repara alarme perdido e respeita prazo original',
    () async {
      await f.timers.start(1, defaults());
      final first = f.timers.sessions.single;
      f.alerts.scheduled.clear();
      f.time = f.time.add(const Duration(seconds: 6));
      await f.reopen();
      final restored = f.timers.sessions.single;
      expect(restored.remaining(f.time), 4);
      expect(restored.payload, first.payload);
      expect(f.alerts.scheduled[first.alarmId]!.deadline, first.deadline);
      f.time = f.time.add(const Duration(seconds: 10));
      await f.reopen();
      expect(f.alerts.calls, 2);
      await f.timers.respond(first.alarmId, first.payload, first.action);
      expect(f.timers.sessions.single.turn, 2);
    },
  );

  test(
    'cliques concorrentes no cartão e na notificação avançam e salvam uma única vez',
    () async {
      await f.timers.start(1, defaults());
      for (int turn = 1; turn <= 2; turn++) {
        final s = f.timers.sessions.single;
        expect(s.turn, turn);
        f.time = f.time.add(const Duration(seconds: 10));
        await Future.wait([
          f.timers.respond(s.alarmId, s.payload, s.action),
          f.timers.advance(s),
          f.timers.advance(s),
        ]);
      }
      expect(f.timers.sessions, isEmpty);
      expect(await f.db.sessions(), isEmpty);
      expect(f.alerts.scheduled, isEmpty);
      expect(f.history.bronzes.single.timestamp.month, 2);
      expect((await f.db.selectAllBronzes()).single.price, defaults().price);
      expect(f.clients.findById(1)!.bronzes.value, 1);
      expect((await f.db.selectAllClients()).first.bronzes.value, 1);
    },
  );

  test(
    'macas independentes, cancelamento, reuso e rejeição de payload antigo',
    () async {
      await Future.wait([
        f.timers.start(1, defaults()),
        f.timers.start(2, defaults()),
      ]);
      final old = f.timers.sessions.first;
      final other = f.timers.sessions.last;
      await f.timers.stop(old, discard: true);
      expect(f.alerts.scheduled.keys, [other.alarmId]);
      await f.timers.start(1, defaults());
      final current = f.timers.sessions.first;
      expect(current.bed, old.bed);
      expect(current.alarmId, isNot(old.alarmId));
      await f.timers.respond(current.alarmId, current.payload, current.action);
      f.time = f.time.add(const Duration(seconds: 11));
      await f.timers.respond(old.alarmId, old.payload, old.action);
      await f.timers.respond(current.alarmId, old.payload, current.action);
      await f.timers.respond(current.alarmId, current.payload, null);
      await f.timers.respond(current.alarmId, current.payload, 'finish');
      expect(f.timers.sessions.first, current);
      expect(f.timers.sessions.last, other);
    },
  );

  test(
    'finalização antecipada é persistida sem alarme, nem dupla contagem',
    () async {
      await f.timers.start(1, defaults());
      final s = f.timers.sessions.single;
      await Future.wait([
        f.timers.stop(s, discard: false),
        f.timers.stop(s, discard: false),
      ]);
      await f.reopen();
      expect(f.alerts.scheduled, isEmpty);
      expect(f.timers.sessions.single.deadline, isNull);
      await f.timers.respond(s.alarmId, s.payload, s.action);
      expect(f.timers.sessions.single.turn, 1);
      await f.timers.advance(f.timers.sessions.single);
      expect(f.alerts.scheduled.values.single.turn, 2);
    },
  );

  test(
    'não ocupa maca com permissão negada, dados inválidos ou alarme com erro',
    () async {
      f.alerts.denied = true;
      await expectLater(
        f.timers.start(1, defaults()),
        throwsA(isA<AlertProblem>()),
      );
      f.alerts.denied = false;
      for (final bad in [
        defaults(turns: 0),
        defaults(turns: 7),
        defaults(seconds: 0),
        Config(
          defaultHours: 0,
          defaultMins: 0,
          defaultSecs: 60,
          turnArounds: 2,
          price: defaults().price,
        ),
      ]) {
        await expectLater(f.timers.start(1, bad), throwsA(isA<AlertProblem>()));
      }
      f.alerts.fail = true;
      await expectLater(f.timers.start(1, defaults()), throwsStateError);
      expect(f.alerts.scheduled, isEmpty);
      expect(f.timers.sessions, isEmpty);
      expect(await f.db.sessions(), isEmpty);
    },
  );

  test('mantém a virada anterior se o segundo alarme falhar', () async {
    await f.timers.start(1, defaults());
    final s = f.timers.sessions.single;
    f.time = f.time.add(const Duration(seconds: 10));
    f.alerts.fail = true;
    await expectLater(f.timers.advance(s), throwsStateError);
    expect(f.timers.sessions.single, s);
    expect((await f.db.sessions()).single.turn, 1);
    f.alerts.fail = false;
    await f.timers.advance(s);
    expect(f.alerts.scheduled.values.single.turn, 2);
  });

  test('recupera a permissão sem alterar o instante de término', () async {
    await f.timers.start(1, defaults());
    final session = f.timers.sessions.single;
    f.alerts.scheduled.clear();
    f.alerts.denied = true;
    await f.reopen();
    expect(f.timers.warning.value, 'Sem permissão');
    expect(f.timers.sessions.single.deadline, session.deadline);
    f.time = f.time.add(const Duration(seconds: 4));
    f.alerts.denied = false;
    await f.timers.reconcile(request: true);
    expect(f.timers.warning.value, isNull);
    expect(f.alerts.scheduled.values.single.remaining(f.time), 6);
  });

  test('remove alarmes órfãos e preserva os de outras macas', () async {
    await f.timers.start(1, defaults());
    await f.timers.start(2, defaults());
    final first = f.timers.sessions.first;
    final second = f.timers.sessions.last;
    await f.db.stop(first, discard: true);
    await f.reopen();
    expect(f.alerts.scheduled.keys, [second.alarmId]);
    expect(f.alerts.scheduled.values.single.payload, second.payload);
  });

  test('a sexta virada e a primeira de outra maca não colidem', () async {
    await f.timers.start(1, defaults(turns: 6));
    await f.timers.start(2, defaults());
    final ids = <int>{f.timers.sessions.last.alarmId};
    for (var i = 1; i <= 6; i++) {
      final current = f.timers.sessions.first;
      expect(current.turn, i);
      expect(ids.add(current.alarmId), isTrue);
      f.time = f.time.add(const Duration(seconds: 10));
      await f.timers.respond(current.alarmId, current.payload, current.action);
    }
    expect(f.timers.sessions.single.clientId, 2);
    expect(f.history.bronzes.single.turnArounds, 6);
  });

  test('envia o nome da cliente no alarme e atualiza ao renomear', () async {
    await f.timers.start(1, defaults(turns: 6));
    final s = f.timers.sessions.single;
    expect(f.alerts.clientNames[s.alarmId], 'Ana');
    final edited = newClient('Ana Beatriz')..id = 1;
    await f.clients.save(edited);
    await f.timers.reconcile();
    expect(f.alerts.clientNames[s.alarmId], 'Ana Beatriz');
  });

  test(
    'syncFromNative sincroniza virada e bronze confirmados em segundo plano na tela bloqueada',
    () async {
      await f.config.save(defaults(turns: 2));
      await f.timers.start(1, defaults(turns: 2));
      final s = f.timers.sessions.single;
      final db = await f.db.database;

      // Simula o BedAlarmActionReceiver avançando de virada 1 -> 2 no SQLite.
      final nextDeadline = f.time
          .add(const Duration(seconds: 20))
          .toUtc()
          .microsecondsSinceEpoch;
      await db.update(
        'ActiveSession',
        {'turn': 2, 'deadline': nextDeadline},
        where: 'id = ? AND turn = 1',
        whereArgs: [s.id],
      );
      await f.timers.syncFromNative();
      expect(f.timers.sessions.single.turn, 2);
      expect(f.timers.sessions.single.deadline?.microsecondsSinceEpoch, nextDeadline);

      // Simula o BedAlarmActionReceiver concluindo o bronze no SQLite.
      await db.delete('ActiveSession', where: 'id = ?', whereArgs: [s.id]);
      await db.insert('Bronze', {
        'clientId': s.clientId,
        'totalSecs': s.seconds,
        'turnArounds': s.turns,
        'price': s.price.toString(),
        'timestamp': s.startedAt.toIso8601String().replaceFirst('T', ' '),
      });
      await db.rawUpdate(
        'UPDATE Client SET bronzes = bronzes + 1 WHERE id = ?',
        [s.clientId],
      );
      await f.timers.syncFromNative();

      expect(f.timers.sessions, isEmpty);
      expect(f.history.bronzes, hasLength(1));
      expect(f.clients.findById(1)!.bronzes.value, 1);

      // Garante que o formato do timestamp gravado em Kotlin passa no import/export.
      final backup = '${f.dir.path}/sync_native_backup.db';
      await f.db.exportTo(backup);
      await f.db.importFrom(backup);
      expect((await f.db.selectAllBronzes()), hasLength(1));
    },
  );

  test(
    'suporta tempos distintos por virada e alteração ao vivo antes e durante a virada',
    () async {
      await f.presets.fetch();
      final cfg = defaults(
        turns: 6,
        seconds: 900,
        turnDurations: const [900, 900, 600, 600, 1200, 1200],
      );
      await f.timers.start(1, cfg);
      var s = f.timers.sessions.single;
      expect(s.seconds, 900);
      expect(s.nextTurnSeconds, 900);

      // Sol mudou durante a 1ª virada: altera a 2ª virada para 25 min (1500s).
      await f.timers.updateTurnDuration(s, 2, 1500);
      s = f.timers.sessions.single;
      expect(s.nextTurnSeconds, 1500);
      expect(f.alerts.scheduled[s.alarmId]?.nextTurnSeconds, 1500);

      // Estende a 1ª virada em andamento em +5 min.
      f.time = f.time.add(const Duration(minutes: 5));
      await f.timers.adjustCurrentTurn(s, 900);
      s = f.timers.sessions.single;
      expect(s.remaining(f.time), 900);
      expect(s.seconds, 1200);

      // Avança até concluir as 6 viradas conferindo cada duração.
      final expected = [1200, 1500, 600, 600, 1200, 1200];
      for (var turn = 1; turn <= 6; turn++) {
        s = f.timers.sessions.single;
        expect(s.turn, turn);
        expect(s.seconds, expected[turn - 1]);
        f.time = s.deadline!;
        await f.timers.advance(s);
      }
      expect(f.timers.sessions, isEmpty);
      expect(f.history.bronzes.single.turnDurations, expected);
      expect(f.history.bronzes.single.sessionTotalSeconds,
          expected.reduce((a, b) => a + b));
    },
  );

  test(
    'ajuste de próxima virada já vencida evita re-disparo no iOS e aceita toques rápidos',
    () async {
      await f.timers.start(
        1,
        defaults(
          turns: 6,
          seconds: 900,
          turnDurations: const [900, 900, 600, 600, 1200, 1200],
        ),
      );
      final staleRef = f.timers.sessions.single;
      // Toques rápidos consecutivos com a mesma referência de sessão.
      await Future.wait([
        f.timers.updateTurnDuration(staleRef, 2, 1200),
        f.timers.updateTurnDuration(staleRef, 2, 1500),
      ]);
      expect(f.timers.sessions.single.nextTurnSeconds, 1500);

      // Virada 1 já vencida no iOS (repeating == false): não re-dispara alerta.
      f.alerts.repeating = false;
      f.time = f.timers.sessions.single.deadline!;
      final beforeCalls = f.alerts.calls;
      await f.timers.updateTurnDuration(f.timers.sessions.single, 2, 1200);
      expect(f.timers.sessions.single.nextTurnSeconds, 1200);
      expect(f.alerts.calls, beforeCalls);

      // No Android com alarme tocando: atualiza o aviso em andamento no lugar.
      f.alerts.repeating = true;
      await f.timers.updateTurnDuration(f.timers.sessions.single, 2, 1500);
      expect(f.alerts.calls, beforeCalls + 1);
      expect(
        f.alerts.scheduled[f.timers.sessions.single.alarmId]?.nextTurnSeconds,
        1500,
      );
    },
  );

  test(
    'sessão ativa bloqueia duplicidade e exclusão mesmo após renomear',
    () async {
      await f.timers.start(1, defaults());
      final edited = newClient('Fernanda')..id = 1;
      await f.clients.save(edited);
      await expectLater(
        f.timers.start(1, defaults()),
        throwsA(isA<AlertProblem>()),
      );
      await expectLater(
        f.clients.delete(edited),
        throwsA(isA<DatabaseException>()),
      );
      expect(f.timers.busy(1), true);
      expect(f.timers.sessions.length, 1);
    },
  );

  test(
    'falha na gravação do histórico não perde maca nem altera contador',
    () async {
      await f.timers.start(1, defaults(turns: 1));
      f.time = f.time.add(const Duration(seconds: 10));
      final db = await f.db.database;
      await db.execute(
        "CREATE TRIGGER fail BEFORE INSERT ON Bronze BEGIN SELECT RAISE(ABORT, 'erro'); END",
      );
      await expectLater(
        f.timers.advance(f.timers.sessions.single),
        throwsA(isA<DatabaseException>()),
      );
      expect((await f.db.sessions()).length, 1);
      expect(f.timers.sessions.length, 1);
      expect((await f.db.selectAllClients()).first.bronzes.value, 0);
      await db.execute('DROP TRIGGER fail');
      await f.timers.advance(f.timers.sessions.single);
      expect((await f.db.selectAllBronzes()).length, 1);
    },
  );

  test(
    'pacote reserva crédito sem cobrar extra, devolve ao cancelar e contabiliza ao finalizar',
    () async {
      final pkg = await f.packages.save(
        BronzePackage.toSave(
          clientId: 1,
          totalBronzes: 2,
          price: Decimal.parse('140.00'),
          createdAt: f.time,
        ),
      );

      // Inicia maca com pacote -> preço da sessão é 0 e saldo só desconta ao salvar.
      await f.timers.start(1, defaults(turns: 1), packageId: pkg.id);
      expect(f.timers.sessions.single.packageId, pkg.id);
      expect(f.timers.sessions.single.price, Decimal.zero);
      expect(f.timers.usingPackage(pkg.id), isTrue);
      expect(f.packages.findById(pkg.id)!.usedBronzes, 0);

      // Cancelar/descartar a maca não desconta crédito do pacote.
      await f.timers.stop(f.timers.sessions.single, discard: true);
      expect(f.timers.usingPackage(pkg.id), isFalse);
      expect(f.packages.findById(pkg.id)!.usedBronzes, 0);

      // Conclui os 2 bronzes do pacote (1/2 e 2/2).
      for (var expectedSeq = 1; expectedSeq <= 2; expectedSeq++) {
        await f.timers.start(1, defaults(turns: 1), packageId: pkg.id);
        f.time = f.time.add(const Duration(seconds: 10));
        await f.timers.advance(f.timers.sessions.single);
        expect(f.packages.findById(pkg.id)!.usedBronzes, expectedSeq);
        final lastBronze = f.history.bronzes.last;
        expect(lastBronze.price, Decimal.zero);
        expect(lastBronze.packageId, pkg.id);
        expect(lastBronze.packageSeq, expectedSeq);
        expect(lastBronze.packageTotal, 2);
        expect(lastBronze.packageBadge, 'Pacote $expectedSeq/2');
      }

      // Pacote esgotado não pode ser usado novamente.
      expect(f.packages.findById(pkg.id)!.isActive, isFalse);
      await expectLater(
        f.timers.start(1, defaults(turns: 1), packageId: pkg.id),
        throwsA(isA<AlertProblem>()),
      );

      // Também recusa usar pacote de outra cliente.
      final pkgBia = await f.packages.save(
        BronzePackage.toSave(
          clientId: 2,
          totalBronzes: 3,
          price: Decimal.parse('200.00'),
          createdAt: f.time,
        ),
      );
      await expectLater(
        f.timers.start(1, defaults(turns: 1), packageId: pkgBia.id),
        throwsA(isA<AlertProblem>()),
      );

      // Simula conclusão de pacote pela tela bloqueada (Kotlin) + syncFromNative.
      await f.timers.start(2, defaults(turns: 1), packageId: pkgBia.id);
      final activeBia = f.timers.sessions.single;
      final db = await f.db.database;
      await db.delete('ActiveSession', where: 'id = ?', whereArgs: [activeBia.id]);
      await db.rawUpdate(
        'UPDATE BronzePackage SET usedBronzes = usedBronzes + 1 WHERE id = ?',
        [pkgBia.id],
      );
      await db.insert('Bronze', {
        'clientId': activeBia.clientId,
        'totalSecs': activeBia.seconds,
        'turnArounds': activeBia.turns,
        'price': '0',
        'timestamp': activeBia.startedAt.toIso8601String().replaceFirst('T', ' '),
        'packageId': pkgBia.id,
        'packageSeq': 1,
        'packageTotal': 3,
      });
      await db.rawUpdate(
        'UPDATE Client SET bronzes = bronzes + 1 WHERE id = ?',
        [activeBia.clientId],
      );
      await f.timers.syncFromNative();
      expect(f.timers.sessions, isEmpty);
      expect(f.packages.findById(pkgBia.id)!.usedBronzes, 1);
      expect(f.packages.findById(pkgBia.id)!.remainingBronzes, 2);
      expect(f.history.bronzes.last.packageBadge, 'Pacote 1/3');
    },
  );
}
