import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:decimal/decimal.dart';
import 'package:get/get.dart';

class Config {
  final int defaultHours, defaultMins, defaultSecs, turnArounds;
  final Decimal price;
  final List<int>? turnDurations;

  const Config({
    required this.defaultHours,
    required this.defaultMins,
    required this.defaultSecs,
    required this.turnArounds,
    required this.price,
    this.turnDurations,
  });

  static List<int> buildStageDurations({
    required int turns,
    required int macaSeconds,
    required int chairSeconds,
  }) => List.unmodifiable([
    for (var turn = 1; turn <= turns; turn++)
      TurnStep.kindForTurn(turn) == TurnPresetKind.cadeira
          ? chairSeconds
          : macaSeconds,
  ]);

  int get seconds => defaultHours * 3600 + defaultMins * 60 + defaultSecs;

  List<int> get durations =>
      turnDurations != null && turnDurations!.length == turnArounds
          ? turnDurations!
          : List.unmodifiable(
              List.filled(turnArounds > 0 ? turnArounds : 0, seconds),
            );

  int durationForTurn(int turn) =>
      turn >= 1 && turn <= durations.length ? durations[turn - 1] : seconds;

  int get macaSeconds => durations.isNotEmpty ? durations.first : seconds;

  int get chairSeconds => turnArounds >= 3 && durations.length >= 3
      ? durations[2]
      : TurnPreset.defaultCadeiraDuration;

  int get totalPlannedSeconds => durations.fold(0, (a, b) => a + b);

  bool get uniformDuration => durations.toSet().length <= 1;

  Config withPrice(Decimal value) => Config(
    defaultHours: defaultHours,
    defaultMins: defaultMins,
    defaultSecs: defaultSecs,
    turnArounds: turnArounds,
    price: value,
    turnDurations: turnDurations,
  );

  bool get valid {
    if (defaultHours < 0 ||
        defaultHours >= 24 ||
        defaultMins < 0 ||
        defaultMins >= 60 ||
        defaultSecs < 0 ||
        defaultSecs >= 60 ||
        seconds <= 0 ||
        turnArounds < 1 ||
        turnArounds > Session.maxTurns ||
        price < Decimal.zero) {
      return false;
    }
    if (turnDurations != null) {
      if (turnDurations!.length != turnArounds) return false;
      for (final d in turnDurations!) {
        if (d < 1 || d > 86399) return false;
      }
    }
    return true;
  }

  factory Config.fromMap(Map<String, dynamic> map) {
    final turns = map['turnArounds'] as int;
    return Config(
      defaultHours: map['defaultHours'] as int,
      defaultMins: map['defaultMins'] as int,
      defaultSecs: map['defaultSecs'] as int,
      turnArounds: turns,
      price: Decimal.parse(map['price'].toString()),
      turnDurations: parseTurnDurations(map['turnDurations'], turns),
    );
  }

  Map<String, Object?> toMap() => {
    'defaultHours': defaultHours,
    'defaultMins': defaultMins,
    'defaultSecs': defaultSecs,
    'turnArounds': turnArounds,
    'price': price.toString(),
    'turnDurations': encodeTurnDurations(durations),
  };
}

class ConfigController extends GetxController {
  final current = Rxn<Config>();
  Future<void> fetch() async =>
      current.value = await DatabaseHelper().selectConfig();

  Future<void> save(Config value) async {
    await DatabaseHelper().saveConfig(value);
    current.value = value;
  }
}
