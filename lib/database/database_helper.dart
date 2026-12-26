import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final _instance = DatabaseHelper._();
  DatabaseHelper._();
  factory DatabaseHelper() => _instance;

  Future<Database>? _opening;
  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      return await openStore(
        join(await getDatabasesPath(), 'base_de_dados.db'),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final db = await _opening;
    await db?.close();
    _opening = null;
  }

  static Future<bool> _hasColumn(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    return cols.any((c) => c['name'] == column);
  }

  static Future<Database> openStore(String path) => openDatabase(
    path,
    version: 4,
    onConfigure: (db) => db.execute(enableForeignKeys),
    onCreate: (db, version) async {
      await db.execute(clientTable);
      await db.execute(bronzeTable);
      await db.execute(configTable);
      await db.execute(sessionTable);
      await db.execute(turnPresetTable);
      await _seedDefaultPresets(db);
    },
    onUpgrade: (db, old, version) async {
      if (old < 2) {
        await db.execute(sessionTable);
        await db.execute(_clientIndex);
        await db.execute(_recount);
      }
      if (old < 3) {
        if (old >= 2) {
          int? previousSeq;
          final hasSequence = (await db.query(
            'sqlite_master',
            columns: ['name'],
            where: "type = 'table' AND name = 'sqlite_sequence'",
          )).isNotEmpty;
          if (hasSequence) {
            final seqRows = await db.query(
              'sqlite_sequence',
              columns: ['seq'],
              where: "name = 'ActiveSession'",
              limit: 1,
            );
            if (seqRows.isNotEmpty) {
              previousSeq = seqRows.single['seq'] as int?;
            }
          }
          await db.execute(
            'ALTER TABLE ActiveSession RENAME TO ActiveSession_old',
          );
          await db.execute(sessionTable);
          await db.execute('''
            INSERT INTO ActiveSession (
              id, clientId, bed, seconds, turns, turn, price, startedAt, deadline
            )
            SELECT id, clientId, bed, seconds, turns, turn, price, startedAt, deadline
            FROM ActiveSession_old
          ''');
          await db.execute('DROP TABLE ActiveSession_old');
          if (previousSeq != null && previousSeq > 0) {
            final currentSeq = await db.query(
              'sqlite_sequence',
              columns: ['seq'],
              where: "name = 'ActiveSession'",
              limit: 1,
            );
            if (currentSeq.isEmpty) {
              await db.insert('sqlite_sequence', {
                'name': 'ActiveSession',
                'seq': previousSeq,
              });
            } else if ((currentSeq.single['seq'] as int) < previousSeq) {
              await db.update(
                'sqlite_sequence',
                {'seq': previousSeq},
                where: "name = 'ActiveSession'",
              );
            }
          }
        }
        await db.execute(turnPresetTable);
        await _seedDefaultPresets(db);
        final configs = await db.query('Config', orderBy: 'id DESC', limit: 1);
        if (configs.isNotEmpty) {
          final current = Config.fromMap(configs.single);
          if (current.seconds >= 1 && current.seconds <= 86399) {
            await db.insert(
              'TurnPreset',
              {
                'kind': TurnPresetKind.maca.dbValue,
                'seconds': current.seconds,
                'label': null,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
          // Na versão anterior o teto era 4; atualize o antigo padrão para o
          // fluxo real de 6 viradas mantendo customizações menores intactas.
          if (current.turnArounds == 4) {
            final hasConfigDurations = await _hasColumn(
              db,
              'Config',
              'turnDurations',
            );
            await db.update(
              'Config',
              {
                'turnArounds': Session.defaultTurns,
                if (hasConfigDurations) 'turnDurations': null,
              },
              where: 'turnArounds = 4',
            );
          }
        }
      }
      if (old < 4) {
        if (!await _hasColumn(db, 'Bronze', 'turnDurations')) {
          await db.execute('ALTER TABLE Bronze ADD COLUMN turnDurations TEXT NULL');
        }
        if (!await _hasColumn(db, 'Config', 'turnDurations')) {
          await db.execute('ALTER TABLE Config ADD COLUMN turnDurations TEXT NULL');
        }
        if (!await _hasColumn(db, 'ActiveSession', 'turnDurations')) {
          await db.execute(
            'ALTER TABLE ActiveSession ADD COLUMN turnDurations TEXT NULL',
          );
        }
        if (!await _hasColumn(db, 'TurnPreset', 'kind')) {
          final configs = await db.query('Config', orderBy: 'id DESC', limit: 1);
          final configSeconds = configs.isEmpty
              ? null
              : Config.fromMap(configs.single).seconds;
          await db.execute('ALTER TABLE TurnPreset RENAME TO TurnPreset_old');
          await db.execute(turnPresetTable);
          final oldRows = await db.query('TurnPreset_old');
          for (final row in oldRows) {
            final secs = row['seconds'] as int;
            final label = (row['label'] as String?)?.trim();
            final isUntouchedLegacy30 =
                secs == 1800 &&
                (label == null || label.isEmpty) &&
                configSeconds != 1800;
            if (isUntouchedLegacy30) continue;
            await db.insert(
              'TurnPreset',
              {
                'kind': TurnPresetKind.maca.dbValue,
                'seconds': secs,
                'label': (label == null || label.isEmpty) ? null : label,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
          await db.execute('DROP TABLE TurnPreset_old');
        }
        await _seedDefaultPresets(db);

        // Preenche turnDurations na Config existente diferenciando Maca e Cadeira
        // para configurações reais (>= 15 min), preservando tempos curtos intactos.
        final configs = await db.query('Config', orderBy: 'id DESC', limit: 1);
        if (configs.isNotEmpty && configs.single['turnDurations'] == null) {
          final row = configs.single;
          final current = Config.fromMap(row);
          final durations =
              current.turnArounds >= 3 && current.seconds >= 900
                  ? Config.buildStageDurations(
                      turns: current.turnArounds,
                      macaSeconds: current.seconds,
                      chairSeconds: TurnPreset.defaultCadeiraDuration,
                    )
                  : List.filled(current.turnArounds, current.seconds);
          await db.update(
            'Config',
            {'turnDurations': encodeTurnDurations(durations)},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }

        // Preenche turnDurations nas sessões ativas existentes sem alterar o tempo atual.
        final activeRows = await db.query(
          'ActiveSession',
          where: 'turnDurations IS NULL',
        );
        for (final row in activeRows) {
          final turns = row['turns'] as int;
          final secs = row['seconds'] as int;
          await db.update(
            'ActiveSession',
            {'turnDurations': encodeTurnDurations(List.filled(turns, secs))},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    },
    onOpen: (db) => db.execute(_clientIndex),
  );

  static Future<void> _seedDefaultPresets(
    DatabaseExecutor db, {
    bool includeMaca = true,
    bool includeCadeira = true,
  }) async {
    if (includeMaca) {
      for (final seconds in TurnPreset.defaultMacaSeconds) {
        await db.insert(
          'TurnPreset',
          {
            'kind': TurnPresetKind.maca.dbValue,
            'seconds': seconds,
            'label': null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    if (includeCadeira) {
      for (final seconds in TurnPreset.defaultCadeiraSeconds) {
        await db.insert(
          'TurnPreset',
          {
            'kind': TurnPresetKind.cadeira.dbValue,
            'seconds': seconds,
            'label': null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  static const _clientIndex =
      'CREATE INDEX IF NOT EXISTS bronze_client ON Bronze(clientId)';

  static const enableForeignKeys = 'PRAGMA foreign_keys = ON;';

  static const clientTable = '''
    CREATE TABLE IF NOT EXISTS Client (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT UNIQUE,
      phoneNumber TEXT NOT NULL,
      since TIMESTAMP NOT NULL,
      bronzes INTEGER NOT NULL DEFAULT 0 CHECK (bronzes >= 0),
      observations TEXT NULL,
      picture BLOB NULL
    );
  ''';

  static const bronzeTable = '''
    CREATE TABLE IF NOT EXISTS Bronze (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      clientId INTEGER NOT NULL,
      turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
      totalSecs INTEGER NOT NULL CHECK(totalSecs > 0),
      price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
      timestamp TIMESTAMP NOT NULL,
      turnDurations TEXT NULL,
      FOREIGN KEY (clientId) REFERENCES Client(id) ON DELETE CASCADE
    );
  ''';

  static const configTable = '''
    CREATE TABLE IF NOT EXISTS Config (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      defaultHours INTEGER NOT NULL,
      defaultMins INTEGER NOT NULL,
      defaultSecs INTEGER NOT NULL,
      turnArounds INTEGER NOT NULL CHECK(turnArounds > 0),
      price DECIMAL(10, 2) NOT NULL CHECK(price >= 0),
      turnDurations TEXT NULL,
      CHECK (defaultHours + defaultMins + defaultSecs > 0)
    );
  ''';

  static const sessionTable = '''
    CREATE TABLE IF NOT EXISTS ActiveSession (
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
  ''';

  static const turnPresetTable = '''
    CREATE TABLE IF NOT EXISTS TurnPreset (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kind TEXT NOT NULL DEFAULT 'maca' CHECK (kind IN ('maca', 'cadeira')),
      seconds INTEGER NOT NULL CHECK (seconds BETWEEN 1 AND 86399),
      label TEXT NULL,
      UNIQUE(kind, seconds)
    );
  ''';

  static const _recount = '''
    UPDATE Client SET bronzes = (SELECT COUNT(*) FROM Bronze WHERE clientId = Client.id)
  ''';

  Future<List<Session>> sessions() async => (await (await database).query(
    'ActiveSession',
    orderBy: 'bed',
  )).map(Session.fromMap).toList();

  // Uma falha ao armar o alarme desfaz também a mudança de virada.
  Future<Session> arm(
    Session session,
    Future<void> Function(Session) schedule,
  ) async {
    final db = await database;
    return db.transaction((tx) async {
      var saved = session;
      if (session.id == 0) {
        final id = await tx.insert('ActiveSession', session.toMap());
        saved = Session.fromMap({...session.toMap(), 'id': id});
      } else {
        final updated = await tx.update(
          'ActiveSession',
          session.toMap(),
          where: 'id = ? AND turn = ?',
          whereArgs: [session.id, session.turn - 1],
        );
        if (updated != 1) throw StateError('Virada desatualizada');
      }
      await schedule(saved);
      return saved;
    });
  }

  /// Atualiza tempos ou prazo da sessão ativa mantendo o alarme sincronizado.
  Future<Session> updateSession(
    Session session,
    Future<void> Function(Session) syncAlarm,
  ) async {
    final db = await database;
    return db.transaction((tx) async {
      final updated = await tx.update(
        'ActiveSession',
        session.toMap(),
        where: 'id = ? AND turn = ?',
        whereArgs: [session.id, session.turn],
      );
      if (updated != 1) throw StateError('Virada desatualizada');
      await syncAlarm(session);
      return session;
    });
  }

  Future<void> stop(Session session, {required bool discard}) async {
    final db = await database;
    const where = 'id = ? AND turn = ?';
    final args = [session.id, session.turn];
    final count = discard
        ? await db.delete('ActiveSession', where: where, whereArgs: args)
        : await db.update(
            'ActiveSession',
            {'deadline': null},
            where: where,
            whereArgs: args,
          );
    if (count != 1) throw StateError('Virada desatualizada');
  }

  Future<Bronze> finish(Session session) async {
    final db = await database;
    return db.transaction((tx) async {
      final removed = await tx.delete(
        'ActiveSession',
        where: 'id = ? AND turn = ? AND turn = turns',
        whereArgs: [session.id, session.turn],
      );
      if (removed != 1) throw StateError('Sessão desatualizada');
      final avgSecs = (session.totalPlannedSeconds / session.turns)
          .round()
          .clamp(1, 86399);
      final item = Bronze.toSave(
        clientId: session.clientId,
        totalSecs: avgSecs,
        turnArounds: session.turns,
        price: session.price,
        timestamp: session.startedAt,
        turnDurations: session.turnDurations,
      );
      item.id = await tx.insert('Bronze', item.toMap());
      await tx.rawUpdate(
        'UPDATE Client SET bronzes = bronzes + 1 WHERE id = ?',
        [item.clientId],
      );
      return item;
    });
  }

  Future<int> saveClient(Client client) async {
    if (client.name.trim().isEmpty ||
        Validator.validatePhoneNumber(client.phoneNumber) != null) {
      throw ArgumentError('Nome ou telefone inválido');
    }
    final db = await database;
    return db.transaction((tx) async {
      // O NOCASE do SQLite só cobre ASCII. Use a mesma comparação da busca.
      final names = await tx.query('Client', columns: ['id', 'name']);
      if (names.any(
        (row) =>
            row['id'] != client.id &&
            (row['name'] as String).trim().toLowerCase() ==
                client.name.trim().toLowerCase(),
      )) {
        throw UniqueConstraintException('name');
      }
      final data = client.toMap()..remove('bronzes');
      if (client.id == -1) return tx.insert('Client', data);
      final count = await tx.update(
        'Client',
        data,
        where: 'id = ?',
        whereArgs: [client.id],
      );
      if (count != 1) throw StateError('Cliente não encontrada');
      return client.id;
    });
  }

  Future<List<Bronze>> selectAllBronzes() async =>
      (await (await database).query('Bronze')).map(Bronze.fromMap).toList();

  Future<List<Client>> selectAllClients() async =>
      (await (await database).query('Client')).map(Client.fromMap).toList();

  Future<Config?> selectConfig() async {
    final rows = await (await database).query(
      'Config',
      limit: 1,
      orderBy: 'id DESC',
    );
    return rows.isEmpty ? null : Config.fromMap(rows.single);
  }

  Future<void> saveConfig(Config config) async {
    if (!config.valid) throw ArgumentError('Valores inválidos');
    final db = await database;
    await db.transaction((tx) async {
      await tx.delete('Config');
      await tx.insert('Config', config.toMap());
    });
  }

  Future<List<TurnPreset>> selectTurnPresets() async =>
      (await (await database).query(
        'TurnPreset',
        orderBy: "CASE kind WHEN 'maca' THEN 0 ELSE 1 END, seconds DESC",
      )).map(TurnPreset.fromMap).toList();

  Future<int> saveTurnPreset(TurnPreset preset) async {
    if (!preset.valid) throw ArgumentError('Tempo de virada inválido');
    final db = await database;
    return db.transaction((tx) async {
      final existing = await tx.query(
        'TurnPreset',
        columns: ['id'],
        where: 'kind = ? AND seconds = ? AND id != ?',
        whereArgs: [preset.kind.dbValue, preset.seconds, preset.id],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw UniqueConstraintException('seconds');
      }
      final data = preset.toMap();
      if (preset.id <= 0) return tx.insert('TurnPreset', data);
      final count = await tx.update(
        'TurnPreset',
        data,
        where: 'id = ?',
        whereArgs: [preset.id],
      );
      if (count != 1) throw StateError('Opção de virada não encontrada');
      return preset.id;
    });
  }

  Future<int> deleteTurnPreset(int id) async => (await database).delete(
    'TurnPreset',
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<int> deleteClient(Client client) async => (await database).delete(
    'Client',
    where: 'id = ?',
    whereArgs: [client.id],
  );

  Future<void> deleteYear(int year) async {
    final db = await database;
    await db.transaction((tx) async {
      await tx.delete(
        'Bronze',
        where: 'timestamp >= ? AND timestamp < ?',
        whereArgs: [DateTime(year).toString(), DateTime(year + 1).toString()],
      );
      await tx.execute(_recount);
    });
    try {
      await db.execute('VACUUM');
    } catch (_) {
      // Em aparelhos quase sem espaço livre, o VACUUM pode falhar sem
      // invalidar a exclusão já confirmada na transação.
    }
  }

  // Copie só os dados permanentes, sem substituir um arquivo SQLite em uso,
  // importar código do esquema externo ou levar alarmes para outro aparelho.
  Future<void> exportTo(String path) async {
    final copy = await openStore(path);
    try {
      final db = await database;
      await db.transaction(
        (source) => _copyData(source, copy, sourceVersion: 4),
      );
    } finally {
      await copy.close();
    }
  }

  Future<void> importFrom(String path) async {
    final source = await openDatabase(
      path,
      readOnly: true,
      singleInstance: false,
    );
    try {
      final check = await source.rawQuery('PRAGMA quick_check(1)');
      final version = await source.getVersion();
      if (!const {1, 2, 3, 4}.contains(version) ||
          check.length != 1 ||
          check.single.values.single != 'ok') {
        throw const FormatException('Backup inválido');
      }
      final target = await database;
      await _validateSchema(source, target, version: version);
      await _copyData(
        source,
        target,
        importing: true,
        sourceVersion: version,
      );
    } finally {
      await source.close();
    }
  }

  // Mesmo uma tabela vazia precisa ter o esquema esperado para sua versão.
  static Future<void> _validateSchema(
    Database source,
    Database target, {
    required int version,
  }) async {
    final tables = [
      'Client',
      'Bronze',
      'Config',
      if (version >= 3) 'TurnPreset',
    ];
    final placeholders = List.filled(tables.length, '?').join(', ');
    final entries = await source.query(
      'sqlite_master',
      columns: ['name'],
      where: "type = 'table' AND name IN ($placeholders)",
      whereArgs: tables,
    );
    if (entries.length != tables.length) {
      throw const FormatException('Tabelas ausentes');
    }
    Future<Map<String, (Object?, Object?, Object?)>> schema(
      Database db,
      String table,
    ) async => {
      for (final column in await db.rawQuery('PRAGMA table_info($table)'))
        column['name'] as String: (
          column['type'],
          column['pk'],
          column['notnull'],
        ),
    };
    for (final table in tables) {
      final sourceSchema = await schema(source, table);
      final targetSchema = await schema(target, table);
      if (mapEquals(sourceSchema, targetSchema)) continue;
      if (version < 4) {
        final legacySchema = Map<String, (Object?, Object?, Object?)>.of(
          targetSchema,
        );
        if (table == 'Bronze' || table == 'Config') {
          legacySchema.remove('turnDurations');
        } else if (table == 'TurnPreset') {
          legacySchema.remove('kind');
        }
        if (mapEquals(sourceSchema, legacySchema)) continue;
      }
      throw const FormatException('Estrutura de backup incompatível');
    }
  }

  static Future<void> _copyData(
    DatabaseExecutor source,
    Database target, {
    bool importing = false,
    required int sourceVersion,
  }) async {
    final configs = await source.query('Config', orderBy: 'id DESC', limit: 1);
    if (configs.isEmpty) throw const FormatException('Configuração ausente');
    final config = Config.fromMap(configs.single);
    if (!config.valid) throw const FormatException('Configuração inválida');
    final copyPresets = sourceVersion >= 3;
    final presetRows = copyPresets
        ? await source.query('TurnPreset', orderBy: 'seconds DESC')
        : const <Map<String, Object?>>[];
    await target.transaction((tx) async {
      if ((await tx.query('ActiveSession', limit: 1)).isNotEmpty) {
        throw StateError('Há macas em uso');
      }
      await tx.delete('Bronze');
      await tx.delete('Client');
      await tx.delete('Config');
      await tx.delete('TurnPreset');
      await tx.insert('Config', config.toMap());
      if (copyPresets) {
        final seenKeys = <(TurnPresetKind, int)>{};
        for (final row in presetRows) {
          final preset = TurnPreset.fromMap(row);
          if (!preset.valid ||
              (importing && preset.id <= 0) ||
              !seenKeys.add((preset.kind, preset.seconds))) {
            throw const FormatException('Opção de virada inválida');
          }
          await tx.insert('TurnPreset', {'id': preset.id, ...preset.toMap()});
        }
        if (sourceVersion == 3) {
          await _seedDefaultPresets(tx, includeMaca: false);
        }
      } else {
        await _seedDefaultPresets(tx);
        await tx.insert(
          'TurnPreset',
          {
            'kind': TurnPresetKind.maca.dbValue,
            'seconds': config.seconds,
            'label': null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      final names = <String>{};
      for (final row in await source.query('Client')) {
        final client = Client.fromMap(row);
        if (client.name.trim().isEmpty) {
          throw const FormatException('Nome inválido');
        }
        if (importing &&
            (client.id <= 0 ||
                !names.add(client.name.trim().toLowerCase()) ||
                Validator.validatePhoneNumber(client.phoneNumber) != null ||
                client.since.toString() != row['since'])) {
          throw const FormatException('Cadastro inválido');
        }
        await tx.insert('Client', {
          'id': client.id,
          ...client.toMap(),
          'bronzes': 0,
        });
      }
      for (final row in await source.query('Bronze')) {
        final item = Bronze.fromMap(row);
        if (importing &&
            (item.id <= 0 || item.timestamp.toString() != row['timestamp'])) {
          throw const FormatException('Bronze inválido');
        }
        await tx.insert('Bronze', {'id': item.id, ...item.toMap()});
      }
      await tx.execute(_recount);
    });
  }
}
