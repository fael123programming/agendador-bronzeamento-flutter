import 'dart:async';
import 'dart:typed_data';

import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:get/get.dart';

class Client {
  late int id;
  final String name;
  final String phoneNumber;
  late DateTime since;
  late RxInt bronzes;
  String? observations;
  Uint8List? picture;

  Client({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.since,
    required this.bronzes,
    this.observations,
    this.picture,
  });

  Client.toSave({
    required this.name,
    required this.phoneNumber,
    this.observations,
    this.picture,
  }) {
    id = -1;
    since = DateTime.now();
    bronzes = 0.obs;
  }

  static Client fromMap(Map<String, dynamic> map) {
    return Client(
      id: map['id'],
      name: map['name'],
      phoneNumber: map['phoneNumber'],
      since: DateTime.parse(map['since']),
      bronzes: int.parse(map['bronzes'].toString()).obs,
      observations: map['observations'],
      picture: map['picture'],
    );
  }

  Map<String, Object?> toMap() {
    return {
      'name': name,
      'phoneNumber': phoneNumber,
      'since': since.toString(),
      'bronzes': bronzes.value,
      'observations': observations,
      'picture': picture,
    };
  }

  @override
  String toString() {
    return toMap().toString();
  }

  @override
  bool operator ==(Object other) {
    return other is Client && id == other.id;
  }

  @override
  int get hashCode => id.hashCode;
}

enum Order {
  increasing(factor: 1),
  decreasing(factor: -1);

  final int factor;
  const Order({required this.factor});
}

enum SortingMethod { name, since, bronzes }

class ClientController extends GetxController {
  RxList<Client> clients = <Client>[].obs;
  Rx<SortingMethod> sortingMethod = SortingMethod.name.obs;
  Rx<Order> order = Order.increasing.obs;

  void sortByName({Order order = Order.increasing}) {
    clients.sort(
      (client1, client2) =>
          client1.name.toLowerCase().compareTo(client2.name.toLowerCase()) *
          order.factor,
    );
  }

  void sortBySince({Order order = Order.increasing}) {
    clients.sort(
      (client1, client2) =>
          client1.since.compareTo(client2.since) * order.factor,
    );
  }

  void sortByBronzes({Order order = Order.increasing}) {
    clients.sort(
      (client1, client2) =>
          client1.bronzes.value.compareTo(client2.bronzes.value) * order.factor,
    );
  }

  Future<void> fetch() async {
    clients.value = await DatabaseHelper().selectAllClients();
    sort();
  }

  Future<void> save(Client client) async {
    client.id = await DatabaseHelper().saveClient(client);
    final old = findById(client.id);
    final renamed = old != null && old.name != client.name;
    if (old == null) {
      clients.add(client);
    } else {
      client.bronzes = old.bronzes;
      clients[clients.indexOf(old)] = client;
    }
    sort();
    if (renamed && Get.isRegistered<TimerController>()) {
      final timers = Get.find<TimerController>();
      if (timers.busy(client.id)) {
        unawaited(timers.reconcile(rearm: true));
      }
    }
  }

  Future<void> delete(Client client) async {
    await DatabaseHelper().deleteClient(client);
    clients.remove(client);
    final BronzeController bronzeController = Get.find();
    bronzeController.bronzes.removeWhere(
      (bronze) => bronze.clientId == client.id,
    );
    if (Get.isRegistered<PackageController>()) {
      Get.find<PackageController>().packages.removeWhere(
        (pkg) => pkg.clientId == client.id,
      );
    }
  }

  Client? findById(int id) {
    for (final client in clients) {
      if (client.id == id) {
        return client;
      }
    }
    return null;
  }

  void sort() {
    switch (sortingMethod.value) {
      case SortingMethod.name:
        sortByName(order: order.value);
        break;
      case SortingMethod.since:
        sortBySince(order: order.value);
        break;
      case SortingMethod.bronzes:
        sortByBronzes(order: order.value);
        break;
    }
  }
}
