import 'package:decimal/decimal.dart';

/// A maca continua na virada atual até a confirmação explícita da atendente.
class Session {
  const Session({
    required this.id,
    required this.bed,
    required this.clientId,
    required this.seconds,
    required this.turns,
    required this.price,
    required this.startedAt,
    required this.turn,
    required this.deadline,
  });

  final int id, bed, clientId, seconds, turns, turn;
  final Decimal price;
  final DateTime startedAt;
  // Um prazo nulo indica que a atendente encerrou a virada antes da hora.
  final DateTime? deadline;

  bool get last => turn == turns;
  int get alarmId => id * 4 + turn;
  String get payload => 'maca/$id/$turn/${deadline?.microsecondsSinceEpoch}';
  String get action => last ? 'finish' : 'next';
  String get actionLabel => last ? 'Salvar bronze' : 'Próxima virada';

  int remaining(DateTime now) {
    final us = deadline?.difference(now).inMicroseconds ?? 0;
    return ((us + 999999) ~/ 1000000).clamp(0, seconds);
  }

  Session withTurn(int number, DateTime? end) => Session(
    id: id,
    bed: bed,
    clientId: clientId,
    seconds: seconds,
    turns: turns,
    price: price,
    startedAt: startedAt,
    turn: number,
    deadline: end,
  );

  Map<String, Object?> toMap() => {
    'bed': bed,
    'clientId': clientId,
    'seconds': seconds,
    'turns': turns,
    'price': price.toString(),
    'startedAt': startedAt.toIso8601String(),
    'turn': turn,
    'deadline': deadline?.microsecondsSinceEpoch,
  };

  factory Session.fromMap(Map<String, Object?> row) => Session(
    id: row['id'] as int,
    bed: row['bed'] as int,
    clientId: row['clientId'] as int,
    seconds: row['seconds'] as int,
    turns: row['turns'] as int,
    price: Decimal.parse(row['price'] as String),
    startedAt: DateTime.parse(row['startedAt'] as String),
    turn: row['turn'] as int,
    deadline: row['deadline'] == null
        ? null
        : DateTime.fromMicrosecondsSinceEpoch(
            row['deadline'] as int,
            isUtc: true,
          ),
  );
}
