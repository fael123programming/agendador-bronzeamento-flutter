import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/bed_card.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_page.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:agendador_bronzeamento/views/update_sheet.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Ordena pelo prazo. Entre as que esperam uma ação, a encerrada antes da hora
/// (sem prazo) vem primeiro e cada novo alarme entra no fim: nenhum cartão
/// troca de lugar sozinho sob o dedo da atendente.
int _byDeadline(Session a, Session b) {
  final x = a.deadline, y = b.deadline;
  if (x != null && y != null && x != y) return x.compareTo(y);
  if ((x == null) != (y == null)) return x == null ? -1 : 1;
  return a.bed.compareTo(b.bed);
}

class Beds extends StatefulWidget {
  const Beds({super.key});
  @override
  State<Beds> createState() => _BedsState();
}

class _BedsState extends State<Beds> {
  String? query;
  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final clients = Get.find<ClientController>();
    final theme = Theme.of(context);
    void start() => openPage(context, const BedDetails());

    List<Widget> group(String title, List<Widget> items) => [
      if (items.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
          child: Text(
            '$title (${items.length})',
            style: theme.textTheme.titleMedium,
          ),
        ),
      for (final item in items)
        Padding(
          key: item.key,
          padding: const EdgeInsets.only(bottom: 10),
          child: item,
        ),
    ];

    return Obx(() {
      final sessions = timers.sessions.toList();
      final hasClients = clients.clients.isNotEmpty;
      final matches = sessions.where((s) {
        final name = clients.findById(s.clientId)?.name ?? '';
        return '$name ${s.bed}'.toLowerCase().contains(query ?? '');
      }).toList()..sort(_byDeadline);
      return Scaffold(
        appBar: AppBar(
          title: query == null
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BrandLogo(size: 32, radius: 10),
                    SizedBox(width: 10),
                    Flexible(child: Text('Macas')),
                  ],
                )
              : TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Nome ou número',
                    isDense: true,
                  ),
                  onChanged: (text) =>
                      setState(() => query = text.trim().toLowerCase()),
                ),
          actions: [
            if (sessions.isNotEmpty || query != null)
              IconButton(
                tooltip: query == null ? 'Buscar maca' : 'Fechar busca',
                onPressed: () =>
                    setState(() => query = query == null ? '' : null),
                icon: Icon(query == null ? Icons.search_rounded : Icons.close),
              ),
            if (query == null) const SettingsButton(),
          ],
        ),
        body: Content(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
            children: [
              if (query == null) const UpdateBanner(),
              if (timers.warning.value != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    color: theme.colorScheme.errorContainer,
                    child: ListTile(
                      leading: const Icon(Icons.notifications_off_outlined),
                      title: Text(
                        timers.warning.value!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Verificar alertas',
                        onPressed: () =>
                            timers.reconcile(request: true, rearm: true),
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  ),
                ),
              if (sessions.isEmpty && query == null)
                EmptyView(
                  hasClients
                      ? Icons.timer_outlined
                      : Icons.person_add_alt_1_outlined,
                  hasClients
                      ? 'Nenhuma maca em uso'
                      : 'Cadastre sua primeira cliente',
                  hasClients
                      ? 'Escolha uma cliente para iniciar o temporizador.'
                      : 'Depois, você poderá iniciar uma maca e acompanhar cada virada.',
                  action: FilledButton.icon(
                    onPressed: hasClients ? start : () => addClient(context),
                    icon: const Icon(Icons.add),
                    label: Text(hasClients ? 'Nova maca' : 'Nova cliente'),
                  ),
                )
              else if (matches.isEmpty)
                const EmptyView(
                  Icons.search_off_rounded,
                  'Nenhuma maca encontrada',
                  'Tente outro nome ou número.',
                )
              else
                Obx(() {
                  final now = timers.now.value;
                  final waiting = <Widget>[], running = <Widget>[];
                  for (final s in matches) {
                    final client = clients.findById(s.clientId)!;
                    if (s.remaining(now) == 0) {
                      waiting.add(
                        BedCard(
                          key: ValueKey(s.id),
                          session: s,
                          client: client,
                        ),
                      );
                    } else {
                      running.add(
                        BedRow(
                          key: ValueKey(s.id),
                          session: s,
                          client: client,
                          now: now,
                        ),
                      );
                    }
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...group('Precisam de você', waiting),
                      ...group('Em andamento', running),
                    ],
                  );
                }),
            ],
          ),
        ),
        floatingActionButton: sessions.isEmpty
            ? null
            : FloatingActionButton.extended(
                heroTag: 'macas',
                onPressed: start,
                icon: const Icon(Icons.add),
                label: const Text('Nova maca'),
              ),
      );
    });
  }
}
