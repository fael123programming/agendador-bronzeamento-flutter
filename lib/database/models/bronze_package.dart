import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:decimal/decimal.dart';
import 'package:get/get.dart';

class BronzePackage {
  late int id;
  final int clientId;
  final int totalBronzes;
  final int usedBronzes;
  final Decimal price;
  final DateTime createdAt;
  final String? observations;

  BronzePackage({
    required this.id,
    required this.clientId,
    required this.totalBronzes,
    required this.usedBronzes,
    required this.price,
    required this.createdAt,
    this.observations,
  });

  BronzePackage.toSave({
    required this.clientId,
    required this.totalBronzes,
    this.usedBronzes = 0,
    required this.price,
    DateTime? createdAt,
    this.observations,
  }) : createdAt = createdAt ?? DateTime.now() {
    id = -1;
  }

  int get remainingBronzes =>
      (totalBronzes - usedBronzes).clamp(0, totalBronzes);

  bool get isActive => usedBronzes < totalBronzes;

  bool get valid =>
      clientId > 0 &&
      totalBronzes >= 1 &&
      usedBronzes >= 0 &&
      usedBronzes <= totalBronzes &&
      price >= Decimal.zero;

  BronzePackage copyWith({
    int? id,
    int? clientId,
    int? totalBronzes,
    int? usedBronzes,
    Decimal? price,
    DateTime? createdAt,
    String? observations,
    bool clearObservations = false,
  }) => BronzePackage(
    id: id ?? this.id,
    clientId: clientId ?? this.clientId,
    totalBronzes: totalBronzes ?? this.totalBronzes,
    usedBronzes: usedBronzes ?? this.usedBronzes,
    price: price ?? this.price,
    createdAt: createdAt ?? this.createdAt,
    observations: clearObservations ? null : (observations ?? this.observations),
  );

  static BronzePackage fromMap(Map<String, dynamic> map) {
    try {
      final rawObs = map['observations'];
      if (rawObs != null && rawObs is! String) {
        throw const FormatException('Observações inválidas');
      }
      final obs = (rawObs as String?)?.trim();
      return BronzePackage(
        id: map['id'] as int,
        clientId: map['clientId'] as int,
        totalBronzes: map['totalBronzes'] as int,
        usedBronzes: map['usedBronzes'] as int,
        price: Decimal.parse(map['price'].toString()),
        createdAt: DateTime.parse(map['createdAt'] as String),
        observations: (obs == null || obs.isEmpty) ? null : obs,
      );
    } catch (e) {
      throw FormatException('Invalid package data: $e');
    }
  }

  Map<String, Object?> toMap() {
    final cleanObs = observations?.trim();
    return {
      'clientId': clientId,
      'totalBronzes': totalBronzes,
      'usedBronzes': usedBronzes,
      'price': price.toString(),
      'createdAt': createdAt.toString(),
      'observations': (cleanObs == null || cleanObs.isEmpty) ? null : cleanObs,
    };
  }

  @override
  bool operator ==(Object other) => other is BronzePackage && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class PackageController extends GetxController {
  final packages = <BronzePackage>[].obs;

  Future<void> fetch() async {
    packages.assignAll(await DatabaseHelper().selectAllPackages());
  }

  BronzePackage? findById(int id) {
    for (final p in packages) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Todos os pacotes de uma cliente (ativos primeiro por ordem de contratação,
  /// depois concluídos do mais recente ao mais antigo).
  List<BronzePackage> forClient(int clientId) {
    final list = packages.where((p) => p.clientId == clientId).toList();
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.isActive
          ? a.createdAt.compareTo(b.createdAt)
          : b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  /// Pacotes ativos de uma cliente em ordem FIFO (mais antigo primeiro).
  List<BronzePackage> activeForClient(int clientId) =>
      packages.where((p) => p.clientId == clientId && p.isActive).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  int remainingForClient(int clientId) => packages
      .where((p) => p.clientId == clientId && p.isActive)
      .fold(0, (sum, p) => sum + p.remainingBronzes);

  Future<BronzePackage> save(BronzePackage pkg) async {
    final saved = await DatabaseHelper().savePackage(pkg);
    final index = packages.indexWhere((p) => p.id == saved.id);
    if (index < 0) {
      packages.add(saved);
    } else {
      packages[index] = saved;
    }
    return saved;
  }

  Future<void> delete(BronzePackage pkg) async {
    await DatabaseHelper().deletePackage(pkg.id);
    packages.removeWhere((p) => p.id == pkg.id);
  }

  void consumed(int packageId) {
    final index = packages.indexWhere((p) => p.id == packageId);
    if (index < 0) return;
    final current = packages[index];
    if (current.usedBronzes < current.totalBronzes) {
      packages[index] = current.copyWith(usedBronzes: current.usedBronzes + 1);
    }
  }
}
