import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_page.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/packages/packages.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_templates_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum ClientFilter {
  all('Todas', null),
  withPackage('Com pacote', WhatsAppTopic.packages),
  missing('Sumidas', WhatsAppTopic.missing),
  recent('Pós-bronze', WhatsAppTopic.postCare);

  const ClientFilter(this.label, this.suggestedTopic);
  final String label;
  final WhatsAppTopic? suggestedTopic;
}

class Clients extends StatefulWidget {
  const Clients({super.key});
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  String search = '';
  ClientFilter filter = ClientFilter.all;
  final clients = Get.find<ClientController>();

  DateTime _now() {
    // Assina a virada diária do TimerController para atualizar filtros à meia-noite.
    final timerToday = Get.isRegistered<TimerController>()
        ? Get.find<TimerController>().today.value
        : null;
    if (Get.isRegistered<AdController>()) {
      return Get.find<AdController>().clock();
    }
    return timerToday ?? DateTime.now();
  }

  Map<int, DateTime> _lastBronzeByClient() {
    final map = <int, DateTime>{};
    if (!Get.isRegistered<BronzeController>()) return map;
    for (final item in Get.find<BronzeController>().bronzes) {
      final prev = map[item.clientId];
      if (prev == null || item.timestamp.isAfter(prev)) {
        map[item.clientId] = item.timestamp;
      }
    }
    return map;
  }

  Map<int, DateTime> _lastPackageByClient(PackageController? packages) {
    final map = <int, DateTime>{};
    if (packages == null) return map;
    for (final pkg in packages.packages) {
      final prev = map[pkg.clientId];
      if (prev == null || pkg.createdAt.isAfter(prev)) {
        map[pkg.clientId] = pkg.createdAt;
      }
    }
    return map;
  }

  bool _matchesFilter(
    Client c, {
    required DateTime today,
    required Map<int, DateTime> lastBronzes,
    required Map<int, DateTime> lastPackages,
    required PackageController? packages,
  }) {
    switch (filter) {
      case ClientFilter.all:
        return true;
      case ClientFilter.withPackage:
        return (packages?.remainingForClient(c.id) ?? 0) > 0;
      case ClientFilter.missing:
        final lastBronze = lastBronzes[c.id];
        final lastPkg = lastPackages[c.id];
        final latestActivity = switch ((lastBronze, lastPkg)) {
          (final DateTime a, final DateTime b) => a.isAfter(b) ? a : b,
          (final DateTime a, null) => a,
          (null, final DateTime b) => b,
          (null, null) => null,
        };
        if (latestActivity == null) {
          final sinceDay = DateTime(c.since.year, c.since.month, c.since.day);
          return today.difference(sinceDay).inDays >= 14;
        }
        final lastDay = DateTime(
          latestActivity.year,
          latestActivity.month,
          latestActivity.day,
        );
        return today.difference(lastDay).inDays >= 30;
      case ClientFilter.recent:
        final last = lastBronzes[c.id];
        if (last == null) return false;
        final lastDay = DateTime(last.year, last.month, last.day);
        final diff = today.difference(lastDay).inDays;
        return diff >= 0 && diff <= 3;
    }
  }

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
      actions: [
        IconButton(
          tooltip: 'Modelos de mensagem',
          onPressed: () => openPage(context, const WhatsAppTemplatesPage()),
          icon: const Icon(Icons.bookmarks_outlined),
        ),
        _sortButton(),
        const SettingsButton(),
      ],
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
                final all = clients.clients;
                final now = _now();
                final today = DateTime(now.year, now.month, now.day);
                final lastBronzes = _lastBronzeByClient();
                final pkgCtrl = Get.isRegistered<PackageController>()
                    ? Get.find<PackageController>()
                    : null;
                final lastPackages = _lastPackageByClient(pkgCtrl);
                final number = search.replaceAll(RegExp(r'\D'), '');
                final results = all
                    .where(
                      (c) =>
                          _matchesFilter(
                            c,
                            today: today,
                            lastBronzes: lastBronzes,
                            lastPackages: lastPackages,
                            packages: pkgCtrl,
                          ) &&
                          (c.name.toLowerCase().contains(search) ||
                              (number.isNotEmpty &&
                                  c.phoneNumber
                                      .replaceAll(RegExp(r'\D'), '')
                                      .contains(number))),
                    )
                    .toList();

                Widget filterChips() => Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 2),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final item in ClientFilter.values)
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(item.label),
                          selected: filter == item,
                          onSelected: (_) => setState(() => filter = item),
                        ),
                    ],
                  ),
                );

                if (results.isEmpty) {
                  return ListView(
                    children: [
                      if (all.isNotEmpty) filterChips(),
                      EmptyView(
                        Icons.people_outline_rounded,
                        all.isEmpty
                            ? 'Sua lista de clientes'
                            : 'Nenhum resultado',
                        all.isEmpty
                            ? 'Adicione uma cliente para guardar seus dados e acompanhar os bronzes.'
                            : filter != ClientFilter.all && search.isEmpty
                            ? 'Nenhuma cliente se encaixa no filtro “${filter.label}” hoje.'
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
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            filterChips(),
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                bottom: 4,
                                left: 4,
                              ),
                              child: Text(
                                countText(
                                  results.length,
                                  'cliente',
                                  'clientes',
                                ),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        )
                      : _ClientCard(
                          results[i - 1],
                          showSince: showSince,
                          suggestedTopic: filter.suggestedTopic,
                        ),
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
  const _ClientCard(
    this.client, {
    required this.showSince,
    this.suggestedTopic,
  });
  final Client client;
  final bool showSince;
  final WhatsAppTopic? suggestedTopic;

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
                onPressed: () => openWhatsApp(
                  context,
                  client,
                  initialTopic: suggestedTopic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
