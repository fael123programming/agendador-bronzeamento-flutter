import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:decimal/decimal.dart';

String encodeTurnDurations(List<int> durations) => durations.join(',');

List<int>? parseTurnDurations(Object? raw, int expectedCount) {
  if (raw == null) return null;
  if (raw is! String) throw const FormatException('Tempos das viradas inválidos');
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final parts = trimmed.split(',');
  if (parts.length != expectedCount) {
    throw const FormatException('Quantidade de tempos incompatível');
  }
  final parsed = <int>[];
  for (final part in parts) {
    final value = int.tryParse(part.trim());
    if (value == null || value < 1 || value > 86399) {
      throw const FormatException('Tempo de virada inválido');
    }
    parsed.add(value);
  }
  return List.unmodifiable(parsed);
}

enum TurnStage {
  maca('Maca', 'Deitada na maca'),
  cadeira('Cadeira', 'Sentada na cadeira'),
  brucos('Maca (de bruços)', 'Deitada de bruços na maca');

  const TurnStage(this.shortLabel, this.description);
  final String shortLabel;
  final String description;

  TurnPresetKind get presetKind =>
      this == TurnStage.cadeira ? TurnPresetKind.cadeira : TurnPresetKind.maca;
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

  TurnPresetKind get presetKind => stage.presetKind;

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

  static TurnPresetKind kindForTurn(int turn) =>
      forTurn(turn)?.presetKind ?? TurnPresetKind.maca;
}

/// A maca continua na virada atual até a confirmação explícita da atendente.
class Session {
  static const int maxTurns = 6;
  static const int defaultTurns = 6;

  Session({
    required this.id,
    required this.bed,
    required this.clientId,
    required this.seconds,
    required this.turns,
    required this.price,
    required this.startedAt,
    required this.turn,
    required this.deadline,
    List<int>? turnDurations,
    this.packageId,
  }) : turnDurations = List.unmodifiable(
         turnDurations != null && turnDurations.length == turns
             ? turnDurations
             : List.filled(turns, seconds),
       );

  final int id, bed, clientId, seconds, turns, turn;
  final Decimal price;
  final DateTime startedAt;
  // Um prazo nulo indica que a atendente encerrou a virada antes da hora.
  final DateTime? deadline;
  final List<int> turnDurations;
  final int? packageId;

  bool get last => turn == turns;
  int get alarmId => id * maxTurns + turn;
  String get payload => 'maca/$id/$turn/${deadline?.microsecondsSinceEpoch}';
  String get action => last ? 'finish' : 'next';
  String get actionLabel => last ? 'Salvar bronze' : 'Próxima virada';
  TurnStep? get currentStep => TurnStep.forTurn(turn);
  TurnStep? get nextStep => last ? null : TurnStep.forTurn(turn + 1);

  int durationForTurn(int number) =>
      number >= 1 && number <= turnDurations.length
          ? turnDurations[number - 1]
          : seconds;

  int? get nextTurnSeconds => last ? null : durationForTurn(turn + 1);

  int get totalPlannedSeconds => turnDurations.fold(0, (a, b) => a + b);

  int remaining(DateTime now) {
    final us = deadline?.difference(now).inMicroseconds ?? 0;
    return ((us + 999999) ~/ 1000000).clamp(0, seconds);
  }

  Session withTurn(
    int number,
    DateTime? end, {
    int? turnSeconds,
    List<int>? durations,
  }) {
    final nextDurations = List<int>.of(durations ?? turnDurations);
    final chosenSeconds = turnSeconds ??
        (number >= 1 && number <= nextDurations.length
            ? nextDurations[number - 1]
            : seconds);
    if (number >= 1 && number <= nextDurations.length) {
      nextDurations[number - 1] = chosenSeconds;
    }
    return Session(
      id: id,
      bed: bed,
      clientId: clientId,
      seconds: chosenSeconds,
      turns: turns,
      price: price,
      startedAt: startedAt,
      turn: number,
      deadline: end,
      turnDurations: nextDurations,
      packageId: packageId,
    );
  }

  Session withTurnDuration(int targetTurn, int newSeconds) {
    final updated = List<int>.of(turnDurations);
    if (targetTurn >= 1 && targetTurn <= updated.length) {
      updated[targetTurn - 1] = newSeconds;
    }
    return Session(
      id: id,
      bed: bed,
      clientId: clientId,
      seconds: targetTurn == turn ? newSeconds : seconds,
      turns: turns,
      price: price,
      startedAt: startedAt,
      turn: turn,
      deadline: deadline,
      turnDurations: updated,
      packageId: packageId,
    );
  }

  Session withDeadline(DateTime? end, {int? turnSeconds}) {
    final updated = List<int>.of(turnDurations);
    final currentSecs = turnSeconds ?? seconds;
    if (turn >= 1 && turn <= updated.length) {
      updated[turn - 1] = currentSecs;
    }
    return Session(
      id: id,
      bed: bed,
      clientId: clientId,
      seconds: currentSecs,
      turns: turns,
      price: price,
      startedAt: startedAt,
      turn: turn,
      deadline: end,
      turnDurations: updated,
      packageId: packageId,
    );
  }

  Map<String, Object?> toMap() => {
    'bed': bed,
    'clientId': clientId,
    'seconds': seconds,
    'turns': turns,
    'price': price.toString(),
    'startedAt': startedAt.toIso8601String(),
    'turn': turn,
    'deadline': deadline?.microsecondsSinceEpoch,
    'turnDurations': encodeTurnDurations(turnDurations),
    'packageId': packageId,
  };

  factory Session.fromMap(Map<String, Object?> row) {
    final seconds = row['seconds'] as int;
    final turns = row['turns'] as int;
    List<int>? parsedDurations;
    try {
      parsedDurations = parseTurnDurations(row['turnDurations'], turns);
    } on FormatException {
      parsedDurations = null;
    }
    return Session(
      id: row['id'] as int,
      bed: row['bed'] as int,
      clientId: row['clientId'] as int,
      seconds: seconds,
      turns: turns,
      price: Decimal.parse(row['price'] as String),
      startedAt: DateTime.parse(row['startedAt'] as String),
      turn: row['turn'] as int,
      deadline: row['deadline'] == null
          ? null
          : DateTime.fromMicrosecondsSinceEpoch(
              row['deadline'] as int,
              isUtc: true,
            ),
      turnDurations: parsedDurations,
      packageId: row['packageId'] as int?,
    );
  }
}
