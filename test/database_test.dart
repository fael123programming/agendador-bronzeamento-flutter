import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'support.dart';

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
          await db.execute(DatabaseHelper.bronzeTable);
          await db.execute(DatabaseHelper.configTable);
        },
      );
      await legacy.insert('Config', defaults().toMap());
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
        ).toMap(),
      );
      await legacy.close();
      expect((await f.db.database).path, file);
      expect((await f.db.selectAllClients()).single.bronzes.value, 1);
      expect((await f.db.selectConfig())!.seconds, 10);
      expect(
        (await f.db.selectAllBronzes()).single.price,
        Decimal.parse('30.5'),
      );
      expect(await f.db.sessions(), isEmpty);
      await f.timers.start(1, defaults());
      expect(await f.db.sessions(), hasLength(1));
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
}
