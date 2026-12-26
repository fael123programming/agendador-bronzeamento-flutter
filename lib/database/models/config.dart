import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:decimal/decimal.dart';
import 'package:get/get.dart';

class Config {
  final int defaultHours, defaultMins, defaultSecs, turnArounds;
  final Decimal price;
  const Config({
    required this.defaultHours,
    required this.defaultMins,
    required this.defaultSecs,
    required this.turnArounds,
    required this.price,
  });

  int get seconds => defaultHours * 3600 + defaultMins * 60 + defaultSecs;
  bool get valid =>
      defaultHours >= 0 &&
      defaultHours < 24 &&
      defaultMins >= 0 &&
      defaultMins < 60 &&
      defaultSecs >= 0 &&
      defaultSecs < 60 &&
      seconds > 0 &&
      turnArounds >= 1 &&
      turnArounds <= Session.maxTurns &&
      price >= Decimal.zero;

  factory Config.fromMap(Map<String, dynamic> map) => Config(
    defaultHours: map['defaultHours'],
    defaultMins: map['defaultMins'],
    defaultSecs: map['defaultSecs'],
    turnArounds: map['turnArounds'],
    price: Decimal.parse(map['price'].toString()),
  );

  Map<String, Object?> toMap() => {
    'defaultHours': defaultHours,
    'defaultMins': defaultMins,
    'defaultSecs': defaultSecs,
    'turnArounds': turnArounds,
    'price': price.toString(),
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
