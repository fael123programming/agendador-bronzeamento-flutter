import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/bed_card.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/weekly_gallery_page.dart';
import 'package:agendador_bronzeamento/views/update_sheet.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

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
    void addClient() => openPage(context, const ClientDetails());
    void start() => openPage(context, const BedDetails());

    return Obx(() {
      final sessions = timers.sessions.toList();
      final available = clients.clients.any((c) => !timers.busy(c.id));
      final hasClients = clients.clients.isNotEmpty;
      final matches = sessions.where((s) {
        final name = clients.findById(s.clientId)?.name ?? '';
        return '$name ${s.bed}'.toLowerCase().contains(query ?? '');
      }).toList();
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
            if (query == null)
              IconButton(
                tooltip: 'Anúncios da semana',
                onPressed: () => openPage(context, const WeeklyGalleryPage()),
                icon: const Icon(Icons.campaign_outlined),
              ),
            if (sessions.isNotEmpty || query != null)
              IconButton(
                tooltip: query == null ? 'Buscar maca' : 'Fechar busca',
                onPressed: () =>
                    setState(() => query = query == null ? '' : null),
                icon: Icon(query == null ? Icons.search_rounded : Icons.close),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: Content(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
            children: [
              if (query == null)
                Obx(() {
                  final now = timers.now.value;
                  final waiting = sessions.where((s) => s.remaining(now) == 0);
                  final running = sessions.length - waiting.length;
                  final finishing = waiting.where((s) => s.last).length;
                  final turning = waiting.length - finishing;
                  return SunPanel(
                    label: 'FABI BRONZE',
                    title: sessions.isEmpty
                        ? 'Seu estúdio'
                        : '${sessions.length} ${sessions.length == 1 ? "maca" : "macas"}',
                    subtitle: sessions.isEmpty
                        ? 'Tudo pronto para começar.'
                        : [
                            if (running > 0) '$running em andamento',
                            if (turning > 0) '$turning para virar',
                            if (finishing > 0) '$finishing para salvar',
                            // Espaço fixo: a linha só quebra entre os grupos.
                          ].map((p) => p.replaceAll(' ', '\u00a0')).join('  •  '),
                  );
                }),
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
                    onPressed: hasClients ? start : addClient,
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
              else ...[
                const SizedBox(height: 20),
                for (final s in matches)
                  Padding(
                    key: ValueKey(s.id),
                    padding: const EdgeInsets.only(bottom: 14),
                    child: BedCard(
                      session: s,
                      client: clients.findById(s.clientId)!,
                    ),
                  ),
              ],
            ],
          ),
        ),
        floatingActionButton: sessions.isEmpty
            ? null
            : FloatingActionButton.extended(
                heroTag: 'macas',
                onPressed: available ? start : addClient,
                icon: const Icon(Icons.add),
                label: Text(available ? 'Nova maca' : 'Nova cliente'),
              ),
      );
    });
  }
}
