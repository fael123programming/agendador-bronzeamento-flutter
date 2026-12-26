import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'support.dart';

const _legacyBronzeTable = '''
  CREATE TABLE Bronze (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    clientId INTEGER NOT NULL,
    turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
    totalSecs INTEGER NOT NULL CHECK(totalSecs > 0),
    price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
    timestamp TIMESTAMP NOT NULL,
    FOREIGN KEY (clientId) REFERENCES Client(id) ON DELETE CASCADE
  )
''';

const _legacyConfigTable = '''
  CREATE TABLE Config (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    defaultHours INTEGER NOT NULL,
    defaultMins INTEGER NOT NULL,
    defaultSecs INTEGER NOT NULL,
    turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
    price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
    CHECK (defaultHours + defaultMins + defaultSecs > 0)
  )
''';

void main() {
  setupSqlite();
  late Fixture f;
  setUp(() async {
    f = Fixture();
    await f.init();
  });
  tearDown(() => f.dispose());

  test(
    'atualização da versão 1 preserva histórico e repara a contagem',
    () async {
      final file = join(f.dir.path, 'base_de_dados.db');
      final legacy = await openDatabase(
        file,
        version: 1,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(_legacyBronzeTable);
          await db.execute(_legacyConfigTable);
        },
      );
      await legacy.insert('Config', defaults().toMap()..remove('turnDurations'));
      await legacy.insert('Client', {
        ...newClient('Ana').toMap(),
        'bronzes': 33,
      });
      await legacy.insert(
        'Bronze',
        Bronze.toSave(
          clientId: 1,
          totalSecs: 60,
          turnArounds: 2,
          price: Decimal.parse('30.50'),
          timestamp: f.time,
        ).toMap()
          ..remove('turnDurations')
          ..remove('packageId')
          ..remove('packageSeq')
          ..remove('packageTotal'),
      );
      await legacy.close();
      expect((await f.db.database).path, file);
      expect((await f.db.selectAllClients()).single.bronzes.value, 1);
      expect((await f.db.selectConfig())!.seconds, 10);
      expect((await f.db.selectConfig())!.turnArounds, 2);
      final seeded = await f.db.selectTurnPresets();
      expect(
        seeded.where((p) => p.kind == TurnPresetKind.maca).map((p) => p.seconds),
        containsAll([1500, 1200, 900, 10]),
      );
      expect(
        seeded
            .where((p) => p.kind == TurnPresetKind.cadeira)
            .map((p) => p.seconds),
        [720, 600],
      );
      expect(
        (await f.db.selectAllBronzes()).single.price,
        Decimal.parse('30.5'),
      );
      expect(await f.db.sessions(), isEmpty);
      await f.timers.start(1, defaults());
      expect(await f.db.sessions(), hasLength(1));
    },
  );

  test(
    'atualização da versão 2 preserva macas ativas, amplia para 6 viradas e atualiza padrão 4 para 6',
    () async {
      final file = join(f.dir.path, 'base_de_dados.db');
      final v2 = await openDatabase(
        file,
        version: 2,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(_legacyBronzeTable);
          await db.execute(_legacyConfigTable);
          await db.execute('''
            CREATE TABLE ActiveSession (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL UNIQUE REFERENCES Client(id) ON DELETE RESTRICT,
              bed INTEGER NOT NULL UNIQUE CHECK (bed > 0),
              seconds INTEGER NOT NULL CHECK (seconds BETWEEN 1 AND 86399),
              turns INTEGER NOT NULL CHECK (turns BETWEEN 1 AND 4),
              turn INTEGER NOT NULL CHECK (turn BETWEEN 1 AND turns),
              price TEXT NOT NULL,
              startedAt TEXT NOT NULL,
              deadline INTEGER
            )
          ''');
        },
      );
      await v2.insert(
        'Config',
        Config(
          defaultHours: 0,
          defaultMins: 25,
          defaultSecs: 0,
          turnArounds: 4,
          price: Decimal.parse('80.00'),
        ).toMap()..remove('turnDurations'),
      );
      await v2.insert('Client', newClient('Ana').toMap());
      await v2.insert('Client', newClient('Bia').toMap());
      await v2.insert('ActiveSession', {
        'clientId': 1,
        'bed': 1,
        'seconds': 1500,
        'turns': 4,
        'turn': 2,
        'price': '80',
        'startedAt': f.time.toIso8601String(),
        'deadline': f.time.toUtc().add(const Duration(minutes: 25)).microsecondsSinceEpoch,
      });
      await v2.close();

      final upgradedConfig = (await f.db.selectConfig())!;
      expect(upgradedConfig.turnArounds, 6);
      expect(upgradedConfig.seconds, 1500);
      expect(upgradedConfig.durations, [1500, 1500, 600, 600, 1500, 1500]);
      final upgradedPresets = await f.db.selectTurnPresets();
      expect(
        upgradedPresets
            .where((p) => p.kind == TurnPresetKind.maca)
            .map((p) => p.seconds)
            .toList(),
        [1500, 1200, 900],
      );
      expect(
        upgradedPresets
            .where((p) => p.kind == TurnPresetKind.cadeira)
            .map((p) => p.seconds)
            .toList(),
        [720, 600],
      );
      final restored = await f.db.sessions();
      expect(restored, hasLength(1));
      expect(restored.single.clientId, 1);
      expect(restored.single.turn, 2);

      // Agora a tabela ActiveSession deve aceitar sessões de 6 viradas.
      await f.timers.restore();
      await f.timers.start(2, defaults(turns: 6));
      expect((await f.db.sessions()).last.turns, 6);
    },
  );

  test(
    'atualização da versão 2 preserva a sequência de IDs mesmo sem macas ativas',
    () async {
      final file = join(f.dir.path, 'base_de_dados.db');
      final v2 = await openDatabase(
        file,
        version: 2,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute(_legacyBronzeTable);
          await db.execute(_legacyConfigTable);
          await db.execute('''
            CREATE TABLE ActiveSession (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL UNIQUE REFERENCES Client(id) ON DELETE RESTRICT,
              bed INTEGER NOT NULL UNIQUE CHECK (bed > 0),
              seconds INTEGER NOT NULL CHECK (seconds BETWEEN 1 AND 86399),
              turns INTEGER NOT NULL CHECK (turns BETWEEN 1 AND 4),
              turn INTEGER NOT NULL CHECK (turn BETWEEN 1 AND turns),
              price TEXT NOT NULL,
              startedAt TEXT NOT NULL,
              deadline INTEGER
            )
          ''');
        },
      );
      await v2.insert('Config', defaults().toMap()..remove('turnDurations'));
      await v2.insert('Client', newClient('Ana').toMap());
      await v2.insert('ActiveSession', {
        'id': 12,
        'clientId': 1,
        'bed': 1,
        'seconds': 60,
        'turns': 2,
        'turn': 1,
        'price': '59.9',
        'startedAt': f.time.toIso8601String(),
        'deadline': f.time.toUtc().add(const Duration(seconds: 60)).microsecondsSinceEpoch,
      });
      await v2.delete('ActiveSession');
      await v2.close();

      await f.timers.start(1, defaults(turns: 6));
      expect(f.timers.sessions.single.id, greaterThan(12));
    },
  );

  test(
    'atualização da versão 3 migra opções por estágio e diferencia Maca/Cadeira na Config',
    () async {
      final file = join(f.dir.path, 'base_de_dados.db');
      final v3 = await openDatabase(
        file,
        version: 3,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute('''
            CREATE TABLE Bronze (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL,
              turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
              totalSecs INTEGER NOT NULL CHECK(totalSecs > 0),
              price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
              timestamp TIMESTAMP NOT NULL,
              FOREIGN KEY (clientId) REFERENCES Client(id) ON DELETE CASCADE
            )
          ''');
          await db.execute('''
            CREATE TABLE Config (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              defaultHours INTEGER NOT NULL,
              defaultMins INTEGER NOT NULL,
              defaultSecs INTEGER NOT NULL,
              turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
              price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
              CHECK (defaultHours + defaultMins + defaultSecs > 0)
            )
          ''');
          await db.execute('''
            CREATE TABLE ActiveSession (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL UNIQUE REFERENCES Client(id) ON DELETE RESTRICT,
              bed INTEGER NOT NULL UNIQUE CHECK (bed > 0),
              seconds INTEGER NOT NULL CHECK (seconds BETWEEN 1 AND 86399),
              turns INTEGER NOT NULL CHECK (turns BETWEEN 1 AND 6),
              turn INTEGER NOT NULL CHECK (turn BETWEEN 1 AND turns),
              price TEXT NOT NULL,
              startedAt TEXT NOT NULL,
              deadline INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE TurnPreset (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              seconds INTEGER NOT NULL UNIQUE CHECK (seconds BETWEEN 1 AND 86399),
              label TEXT NULL
            )
          ''');
        },
      );
      await v3.insert('Config', {
        'defaultHours': 0,
        'defaultMins': 20,
        'defaultSecs': 0,
        'turnArounds': 6,
        'price': '80',
      });
      await v3.insert('TurnPreset', {'seconds': 1800, 'label': null});
      await v3.insert('TurnPreset', {'seconds': 1500, 'label': null});
      await v3.insert('TurnPreset', {'seconds': 1200, 'label': null});
      await v3.insert('TurnPreset', {'seconds': 1080, 'label': 'Sol fraco'});
      await v3.insert('TurnPreset', {'seconds': 900, 'label': null});
      await v3.insert('Client', newClient('Ana').toMap());
      await v3.close();

      final cfg = (await f.db.selectConfig())!;
      expect(cfg.durations, [1200, 1200, 600, 600, 1200, 1200]);
      await f.presets.fetch();
      expect(
        f.presets.forKind(TurnPresetKind.maca).map((p) => p.seconds).toList(),
        [1500, 1200, 1080, 900],
      );
      expect(
        f.presets.forKind(TurnPresetKind.cadeira).map((p) => p.seconds).toList(),
        [720, 600],
      );
    },
  );

  test(
    'opções de virada separam Maca e Cadeira, editam, excluem e bloqueiam duplicatas no mesmo tipo',
    () async {
      await f.presets.fetch();
      expect(
        f.presets.forKind(TurnPresetKind.maca).map((p) => p.seconds).toList(),
        [1500, 1200, 900],
      );
      expect(
        f.presets.forKind(TurnPresetKind.cadeira).map((p) => p.seconds).toList(),
        [720, 600],
      );
      // Permite cadastrar o mesmo tempo (15 min) na Cadeira mesmo já existindo na Maca.
      final chair15 = await f.presets.save(
        const TurnPreset.toSave(
          seconds: 900,
          kind: TurnPresetKind.cadeira,
          label: 'Nublado',
        ),
      );
      expect(chair15.kind, TurnPresetKind.cadeira);

      final created = await f.presets.save(
        const TurnPreset.toSave(
          seconds: 2100,
          kind: TurnPresetKind.maca,
          label: 'Sol fraco',
        ),
      );
      expect(created.id, greaterThan(0));
      expect(
        f.presets.forKind(TurnPresetKind.maca).first.displayName,
        '35 min • Sol fraco',
      );
      await expectLater(
        f.presets.save(
          const TurnPreset.toSave(seconds: 2100, kind: TurnPresetKind.maca),
        ),
        throwsA(isA<UniqueConstraintException>()),
      );
      final relabeled = await f.presets.save(
        created.copyWith(label: 'Sol ameno'),
      );
      expect(relabeled.displayName, '35 min • Sol ameno');
      final updated = await f.presets.save(
        relabeled.copyWith(seconds: 1320, label: 'Pele clara'),
      );
      expect(updated.formattedDuration, '22 min');
      expect(
        f.presets.findByKindAndSeconds(TurnPresetKind.maca, 1320)?.label,
        'Pele clara',
      );
      await f.presets.delete(updated);
      expect(
        f.presets.findByKindAndSeconds(TurnPresetKind.maca, 1320),
        isNull,
      );
    },
  );

  test(
    'backup versão 4 exporta e importa opções por estágio e tempos por virada',
    () async {
      await f.config.save(
        defaults(
          turns: 6,
          seconds: 1200,
          turnDurations: const [900, 1500, 600, 720, 1200, 1200],
        ),
      );
      await f.presets.fetch();
      await f.presets.save(
        const TurnPreset.toSave(
          seconds: 840,
          kind: TurnPresetKind.cadeira,
          label: 'Sol fraco',
        ),
      );
      await f.clients.save(newClient('Ana'));
      await f.timers.start(1, f.config.current.value!);
      for (var i = 0; i < 6; i++) {
        final current = f.timers.sessions.single;
        f.time = f.time.add(Duration(seconds: current.seconds));
        await f.timers.advance(current);
      }
      final file = join(f.dir.path, 'backup_v4.db');
      await f.db.exportTo(file);
      for (final p in f.presets.presets.toList()) {
        await f.presets.delete(p);
      }
      expect(await f.db.selectTurnPresets(), isEmpty);
      await f.db.importFrom(file);
      await f.presets.fetch();
      await f.config.fetch();
      await f.history.fetch();
      expect(
        f.presets.findByKindAndSeconds(TurnPresetKind.cadeira, 840)?.label,
        'Sol fraco',
      );
      expect(
        f.config.current.value!.durations,
        [900, 1500, 600, 720, 1200, 1200],
      );
      expect(
        f.history.bronzes.single.turnDurations,
        [900, 1500, 600, 720, 1200, 1200],
      );
      expect(f.history.bronzes.single.sessionTotalSeconds, 6120);

      // Backup v4 adulterado com id inválido na TurnPreset deve ser recusado.
      final corrupt = await openDatabase(file);
      await corrupt.update('TurnPreset', {'id': -1}, where: 'seconds = 840');
      await corrupt.close();
      await expectLater(f.db.importFrom(file), throwsFormatException);
      expect(
        f.presets.findByKindAndSeconds(TurnPresetKind.cadeira, 840)?.label,
        'Sol fraco',
      );
    },
  );

  test(
    'tabelas vazias com esquema incorreto não apagam a base local',
    () async {
      await f.config.save(defaults());
      await f.clients.save(newClient('Ana'));
      final file = join(f.dir.path, 'outra.db');
      final other = await openDatabase(
        file,
        version: 1,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.configTable);
          await db.execute('CREATE TABLE Client (id INTEGER PRIMARY KEY)');
          await db.execute('CREATE TABLE Bronze (id INTEGER PRIMARY KEY)');
        },
      );
      await other.insert('Config', defaults(seconds: 30).toMap());
      await other.close();
      await expectLater(f.db.importFrom(file), throwsFormatException);
      expect((await f.db.selectAllClients()).single.name, 'Ana');
      expect((await f.db.selectConfig())!.seconds, 10);
    },
  );

  test('backup não pode introduzir o identificador de nova cliente', () async {
    await f.config.save(defaults());
    await f.clients.save(newClient('Ana'));
    final file = join(f.dir.path, 'dados.db');
    await f.db.exportTo(file);
    final other = await openDatabase(file);
    await other.update('Client', {'id': -1});
    await other.close();
    await expectLater(f.db.importFrom(file), throwsFormatException);
    expect((await f.db.selectAllClients()).single.id, 1);
  });

  test('importa a versão 1 sem exigir a tabela de macas', () async {
    final file = join(f.dir.path, 'legado.db');
    final old = await openDatabase(
      file,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(DatabaseHelper.configTable);
        await db.execute(DatabaseHelper.clientTable);
        await db.execute(DatabaseHelper.bronzeTable);
      },
    );
    await old.insert('Config', defaults().toMap());
    await old.insert('Client', newClient('Ana').toMap());
    await old.close();
    await f.db.importFrom(file);
    expect((await f.db.selectAllClients()).single.name, 'Ana');
    expect((await f.db.selectConfig())!.seconds, 10);
  });

  for (final entry in {
    'nome duplicado': {'name': ' ana '},
    'telefone ausente': {'phoneNumber': ''},
    'data inválida': {'since': '2024-02-31 12:00:00.000'},
  }.entries) {
    test('backup com ${entry.key} mantém os cadastros locais', () async {
      await f.config.save(defaults());
      await f.clients.save(newClient('Ana'));
      final file = join(f.dir.path, 'cadastro.db');
      await f.db.exportTo(file);
      final other = await openDatabase(file);
      await other.insert('Client', {
        ...newClient('Bia').toMap(),
        ...entry.value,
      });
      await other.close();
      await expectLater(f.db.importFrom(file), throwsFormatException);
      expect((await f.db.selectAllClients()).single.name, 'Ana');
    });
  }

  test(
    'a recontagem não percorre todo o histórico para cada cliente',
    () async {
      final plan = await (await f.db.database).rawQuery(
        'EXPLAIN QUERY PLAN SELECT COUNT(*) FROM Bronze WHERE clientId = ?',
        [1],
      );
      expect(plan.single['detail'], contains('SEARCH'));
    },
  );

  test('backup não exporta temporizadores e só importa sem macas', () async {
    final file = join(f.dir.path, 'backup.db');
    await f.config.save(defaults());
    await f.clients.save(newClient('Ana'));
    await f.timers.start(1, defaults());
    await f.db.exportTo(file);
    final copy = await openDatabase(file, readOnly: true);
    expect(await copy.query('ActiveSession'), isEmpty);
    await copy.close();
    await expectLater(f.db.importFrom(file), throwsStateError);
    await f.timers.stop(f.timers.sessions.single, discard: true);
    await f.clients.delete(f.clients.clients.single);
    await f.db.importFrom(file);
    expect((await f.db.selectAllClients()).single.name, 'Ana');
    expect(await f.db.sessions(), isEmpty);
  });

  test('importa backup da versão 3 preservando opções de Maca e semeando Cadeira', () async {
    final file = join(f.dir.path, 'backup_v3.db');
    final v3 = await openDatabase(
      file,
      version: 3,
      onCreate: (db, _) async {
        await db.execute(DatabaseHelper.clientTable);
        await db.execute(_legacyBronzeTable);
        await db.execute(_legacyConfigTable);
        await db.execute('''
          CREATE TABLE TurnPreset (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            seconds INTEGER NOT NULL UNIQUE CHECK (seconds BETWEEN 1 AND 86399),
            label TEXT NULL
          )
        ''');
      },
    );
    await v3.insert('Config', {
      'defaultHours': 0,
      'defaultMins': 20,
      'defaultSecs': 0,
      'turnArounds': 6,
      'price': '80',
    });
    await v3.insert('TurnPreset', {'seconds': 1500, 'label': 'Nublado'});
    await v3.insert('TurnPreset', {'seconds': 1200, 'label': null});
    await v3.insert('Client', newClient('Mariana').toMap());
    await v3.close();

    await f.db.importFrom(file);
    final importedConfig = (await f.db.selectConfig())!;
    expect(importedConfig.turnArounds, 6);
    expect(importedConfig.seconds, 1200);
    final importedPresets = await f.db.selectTurnPresets();
    expect(
      importedPresets
          .where((p) => p.kind == TurnPresetKind.maca)
          .map((p) => (p.seconds, p.label))
          .toList(),
      [(1500, 'Nublado'), (1200, null)],
    );
    expect(
      importedPresets
          .where((p) => p.kind == TurnPresetKind.cadeira)
          .map((p) => p.seconds)
          .toList(),
      [720, 600],
    );
    expect((await f.db.selectAllClients()).single.name, 'Mariana');
  });

  test('backup com referências inválidas não apaga dados locais', () async {
    final file = join(f.dir.path, 'backup.db');
    await f.config.save(defaults());
    await f.clients.save(newClient('Ana'));
    await f.db.exportTo(file);
    final invalid = await openDatabase(file);
    await invalid.execute('PRAGMA foreign_keys = OFF');
    await invalid.insert(
      'Bronze',
      Bronze.toSave(
        clientId: 876,
        totalSecs: 30,
        turnArounds: 1,
        price: Decimal.one,
        timestamp: f.time,
      ).toMap(),
    );
    await invalid.close();
    await f.clients.save(newClient('Beatriz'));
    await expectLater(f.db.importFrom(file), throwsA(isA<DatabaseException>()));
    expect(await f.db.selectAllClients(), hasLength(2));
    expect(await f.db.selectAllBronzes(), isEmpty);
  });

  test('editar valores é atômico e recusa duração zero', () async {
    await f.config.save(defaults());
    await f.config.save(defaults(seconds: 20));
    await expectLater(f.config.save(defaults(seconds: 0)), throwsArgumentError);
    final data = await (await f.db.database).query('Config');
    expect(data.single['defaultSecs'], 20);
    expect(f.config.current.value!.seconds, 20);
  });

  test(
    'a persistência também protege os campos obrigatórios da cliente',
    () async {
      await expectLater(f.clients.save(newClient('   ')), throwsArgumentError);
      await expectLater(
        f.clients.save(Client.toSave(name: 'Ana', phoneNumber: '123')),
        throwsArgumentError,
      );
      expect(await f.db.selectAllClients(), isEmpty);
    },
  );

  test('não duplica nomes ignorando caixa e espaços', () async {
    await f.clients.save(newClient('Érica'));
    await expectLater(
      f.clients.save(newClient('  éRICA ')),
      throwsA(isA<UniqueConstraintException>()),
    );
    expect(f.clients.clients.length, 1);
  });

  test(
    'relatório usa data de início e todas as viradas, limpeza mantém os outros anos',
    () async {
      await f.clients.save(newClient('Ana'));
      for (final time in [
        DateTime(2025, 12, 31, 23, 59, 55),
        DateTime(2026, 3),
      ]) {
        f.time = time;
        await f.timers.start(1, defaults());
        for (var turn = 0; turn < 2; turn++) {
          f.time = f.time.add(const Duration(seconds: 10));
          await f.timers.advance(f.timers.sessions.single);
        }
      }
      final report = Report(f.history.bronzes);
      expect(report.turns, 4);
      expect(report.plannedSeconds, 40);
      expect(report.income, Decimal.parse('119.80'));
      expect(
        Report(report.items, clientId: 1, month: DateTime(2025, 12)).items,
        hasLength(1),
      );
      expect(Report(report.items, clientId: 2).items, isEmpty);
      await f.history.deleteBronzesOfYear(2025);
      expect(f.history.bronzes.single.timestamp.year, 2026);
      expect(f.clients.findById(1)!.bronzes.value, 1);
      expect((await f.db.selectAllClients()).single.bronzes.value, 1);
      await f.clients.delete(f.clients.clients.single);
      expect(await f.db.selectAllBronzes(), isEmpty);
    },
  );

  test(
    'atualização da versão 4 para 5 cria pacotes e preserva dados existentes',
    () async {
      final file = join(f.dir.path, 'base_de_dados.db');
      final v4 = await openDatabase(
        file,
        version: 4,
        onCreate: (db, _) async {
          await db.execute(DatabaseHelper.clientTable);
          await db.execute('''
            CREATE TABLE Bronze (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL,
              turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
              totalSecs INTEGER NOT NULL CHECK(totalSecs > 0),
              price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
              timestamp TIMESTAMP NOT NULL,
              turnDurations TEXT NULL,
              FOREIGN KEY (clientId) REFERENCES Client(id) ON DELETE CASCADE
            )
          ''');
          await db.execute(DatabaseHelper.configTable);
          await db.execute('''
            CREATE TABLE ActiveSession (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              clientId INTEGER NOT NULL UNIQUE REFERENCES Client(id) ON DELETE RESTRICT,
              bed INTEGER NOT NULL UNIQUE CHECK (bed > 0),
              seconds INTEGER NOT NULL CHECK (seconds BETWEEN 1 AND 86399),
              turns INTEGER NOT NULL CHECK (turns BETWEEN 1 AND 6),
              turn INTEGER NOT NULL CHECK (turn BETWEEN 1 AND turns),
              price TEXT NOT NULL,
              startedAt TEXT NOT NULL,
              deadline INTEGER,
              turnDurations TEXT NULL
            )
          ''');
          await db.execute(DatabaseHelper.turnPresetTable);
        },
      );
      await v4.insert('Config', defaults(turns: 6, seconds: 1200).toMap());
      await v4.insert('Client', newClient('Juliana').toMap());
      await v4.insert('Bronze', {
        'clientId': 1,
        'turnArounds': 6,
        'totalSecs': 1000,
        'price': '80',
        'timestamp': f.time.toString(),
        'turnDurations': '1200,1200,600,600,1200,1200',
      });
      await v4.close();

      await f.clients.fetch();
      await f.packages.fetch();
      await f.history.fetch();
      expect(f.clients.clients.single.name, 'Juliana');
      expect(f.history.bronzes.single.isFromPackage, isFalse);

      final created = await f.packages.save(
        BronzePackage.toSave(
          clientId: 1,
          totalBronzes: 5,
          price: Decimal.parse('300.00'),
          createdAt: f.time,
          observations: 'Pago no Pix',
        ),
      );
      expect(created.id, greaterThan(0));
      expect(f.packages.remainingForClient(1), 5);
    },
  );

  test(
    'pacotes: CRUD, proteções de integridade, backup v5 e limpeza anual segura',
    () async {
      await f.config.save(defaults());
      await f.clients.save(newClient('Ana'));
      final pkg2025Done = await f.packages.save(
        BronzePackage.toSave(
          clientId: 1,
          totalBronzes: 1,
          price: Decimal.parse('70.00'),
          createdAt: DateTime(2025, 11, 10),
        ),
      );
      final pkg2025Active = await f.packages.save(
        BronzePackage.toSave(
          clientId: 1,
          totalBronzes: 4,
          price: Decimal.parse('240.00'),
          createdAt: DateTime(2025, 12, 20),
          observations: 'Validade 90 dias',
        ),
      );

      // Consome o único crédito de pkg2025Done em 2025.
      f.time = DateTime(2025, 11, 12, 10);
      await f.timers.start(1, defaults(turns: 1), packageId: pkg2025Done.id);
      // Enquanto está na maca, não pode excluir nem reduzir total abaixo do reservado.
      await expectLater(f.packages.delete(pkg2025Done), throwsStateError);
      f.time = f.time.add(const Duration(seconds: 10));
      await f.timers.advance(f.timers.sessions.single);
      expect(f.packages.findById(pkg2025Done.id)!.isActive, isFalse);

      // Inicia maca com pkg2025Active -> não permite reduzir total para 0.
      f.time = DateTime(2026, 1, 5, 10);
      await f.timers.start(1, defaults(turns: 1), packageId: pkg2025Active.id);
      await expectLater(f.packages.delete(pkg2025Active), throwsStateError);
      await expectLater(
        f.packages.save(pkg2025Active.copyWith(totalBronzes: 0)),
        throwsArgumentError,
      );
      f.time = f.time.add(const Duration(seconds: 10));
      await f.timers.advance(f.timers.sessions.single);
      // Agora tem 1 usado: não permite reduzir para menos de 1, mas permite editar para 3.
      await expectLater(
        f.packages.save(
          f.packages.findById(pkg2025Active.id)!.copyWith(totalBronzes: 0),
        ),
        throwsArgumentError,
      );
      await f.packages.save(
        f.packages
            .findById(pkg2025Active.id)!
            .copyWith(totalBronzes: 3, price: Decimal.parse('210.00')),
      );
      expect(f.packages.findById(pkg2025Active.id)!.remainingBronzes, 2);

      // Exporta e reimporta backup v5 preservando pacotes e vínculos nos bronzes.
      final backup = join(f.dir.path, 'backup_v5.db');
      await f.db.exportTo(backup);
      await f.db.importFrom(backup);
      await f.packages.fetch();
      await f.history.fetch();
      expect(f.packages.packages, hasLength(2));
      expect(
        f.history.bronzes.where((b) => b.isFromPackage).map((b) => b.packageBadge),
        containsAll(['Pacote 1/1', 'Pacote 1/4']),
      );

      // Receita no relatório soma os pacotes sem duplicar pelos bronzes (R$ 70 + R$ 210 = R$ 280).
      final report = Report(f.history.bronzes, packages: f.packages.packages);
      expect(report.income, Decimal.parse('280.00'));
      expect(report.bronzeIncome, Decimal.zero);
      expect(report.packageIncome, Decimal.parse('280.00'));

      // Limpar 2025 remove o pacote concluído de 2025, mas preserva o pacote ainda ativo!
      await f.history.deleteBronzesOfYear(2025);
      expect(f.packages.findById(pkg2025Done.id), isNull);
      expect(f.packages.findById(pkg2025Active.id), isNotNull);
      expect(f.packages.findById(pkg2025Active.id)!.remainingBronzes, 2);
    },
  );

  test(
    'editar pacote preserva usedBronzes atual do banco e backup rejeita pacote de outra cliente',
    () async {
      await f.config.save(defaults());
      await f.clients.save(newClient('Ana'));
      await f.clients.save(newClient('Bia'));
      final pkg = await f.packages.save(
        BronzePackage.toSave(
          clientId: 1,
          totalBronzes: 5,
          price: Decimal.parse('300.00'),
          createdAt: f.time,
        ),
      );
      // Simula consumo concorrente no SQLite (ex.: tela bloqueada) enquanto o objeto em mãos está defasado.
      await (await f.db.database).rawUpdate(
        'UPDATE BronzePackage SET usedBronzes = 2 WHERE id = ?',
        [pkg.id],
      );
      final updated = await f.packages.save(
        pkg.copyWith(totalBronzes: 6, observations: '  Atualizado  '),
      );
      expect(updated.usedBronzes, 2);
      expect(updated.remainingBronzes, 4);
      expect(updated.observations, 'Atualizado');
      expect(f.packages.findById(pkg.id)!.usedBronzes, 2);

      // Exporta backup e corrompe Bronze apontando para pacote de outra cliente (Bia -> pacote de Ana).
      final file = join(f.dir.path, 'cross_owner.db');
      await f.db.exportTo(file);
      final broken = await openDatabase(file);
      await broken.insert('Bronze', {
        'clientId': 2,
        'turnArounds': 1,
        'totalSecs': 60,
        'price': '0',
        'timestamp': f.time.toString(),
        'packageId': pkg.id,
        'packageSeq': 1,
        'packageTotal': 6,
      });
      await broken.close();
      await expectLater(f.db.importFrom(file), throwsFormatException);
    },
  );
}
