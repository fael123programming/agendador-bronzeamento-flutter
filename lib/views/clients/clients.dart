import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/utils/sender.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/packages/package_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Clients extends StatefulWidget {
  const Clients({super.key});
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  String search = '';
  @override
  Widget build(BuildContext context) {
    final clients = Get.find<ClientController>();
    void add() => openPage(context, const ClientDetails());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes'),
        actions: [
          PopupMenuButton<SortingMethod>(
            tooltip: 'Ordenar clientes',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (method) {
              clients.sortingMethod.value = method;
              clients.sort();
            },
            itemBuilder: (_) => [
              for (final method in SortingMethod.values)
                CheckedPopupMenuItem(
                  checked: method == clients.sortingMethod.value,
                  value: method,
                  child: Text(
                    const ['Nome', 'Data de cadastro', 'Bronzes'][method.index],
                  ),
                ),
            ],
          ),
          Obx(
            () => IconButton(
              tooltip: 'Inverter ordem',
              onPressed: () {
                clients.order.value = clients.order.value == Order.increasing
                    ? Order.decreasing
                    : Order.increasing;
                clients.sort();
              },
              icon: Icon(
                clients.order.value == Order.increasing
                    ? Icons.arrow_upward
                    : Icons.arrow_downward,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'clientes',
        onPressed: add,
        label: const Text('Nova cliente'),
        icon: const Icon(Icons.person_add_alt_1_outlined),
      ),
      body: Content(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Buscar por nome ou telefone',
                ),
                onChanged: (value) =>
                    setState(() => search = value.trim().toLowerCase()),
              ),
              Expanded(
                child: Obx(() {
                  final number = search.replaceAll(RegExp(r'\D'), '');
                  final results = clients.clients
                      .where(
                        (c) =>
                            c.name.toLowerCase().contains(search) ||
                            (number.isNotEmpty &&
                                c.phoneNumber
                                    .replaceAll(RegExp(r'\D'), '')
                                    .contains(number)),
                      )
                      .toList();
                  if (results.isEmpty) {
                    return ListView(
                      children: [
                        EmptyView(
                          Icons.people_outline_rounded,
                          search.isEmpty
                              ? 'Sua lista de clientes'
                              : 'Nenhum resultado',
                          search.isEmpty
                              ? 'Adicione uma cliente para guardar seus dados e acompanhar os bronzes.'
                              : 'Tente outro nome ou telefone.',
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 100),
                    itemCount: results.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            top: 18,
                            bottom: 4,
                            left: 4,
                          ),
                          child: Text(
                            '${results.length} ${results.length == 1 ? "cliente" : "clientes"}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        );
                      }
                      final client = results[i - 1];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              openPage(context, ClientDetails(client: client)),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    ClientAvatar(client),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            client.name,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                          ),
                                          Text(client.phoneNumber),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                if (Get.isRegistered<PackageController>())
                                  Obx(() {
                                    final remaining =
                                        Get.find<PackageController>()
                                            .remainingForClient(client.id);
                                    if (remaining <= 0) {
                                      return const SizedBox.shrink();
                                    }
                                    final scheme = Theme.of(
                                      context,
                                    ).colorScheme;
                                    return Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: scheme.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.loyalty_outlined,
                                                size: 14,
                                                color:
                                                    scheme.onPrimaryContainer,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  'Pacote • ${remainingLabel(remaining)}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: scheme
                                                            .onPrimaryContainer,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Desde ${Validator.formatDate(client.since)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ),
                                    Obx(
                                      () => TextButton.icon(
                                        onPressed: () => openPage(
                                          context,
                                          Bronzes(clientId: client.id),
                                        ),
                                        icon: const Icon(Icons.history_rounded),
                                        label: Text('${client.bronzes.value}'),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'WhatsApp',
                                      icon: WhatsAppIcon(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.tertiary,
                                      ),
                                      onPressed: () async {
                                        if (!await sendWppMessage(
                                              client.name.split(' ').first,
                                              client.phoneNumber,
                                            ) &&
                                            context.mounted) {
                                          message(
                                            context,
                                            'Não foi possível abrir o WhatsApp.',
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
