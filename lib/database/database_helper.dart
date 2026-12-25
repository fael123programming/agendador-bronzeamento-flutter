import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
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

  static Future<Database> openStore(String path) => openDatabase(
    path,
    version: 2,
    onConfigure: (db) => db.execute(enableForeignKeys),
    onCreate: (db, version) async {
      await db.execute(clientTable);
      await db.execute(bronzeTable);
      await db.execute(configTable);
      await db.execute(sessionTable);
    },
    onUpgrade: (db, old, version) async {
      if (old < 2) {
        await db.execute(sessionTable);
        await db.execute(_clientIndex);
        await db.execute(_recount);
      }
    },
    onOpen: (db) => db.execute(_clientIndex),
  );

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
      CHECK (defaultHours + defaultMins + defaultSecs > 0)
    );
  ''';

  static const sessionTable = '''
    CREATE TABLE IF NOT EXISTS ActiveSession (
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
      final item = Bronze.toSave(
        clientId: session.clientId,
        totalSecs: session.seconds,
        turnArounds: session.turns,
        price: session.price,
        timestamp: session.startedAt,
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
      await db.transaction((source) => _copyData(source, copy));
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
      if (!const {1, 2}.contains(await source.getVersion()) ||
          check.length != 1 ||
          check.single.values.single != 'ok') {
        throw const FormatException('Backup inválido');
      }
      final target = await database;
      await _validateSchema(source, target);
      await _copyData(source, target, importing: true);
    } finally {
      await source.close();
    }
  }

  // Mesmo uma tabela vazia precisa ter o esquema das versões 1 e 2.
  static Future<void> _validateSchema(Database source, Database target) async {
    const tables = ['Client', 'Bronze', 'Config'];
    final entries = await source.query(
      'sqlite_master',
      columns: ['name'],
      where: "type = 'table' AND name IN (?, ?, ?)",
      whereArgs: tables,
    );
    if (entries.length != tables.length) {
      throw const FormatException('Tabelas ausentes');
    }
    for (final table in tables) {
      Future<Map<String, (Object?, Object?, Object?)>> schema(
        Database db,
      ) async => {
        for (final column in await db.rawQuery('PRAGMA table_info($table)'))
          column['name'] as String: (
            column['type'],
            column['pk'],
            column['notnull'],
          ),
      };
      if (!mapEquals(await schema(source), await schema(target))) {
        throw const FormatException('Estrutura de backup incompatível');
      }
    }
  }

  static Future<void> _copyData(
    DatabaseExecutor source,
    Database target, {
    bool importing = false,
  }) async {
    final configs = await source.query('Config', orderBy: 'id DESC', limit: 1);
    if (configs.isEmpty) throw const FormatException('Configuração ausente');
    final config = Config.fromMap(configs.single);
    if (!config.valid) throw const FormatException('Configuração inválida');
    await target.transaction((tx) async {
      if ((await tx.query('ActiveSession', limit: 1)).isNotEmpty) {
        throw StateError('Há macas em uso');
      }
      await tx.delete('Bronze');
      await tx.delete('Client');
      await tx.delete('Config');
      await tx.insert('Config', config.toMap());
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
