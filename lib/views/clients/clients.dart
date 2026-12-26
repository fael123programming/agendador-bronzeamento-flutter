import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_page.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/packages/package_dialog.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Clients extends StatefulWidget {
  const Clients({super.key});
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  String search = '';
  final clients = Get.find<ClientController>();

  void _sort(SortingMethod? method) {
    if (method == null) {
      clients.order.value = clients.order.value == Order.increasing
          ? Order.decreasing
          : Order.increasing;
    } else {
      clients.sortingMethod.value = method;
    }
    clients.sort();
  }

  Widget _sortButton() => Obx(() {
    final current = clients.sortingMethod.value;
    final order = clients.order.value;
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Ordenar clientes',
      icon: const Icon(Icons.sort_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final method in SortingMethod.values)
          CheckedPopupMenuItem(
            checked: method == current,
            value: () => _sort(method),
            child: Text(
              const ['Nome', 'Data de cadastro', 'Bronzes'][method.index],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: () => _sort(null),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              order == Order.increasing
                  ? Icons.arrow_upward
                  : Icons.arrow_downward,
            ),
            title: const Text('Inverter ordem'),
          ),
        ),
      ],
    );
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Clientes'),
      actions: [_sortButton(), const SettingsButton()],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'clientes',
      onPressed: () => addClient(context),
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
                final showSince =
                    clients.sortingMethod.value == SortingMethod.since;
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: results.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => i == 0
                      ? Padding(
                          padding: const EdgeInsets.only(
                            top: 18,
                            bottom: 4,
                            left: 4,
                          ),
                          child: Text(
                            countText(results.length, 'cliente', 'clientes'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        )
                      : _ClientCard(results[i - 1], showSince: showSince),
                );
              }),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ClientCard extends StatelessWidget {
  const _ClientCard(this.client, {required this.showSince});
  final Client client;
  final bool showSince;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPage(context, ClientPage(clientId: client.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              ClientAvatar(client),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(client.name, style: theme.textTheme.titleMedium),
                    Text(client.phoneNumber),
                    if (showSince)
                      Text(
                        'Cliente desde ${Validator.formatDate(client.since)}',
                        style: muted,
                      ),
                    const SizedBox(height: 2),
                    Obx(() {
                      final remaining = Get.isRegistered<PackageController>()
                          ? Get.find<PackageController>().remainingForClient(
                              client.id,
                            )
                          : 0;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            countText(
                              client.bronzes.value,
                              'bronze',
                              'bronzes',
                            ),
                            style: muted,
                          ),
                          if (remaining > 0)
                            Tag('Pacote • ${remainingLabel(remaining)}'),
                        ],
                      );
                    }),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'WhatsApp',
                icon: WhatsAppIcon(color: scheme.tertiary),
                onPressed: () => openWhatsApp(context, client),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
