import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:decimal/decimal.dart';
import 'package:get/get.dart';

class Bronze {
  late int id;
  final int clientId;
  final int totalSecs;
  final int turnArounds;
  final Decimal price;
  final DateTime timestamp;

  Bronze({
    required this.id,
    required this.clientId,
    required this.totalSecs,
    required this.turnArounds,
    required this.price,
    required this.timestamp,
  });

  Bronze.toSave({
    required this.clientId,
    required this.totalSecs,
    required this.turnArounds,
    required this.price,
    required this.timestamp,
  }) {
    id = -1;
  }

  static Bronze fromMap(Map<String, dynamic> map) {
    try {
      return Bronze(
        id: map['id'],
        clientId: map['clientId'],
        totalSecs: map['totalSecs'],
        turnArounds: map['turnArounds'],
        price: Decimal.parse(map['price'].toString()),
        timestamp: DateTime.parse(map['timestamp']),
      );
    } catch (e) {
      throw FormatException('Invalid bronze data: $e');
    }
  }

  Map<String, Object?> toMap() {
    return {
      'clientId': clientId,
      'totalSecs': totalSecs,
      'turnArounds': turnArounds,
      'price': price.toString(),
      'timestamp': timestamp.toString(),
    };
  }

  @override
  String toString() {
    return toMap().toString();
  }

  @override
  bool operator ==(Object other) {
    return other is Bronze && id == other.id;
  }

  @override
  int get hashCode => id.hashCode;
}

class BronzeController extends GetxController {
  RxList<Bronze> bronzes = <Bronze>[].obs;
  Future<void> fetch() async {
    bronzes.value = await DatabaseHelper().selectAllBronzes();
  }

  void recorded(Bronze item) {
    bronzes.add(item);
    final clients = Get.find<ClientController>();
    final client = clients.findById(item.clientId);
    if (client != null) client.bronzes.value++;
    if (clients.sortingMethod.value == SortingMethod.bronzes) clients.sort();
  }

  Future<void> deleteBronzesOfYear(int year) async {
    await DatabaseHelper().deleteYear(year);
    await fetch();
    await Get.find<ClientController>().fetch();
  }
}
