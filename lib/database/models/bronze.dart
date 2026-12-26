import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:decimal/decimal.dart';
import 'package:get/get.dart';

class Bronze {
  late int id;
  final int clientId;
  final int totalSecs;
  final int turnArounds;
  final Decimal price;
  final DateTime timestamp;
  final List<int>? turnDurations;
  final int? packageId;
  final int? packageSeq;
  final int? packageTotal;

  Bronze({
    required this.id,
    required this.clientId,
    required this.totalSecs,
    required this.turnArounds,
    required this.price,
    required this.timestamp,
    this.turnDurations,
    this.packageId,
    this.packageSeq,
    this.packageTotal,
  });

  Bronze.toSave({
    required this.clientId,
    required this.totalSecs,
    required this.turnArounds,
    required this.price,
    required this.timestamp,
    this.turnDurations,
    this.packageId,
    this.packageSeq,
    this.packageTotal,
  }) {
    id = -1;
  }

  int get sessionTotalSeconds => turnDurations == null
      ? totalSecs * turnArounds
      : turnDurations!.fold(0, (a, b) => a + b);

  bool get hasVaryingTurns =>
      turnDurations != null && turnDurations!.toSet().length > 1;

  bool get isFromPackage => packageId != null || packageSeq != null;

  String? get packageBadge {
    if (!isFromPackage) return null;
    if (packageSeq != null && packageTotal != null) {
      return 'Pacote $packageSeq/$packageTotal';
    }
    return 'Pacote';
  }

  static Bronze fromMap(Map<String, dynamic> map) {
    try {
      final turns = map['turnArounds'] as int;
      final packageSeq = map['packageSeq'] as int?;
      final packageTotal = map['packageTotal'] as int?;
      if (packageSeq != null && packageSeq < 1) {
        throw const FormatException('Sequência de pacote inválida');
      }
      if (packageTotal != null && packageTotal < 1) {
        throw const FormatException('Total de pacote inválido');
      }
      if (packageSeq != null &&
          packageTotal != null &&
          packageSeq > packageTotal) {
        throw const FormatException('Sequência maior que o total do pacote');
      }
      return Bronze(
        id: map['id'] as int,
        clientId: map['clientId'] as int,
        totalSecs: map['totalSecs'] as int,
        turnArounds: turns,
        price: Decimal.parse(map['price'].toString()),
        timestamp: DateTime.parse(map['timestamp'] as String),
        turnDurations: parseTurnDurations(map['turnDurations'], turns),
        packageId: map['packageId'] as int?,
        packageSeq: packageSeq,
        packageTotal: packageTotal,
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
      'turnDurations': turnDurations == null
          ? null
          : encodeTurnDurations(turnDurations!),
      'packageId': packageId,
      'packageSeq': packageSeq,
      'packageTotal': packageTotal,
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
    if (Get.isRegistered<PackageController>()) {
      await Get.find<PackageController>().fetch();
    }
  }
}
