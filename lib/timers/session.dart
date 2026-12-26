import 'package:decimal/decimal.dart';

enum TurnStage {
  maca('Maca', 'Deitada na maca'),
  cadeira('Cadeira', 'Sentada na cadeira'),
  brucos('Maca (de bruços)', 'Deitada de bruços na maca');

  const TurnStage(this.shortLabel, this.description);
  final String shortLabel;
  final String description;
}

/// Fluxo real do bronzeamento natural em 6 viradas:
/// 1–2 Maca (deitada): lado direito, lado esquerdo
/// 3–4 Cadeira (sentada): lado direito, lado esquerdo
/// 5–6 Maca (deitada de bruços): lado direito, lado esquerdo
class TurnStep {
  const TurnStep({
    required this.number,
    required this.stage,
    required this.side,
  });

  final int number;
  final TurnStage stage;
  final String side;

  String get label => switch (stage) {
    TurnStage.maca => 'Maca • $side',
    TurnStage.cadeira => 'Cadeira (sentada) • $side',
    TurnStage.brucos => 'Maca (de bruços) • $side',
  };

  String get shortLabel => '${stage.shortLabel} • $side';

  static const List<TurnStep> standard = [
    TurnStep(number: 1, stage: TurnStage.maca, side: 'Lado direito'),
    TurnStep(number: 2, stage: TurnStage.maca, side: 'Lado esquerdo'),
    TurnStep(number: 3, stage: TurnStage.cadeira, side: 'Lado direito'),
    TurnStep(number: 4, stage: TurnStage.cadeira, side: 'Lado esquerdo'),
    TurnStep(number: 5, stage: TurnStage.brucos, side: 'Lado direito'),
    TurnStep(number: 6, stage: TurnStage.brucos, side: 'Lado esquerdo'),
  ];

  static TurnStep? forTurn(int turn) =>
      turn >= 1 && turn <= standard.length ? standard[turn - 1] : null;
}

/// A maca continua na virada atual até a confirmação explícita da atendente.
class Session {
  static const int maxTurns = 6;
  static const int defaultTurns = 6;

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
  int get alarmId => id * maxTurns + turn;
  String get payload => 'maca/$id/$turn/${deadline?.microsecondsSinceEpoch}';
  String get action => last ? 'finish' : 'next';
  String get actionLabel => last ? 'Salvar bronze' : 'Próxima virada';
  TurnStep? get currentStep => TurnStep.forTurn(turn);
  TurnStep? get nextStep => last ? null : TurnStep.forTurn(turn + 1);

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
