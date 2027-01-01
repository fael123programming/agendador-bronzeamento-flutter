import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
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
    version: 8,
    onConfigure: (db) => db.execute(enableForeignKeys),
    onCreate: (db, version) async {
      await db.execute(clientTable);
      await db.execute(packageTable);
      await db.execute(bronzeTable);
      await db.execute(configTable);
      await db.execute(sessionTable);
      await db.execute(turnPresetTable);
      await db.execute(brandProfileTable);
      await db.execute(weeklyAdTable);
      await db.execute(customAdTable);
      await db.execute(whatsappSettingsTable);
      await db.execute(whatsappTemplateTable);
      await _seedDefaultPresets(db);
    },
    onUpgrade: (db, old, version) async {
      if (old < 5) {
        await db.execute(packageTable);
        await db.execute(_packageIndex);
      }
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
      if (old < 5) {
        if (!await _hasColumn(db, 'Bronze', 'packageId')) {
          await db.execute(
            'ALTER TABLE Bronze ADD COLUMN packageId INTEGER NULL REFERENCES BronzePackage(id) ON DELETE SET NULL',
          );
        }
        if (!await _hasColumn(db, 'Bronze', 'packageSeq')) {
          await db.execute(
            'ALTER TABLE Bronze ADD COLUMN packageSeq INTEGER NULL',
          );
        }
        if (!await _hasColumn(db, 'Bronze', 'packageTotal')) {
          await db.execute(
            'ALTER TABLE Bronze ADD COLUMN packageTotal INTEGER NULL',
          );
        }
        if (!await _hasColumn(db, 'ActiveSession', 'packageId')) {
          await db.execute(
            'ALTER TABLE ActiveSession ADD COLUMN packageId INTEGER NULL REFERENCES BronzePackage(id) ON DELETE RESTRICT',
          );
        }
      }
      if (old < 6) {
        await db.execute(brandProfileTable);
        await db.execute(weeklyAdTable);
      }
      if (old < 7) {
        if (!await _hasColumn(db, 'BrandProfile', 'logoPath')) {
          await db.execute(
            'ALTER TABLE BrandProfile ADD COLUMN logoPath TEXT NULL',
          );
        }
        if (!await _hasColumn(db, 'WeeklyAdState', 'extrasJson')) {
          await db.execute(
            'ALTER TABLE WeeklyAdState ADD COLUMN extrasJson TEXT NULL',
          );
        }
        await db.execute(customAdTable);
      }
      if (old < 8) {
        await db.execute(whatsappSettingsTable);
        await db.execute(whatsappTemplateTable);
      }
    },
    onOpen: (db) async {
      await db.execute(_clientIndex);
      await db.execute(_packageIndex);
    },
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

  static const _packageIndex =
      'CREATE INDEX IF NOT EXISTS package_client ON BronzePackage(clientId)';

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

  static const packageTable = '''
    CREATE TABLE IF NOT EXISTS BronzePackage (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      clientId INTEGER NOT NULL,
      totalBronzes INTEGER NOT NULL CHECK (totalBronzes > 0),
      usedBronzes INTEGER NOT NULL DEFAULT 0 CHECK (usedBronzes >= 0 AND usedBronzes <= totalBronzes),
      price DECIMAL(10, 2) NOT NULL CHECK (price >= 0),
      createdAt TIMESTAMP NOT NULL,
      observations TEXT NULL,
      FOREIGN KEY (clientId) REFERENCES Client(id) ON DELETE CASCADE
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
      packageId INTEGER NULL REFERENCES BronzePackage(id) ON DELETE SET NULL,
      packageSeq INTEGER NULL,
      packageTotal INTEGER NULL,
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
      turnDurations TEXT NULL,
      packageId INTEGER NULL REFERENCES BronzePackage(id) ON DELETE RESTRICT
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

  static const brandProfileTable = '''
    CREATE TABLE IF NOT EXISTS BrandProfile (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      brandName TEXT NOT NULL,
      subtitle TEXT NOT NULL,
      whatsapp TEXT NOT NULL,
      instagram TEXT NOT NULL,
      cta TEXT NOT NULL,
      extraServices TEXT NOT NULL,
      showExtraServices INTEGER NOT NULL DEFAULT 0 CHECK (showExtraServices IN (0, 1)),
      city TEXT NOT NULL,
      logoPath TEXT NULL
    );
  ''';

  static const weeklyAdTable = '''
    CREATE TABLE IF NOT EXISTS WeeklyAdState (
      weekKey TEXT NOT NULL,
      weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
      style TEXT NOT NULL,
      format TEXT NOT NULL,
      weather TEXT NOT NULL,
      kicker TEXT NOT NULL,
      headline TEXT NOT NULL,
      subheadline TEXT NOT NULL,
      highlight TEXT NOT NULL,
      copyIndex INTEGER NOT NULL DEFAULT 0,
      photoPath TEXT NULL,
      showExtraServices INTEGER NOT NULL DEFAULT 0 CHECK (showExtraServices IN (0, 1)),
      published INTEGER NOT NULL DEFAULT 0 CHECK (published IN (0, 1)),
      extrasJson TEXT NULL,
      PRIMARY KEY (weekKey, weekday)
    );
  ''';

  static const customAdTable = '''
    CREATE TABLE IF NOT EXISTS CustomAdDraft (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      category TEXT NOT NULL,
      title TEXT NOT NULL,
      style TEXT NOT NULL,
      format TEXT NOT NULL,
      weather TEXT NOT NULL,
      kicker TEXT NOT NULL,
      headline TEXT NOT NULL,
      subheadline TEXT NOT NULL,
      highlight TEXT NOT NULL,
      photoPath TEXT NULL,
      showExtraServices INTEGER NOT NULL DEFAULT 0 CHECK (showExtraServices IN (0, 1)),
      published INTEGER NOT NULL DEFAULT 0 CHECK (published IN (0, 1)),
      createdAt TEXT NOT NULL,
      extrasJson TEXT NULL
    );
  ''';

  static const whatsappSettingsTable = '''
    CREATE TABLE IF NOT EXISTS WhatsAppSettings (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      voice TEXT NOT NULL DEFAULT 'personal' CHECK (voice IN ('personal', 'studio'))
    );
  ''';

  static const whatsappTemplateTable = '''
    CREATE TABLE IF NOT EXISTS WhatsAppTemplate (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      topic TEXT NOT NULL,
      title TEXT NOT NULL,
      body TEXT NOT NULL,
      createdAt TEXT NOT NULL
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
        if (session.packageId != null) {
          final rows = await tx.query(
            'BronzePackage',
            columns: ['clientId', 'totalBronzes', 'usedBronzes'],
            where: 'id = ?',
            whereArgs: [session.packageId],
            limit: 1,
          );
          if (rows.isEmpty ||
              rows.single['clientId'] != session.clientId ||
              (rows.single['usedBronzes'] as int) >=
                  (rows.single['totalBronzes'] as int)) {
            throw StateError('Pacote indisponível ou sem saldo.');
          }
        }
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
      int? packageId = session.packageId;
      int? packageSeq;
      int? packageTotal;
      if (packageId != null) {
        final pkgRows = await tx.query(
          'BronzePackage',
          columns: ['totalBronzes', 'usedBronzes'],
          where: 'id = ?',
          whereArgs: [packageId],
          limit: 1,
        );
        if (pkgRows.isNotEmpty) {
          final total = pkgRows.single['totalBronzes'] as int;
          final used = pkgRows.single['usedBronzes'] as int;
          if (used < total) {
            final updated = await tx.rawUpdate(
              'UPDATE BronzePackage SET usedBronzes = usedBronzes + 1 WHERE id = ? AND usedBronzes < totalBronzes',
              [packageId],
            );
            if (updated == 1) {
              packageSeq = used + 1;
              packageTotal = total;
            }
          }
        } else {
          packageId = null;
        }
      }
      final item = Bronze.toSave(
        clientId: session.clientId,
        totalSecs: avgSecs,
        turnArounds: session.turns,
        price: session.price,
        timestamp: session.startedAt,
        turnDurations: session.turnDurations,
        packageId: packageId,
        packageSeq: packageSeq,
        packageTotal: packageTotal,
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

  Future<List<BronzePackage>> selectAllPackages() async =>
      (await (await database).query(
        'BronzePackage',
        orderBy: 'createdAt DESC, id DESC',
      )).map(BronzePackage.fromMap).toList();

  Future<BronzePackage> savePackage(BronzePackage pkg) async {
    if (!pkg.valid) throw ArgumentError('Pacote inválido');
    final db = await database;
    return db.transaction((tx) async {
      final cleanObs = pkg.observations?.trim();
      final normalizedObs = (cleanObs == null || cleanObs.isEmpty)
          ? null
          : cleanObs;
      if (pkg.id <= 0) {
        final id = await tx.insert('BronzePackage', pkg.toMap());
        return pkg.copyWith(
          id: id,
          observations: normalizedObs,
          clearObservations: normalizedObs == null,
        );
      }
      final existing = await tx.query(
        'BronzePackage',
        columns: ['clientId', 'usedBronzes', 'createdAt'],
        where: 'id = ?',
        whereArgs: [pkg.id],
        limit: 1,
      );
      if (existing.isEmpty) throw StateError('Pacote não encontrado');
      final row = existing.single;
      final used = row['usedBronzes'] as int;
      final activeRows = await tx.rawQuery(
        'SELECT COUNT(*) AS cnt FROM ActiveSession WHERE packageId = ?',
        [pkg.id],
      );
      final reserved = (activeRows.single['cnt'] as int?) ?? 0;
      if (pkg.totalBronzes < used + reserved) {
        throw ArgumentError(
          'A quantidade do pacote não pode ser menor que os bronzes já utilizados ou em andamento.',
        );
      }
      final count = await tx.update(
        'BronzePackage',
        {
          'totalBronzes': pkg.totalBronzes,
          'price': pkg.price.toString(),
          'observations': normalizedObs,
        },
        where: 'id = ?',
        whereArgs: [pkg.id],
      );
      if (count != 1) throw StateError('Pacote não encontrado');
      return BronzePackage(
        id: pkg.id,
        clientId: row['clientId'] as int,
        totalBronzes: pkg.totalBronzes,
        usedBronzes: used,
        price: pkg.price,
        createdAt: DateTime.parse(row['createdAt'] as String),
        observations: normalizedObs,
      );
    });
  }

  Future<int> deletePackage(int id) async {
    final db = await database;
    return db.transaction((tx) async {
      final active = await tx.query(
        'ActiveSession',
        columns: ['id'],
        where: 'packageId = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (active.isNotEmpty) {
        throw StateError('Pacote em uso em uma maca.');
      }
      return tx.delete('BronzePackage', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<BrandProfile> selectBrandProfile() async {
    final rows = await (await database).query('BrandProfile', limit: 1);
    return rows.isEmpty
        ? BrandProfile.defaults
        : BrandProfile.fromMap(rows.single);
  }

  Future<void> saveBrandProfile(BrandProfile profile) async {
    final db = await database;
    await db.insert(
      'BrandProfile',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<int, Map<String, Object?>>> selectWeeklyAds(String weekKey) async {
    final rows = await (await database).query(
      'WeeklyAdState',
      where: 'weekKey = ?',
      whereArgs: [weekKey],
    );
    return {for (final row in rows) row['weekday'] as int: row};
  }

  Future<void> saveWeeklyAd(DayAdDraft draft) async {
    final db = await database;
    await db.insert(
      'WeeklyAdState',
      draft.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteWeeklyAds(String weekKey) async {
    final db = await database;
    await db.delete(
      'WeeklyAdState',
      where: 'weekKey = ?',
      whereArgs: [weekKey],
    );
  }

  Future<List<DayAdDraft>> selectCustomAds() async {
    final rows = await (await database).query(
      'CustomAdDraft',
      orderBy: 'id DESC',
    );
    return rows.map(DayAdDraft.fromCustomMap).toList();
  }

  Future<DayAdDraft> saveCustomAd(DayAdDraft draft) async {
    final db = await database;
    final data = draft.toCustomMap()..remove('id');
    final existingId = draft.customId;
    if (existingId == null || existingId <= 0) {
      final id = await db.insert('CustomAdDraft', data);
      return draft.copyWith(customId: id);
    }
    await db.update(
      'CustomAdDraft',
      data,
      where: 'id = ?',
      whereArgs: [existingId],
    );
    return draft;
  }

  Future<int> deleteCustomAd(int id) async => (await database).delete(
    'CustomAdDraft',
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<WhatsAppVoice> selectWhatsAppVoice() async {
    final rows = await (await database).query('WhatsAppSettings', limit: 1);
    if (rows.isEmpty) return WhatsAppVoice.personal;
    return WhatsAppVoice.fromDb(rows.single['voice'] as String?);
  }

  Future<void> saveWhatsAppVoice(WhatsAppVoice voice) async {
    final db = await database;
    await db.insert(
      'WhatsAppSettings',
      {'id': 1, 'voice': voice.dbValue},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CustomWhatsAppTemplate>> selectWhatsAppTemplates() async {
    final rows = await (await database).query(
      'WhatsAppTemplate',
      orderBy: 'id DESC',
    );
    return rows.map(CustomWhatsAppTemplate.fromMap).toList();
  }

  Future<CustomWhatsAppTemplate> saveWhatsAppTemplate(
    CustomWhatsAppTemplate template,
  ) async {
    if (!template.valid) throw ArgumentError('Modelo de WhatsApp inválido');
    final db = await database;
    final data = template.toMap();
    if (template.id <= 0) {
      final id = await db.insert('WhatsAppTemplate', data);
      return template.copyWith(
        id: id,
        title: template.title.trim(),
        body: template.body.trim(),
      );
    }
    final count = await db.update(
      'WhatsAppTemplate',
      data,
      where: 'id = ?',
      whereArgs: [template.id],
    );
    if (count != 1) throw StateError('Modelo de WhatsApp não encontrado');
    return template.copyWith(
      title: template.title.trim(),
      body: template.body.trim(),
    );
  }

  Future<int> deleteWhatsAppTemplate(int id) async => (await database).delete(
    'WhatsAppTemplate',
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Verifica se um arquivo local de foto/logo ainda é referenciado em
  /// qualquer semana salva, arte do catálogo ou perfil da marca.
  Future<bool> isManagedPhotoReferenced(String photoPath) async {
    final target = photoPath.trim();
    if (target.isEmpty) return false;
    final db = await database;
    final brandRows = await db.query(
      'BrandProfile',
      columns: ['logoPath'],
      where: 'logoPath = ?',
      whereArgs: [target],
      limit: 1,
    );
    if (brandRows.isNotEmpty) return true;

    final escaped = target.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    final jsonPattern = '%"secondPhotoPath":"$escaped"%';

    final weeklyRows = await db.query(
      'WeeklyAdState',
      columns: ['weekKey'],
      where: 'photoPath = ? OR extrasJson LIKE ?',
      whereArgs: [target, jsonPattern],
      limit: 1,
    );
    if (weeklyRows.isNotEmpty) return true;

    final customRows = await db.query(
      'CustomAdDraft',
      columns: ['id'],
      where: 'photoPath = ? OR extrasJson LIKE ?',
      whereArgs: [target, jsonPattern],
      limit: 1,
    );
    return customRows.isNotEmpty;
  }

  Future<int> deleteClient(Client client) async => (await database).delete(
    'Client',
    where: 'id = ?',
    whereArgs: [client.id],
  );

  Future<void> deleteYear(int year) async {
    final db = await database;
    final start = DateTime(year).toString();
    final end = DateTime(year + 1).toString();
    await db.transaction((tx) async {
      await tx.delete(
        'Bronze',
        where: 'timestamp >= ? AND timestamp < ?',
        whereArgs: [start, end],
      );
      // Remove apenas pacotes já encerrados do ano sem vínculos em outros anos/macas.
      await tx.delete(
        'BronzePackage',
        where: '''
          createdAt >= ? AND createdAt < ?
          AND usedBronzes >= totalBronzes
          AND id NOT IN (SELECT packageId FROM Bronze WHERE packageId IS NOT NULL)
          AND id NOT IN (SELECT packageId FROM ActiveSession WHERE packageId IS NOT NULL)
        ''',
        whereArgs: [start, end],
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
        (source) => _copyData(source, copy, sourceVersion: 8),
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
      if (!const {1, 2, 3, 4, 5, 6, 7, 8}.contains(version) ||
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
      if (version >= 5) 'BronzePackage',
      if (version >= 6) 'BrandProfile',
      if (version >= 6) 'WeeklyAdState',
      if (version >= 7) 'CustomAdDraft',
      if (version >= 8) 'WhatsAppSettings',
      if (version >= 8) 'WhatsAppTemplate',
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
      if (version < 5) {
        final legacySchema = Map<String, (Object?, Object?, Object?)>.of(
          targetSchema,
        );
        if (table == 'Bronze') {
          legacySchema.remove('packageId');
          legacySchema.remove('packageSeq');
          legacySchema.remove('packageTotal');
          if (version < 4) legacySchema.remove('turnDurations');
        } else if (table == 'Config' && version < 4) {
          legacySchema.remove('turnDurations');
        } else if (table == 'TurnPreset' && version < 4) {
          legacySchema.remove('kind');
        }
        if (mapEquals(sourceSchema, legacySchema)) continue;
      }
      if (version == 6) {
        final legacySchema = Map<String, (Object?, Object?, Object?)>.of(
          targetSchema,
        );
        if (table == 'BrandProfile') {
          legacySchema.remove('logoPath');
        } else if (table == 'WeeklyAdState') {
          legacySchema.remove('extrasJson');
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
    final packageRows = sourceVersion >= 5
        ? await source.query('BronzePackage', orderBy: 'id ASC')
        : const <Map<String, Object?>>[];
    final brandRows = sourceVersion >= 6
        ? await source.query('BrandProfile', limit: 1)
        : const <Map<String, Object?>>[];
    final adRows = sourceVersion >= 6
        ? await source.query('WeeklyAdState')
        : const <Map<String, Object?>>[];
    final customAdRows = sourceVersion >= 7
        ? await source.query('CustomAdDraft', orderBy: 'id ASC')
        : const <Map<String, Object?>>[];
    final wppSettingsRows = sourceVersion >= 8
        ? await source.query('WhatsAppSettings')
        : const <Map<String, Object?>>[];
    final wppTemplateRows = sourceVersion >= 8
        ? await source.query('WhatsAppTemplate', orderBy: 'id ASC')
        : const <Map<String, Object?>>[];
    await target.transaction((tx) async {
      if ((await tx.query('ActiveSession', limit: 1)).isNotEmpty) {
        throw StateError('Há macas em uso');
      }
      await tx.delete('Bronze');
      await tx.delete('BronzePackage');
      await tx.delete('Client');
      await tx.delete('Config');
      await tx.delete('TurnPreset');
      await tx.delete('BrandProfile');
      await tx.delete('WeeklyAdState');
      await tx.delete('CustomAdDraft');
      await tx.delete('WhatsAppSettings');
      await tx.delete('WhatsAppTemplate');
      await tx.insert('Config', config.toMap());
      if (brandRows.isNotEmpty) {
        final row = brandRows.single;
        const textKeys = [
          'brandName',
          'subtitle',
          'whatsapp',
          'instagram',
          'cta',
          'extraServices',
          'city',
        ];
        final showExtras = row['showExtraServices'];
        final logoPath = row['logoPath'];
        if (textKeys.any((k) => row[k] is! String) ||
            (showExtras != 0 && showExtras != 1) ||
            (logoPath != null && logoPath is! String)) {
          throw const FormatException('Dados da marca inválidos');
        }
        final brand = BrandProfile.fromMap(row).copyWith(clearLogo: true);
        await tx.insert('BrandProfile', brand.toMap());
      }
      final weekKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
      bool isValidWeekKey(Object? raw) {
        if (raw is! String || !weekKeyPattern.hasMatch(raw)) return false;
        final parsed = DateTime.tryParse(raw);
        if (parsed == null) return false;
        final formatted =
            '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
        return formatted == raw;
      }

      for (final row in adRows) {
        final weekKey = row['weekKey'];
        final weekday = row['weekday'];
        final copyIndex = row['copyIndex'];
        final showExtras = row['showExtraServices'];
        final published = row['published'];
        final photoPath = row['photoPath'];
        final extrasJson = row['extrasJson'];
        const adTextKeys = [
          'style',
          'format',
          'weather',
          'kicker',
          'headline',
          'subheadline',
          'highlight',
        ];
        if (!isValidWeekKey(weekKey) ||
            weekday is! int ||
            weekday < 1 ||
            weekday > 7 ||
            adTextKeys.any((k) => row[k] is! String) ||
            copyIndex is! int ||
            copyIndex < 0 ||
            (showExtras != 0 && showExtras != 1) ||
            (published != 0 && published != 1) ||
            (photoPath != null && photoPath is! String) ||
            (extrasJson != null && extrasJson is! String)) {
          throw const FormatException('Anúncio semanal inválido');
        }
        final draft = DayAdDraft.fromMap(row, date: DateTime(2026));
        await tx.insert('WeeklyAdState', draft.toMap(stripLocalPhotos: true));
      }
      bool isValidIsoTimestamp(Object? raw) {
        if (raw is! String || raw.trim().isEmpty) return false;
        final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
        if (match == null) return false;
        final y = int.parse(match.group(1)!);
        final m = int.parse(match.group(2)!);
        final d = int.parse(match.group(3)!);
        final check = DateTime(y, m, d);
        if (check.year != y || check.month != m || check.day != d) {
          return false;
        }
        return DateTime.tryParse(raw) != null;
      }

      final seenCustomIds = <int>{};
      for (final row in customAdRows) {
        final id = row['id'];
        final showExtras = row['showExtraServices'];
        final published = row['published'];
        final photoPath = row['photoPath'];
        final extrasJson = row['extrasJson'];
        final createdAt = row['createdAt'];
        const customTextKeys = [
          'category',
          'title',
          'style',
          'format',
          'weather',
          'kicker',
          'headline',
          'subheadline',
          'highlight',
          'createdAt',
        ];
        if ((importing &&
                (id is! int || id <= 0 || !seenCustomIds.add(id))) ||
            customTextKeys.any((k) => row[k] is! String) ||
            !isValidIsoTimestamp(createdAt) ||
            (showExtras != 0 && showExtras != 1) ||
            (published != 0 && published != 1) ||
            (photoPath != null && photoPath is! String) ||
            (extrasJson != null && extrasJson is! String)) {
          throw const FormatException('Arte do catálogo inválida');
        }
        final draft = DayAdDraft.fromCustomMap(row);
        await tx.insert(
          'CustomAdDraft',
          draft.toCustomMap(stripLocalPhotos: true),
        );
      }
      if (wppSettingsRows.length > 1) {
        throw const FormatException('Configuração de WhatsApp inválida');
      }
      if (wppSettingsRows.isNotEmpty) {
        final row = wppSettingsRows.single;
        final id = row['id'];
        final voice = row['voice'];
        if (id != 1 ||
            voice is! String ||
            !const {'personal', 'studio'}.contains(voice)) {
          throw const FormatException('Configuração de WhatsApp inválida');
        }
        await tx.insert('WhatsAppSettings', {'id': 1, 'voice': voice});
      }
      final seenWppTemplateIds = <int>{};
      for (final row in wppTemplateRows) {
        final id = row['id'];
        final topic = row['topic'];
        final title = row['title'];
        final body = row['body'];
        final createdAt = row['createdAt'];
        if ((importing &&
                (id is! int || id <= 0 || !seenWppTemplateIds.add(id))) ||
            topic is! String ||
            !WhatsAppTopic.isValidDbValue(topic) ||
            title is! String ||
            body is! String ||
            !isValidIsoTimestamp(createdAt)) {
          throw const FormatException('Modelo de WhatsApp inválido');
        }
        final item = CustomWhatsAppTemplate.fromMap(row);
        if (!item.valid) {
          throw const FormatException('Modelo de WhatsApp inválido');
        }
        await tx.insert('WhatsAppTemplate', {
          if (item.id > 0) 'id': item.id,
          ...item.toMap(),
        });
      }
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
      final packageOwners = <int, int>{};
      for (final row in packageRows) {
        final pkg = BronzePackage.fromMap(row);
        if (!pkg.valid ||
            (importing &&
                (pkg.id <= 0 || pkg.createdAt.toString() != row['createdAt']))) {
          throw const FormatException('Pacote inválido');
        }
        packageOwners[pkg.id] = pkg.clientId;
        await tx.insert('BronzePackage', {'id': pkg.id, ...pkg.toMap()});
      }
      for (final row in await source.query('Bronze')) {
        final item = Bronze.fromMap(row);
        if (importing &&
            (item.id <= 0 ||
                item.timestamp.toString() != row['timestamp'] ||
                (item.packageId != null &&
                    packageOwners[item.packageId] != item.clientId))) {
          throw const FormatException('Bronze inválido');
        }
        await tx.insert('Bronze', {'id': item.id, ...item.toMap()});
      }
      await tx.execute(_recount);
    });
  }
}
