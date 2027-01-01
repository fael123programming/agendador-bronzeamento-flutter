import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/beds/screens/bed_details.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/packages/packages.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_message_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Cadastra e já mostra a ficha, de onde se fecha um pacote ou inicia a maca.
Future<void> addClient(BuildContext context) async {
  final saved = await openPage<Client>(context, const ClientDetails());
  if (saved != null && context.mounted) {
    await openPage<void>(context, ClientPage(clientId: saved.id));
  }
}

Future<void> openWhatsApp(
  BuildContext context,
  Client client, {
  WhatsAppTopic? initialTopic,
  int? preferredPackageId,
}) => openWhatsAppComposer(
  context,
  client,
  initialTopic: initialTopic,
  preferredPackageId: preferredPackageId,
);

/// Ficha da cliente: só leitura. Editar abre outra tela.
class ClientPage extends StatefulWidget {
  const ClientPage({super.key, required this.clientId});
  final int clientId;
  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  static const _recent = 3;
  final clients = Get.find<ClientController>();
  final history = Get.find<BronzeController>();
  final timers = Get.find<TimerController>();
  late final Worker _worker;

  @override
  void initState() {
    super.initState();
    // O cadastro pode ser excluído na tela de edição, aberta por cima.
    _worker = ever(clients.clients, (_) {
      if (mounted && clients.findById(widget.clientId) == null) {
        closePage<void>(context);
      }
    });
  }

  @override
  void dispose() {
    _worker.dispose();
    super.dispose();
  }

  Widget _actions(Client client, Session? session) => Row(
    children: [
      Expanded(
        child: session == null
            ? FilledButton.icon(
                onPressed: () => openPage(context, BedDetails(client: client)),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Iniciar maca'),
              )
            : FilledButton.tonalIcon(
                onPressed: Get.find<HomeController>().returnToBeds,
                icon: const Icon(Icons.bed_outlined),
                label: Text('Ver maca ${session.bed}'),
              ),
      ),
      const SizedBox(width: 10),
      IconButton.filledTonal(
        tooltip: 'WhatsApp',
        style: IconButton.styleFrom(minimumSize: const Size(56, 52)),
        onPressed: () => openWhatsApp(context, client),
        icon: WhatsAppIcon(color: Theme.of(context).colorScheme.tertiary),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Obx(() {
      final client = clients.clients.firstWhereOrNull(
        (c) => c.id == widget.clientId,
      );
      if (client == null) return const Scaffold();
      final session = timers.sessions.firstWhereOrNull(
        (s) => s.clientId == client.id,
      );
      final bronzes = Report(history.bronzes, clientId: client.id).items;
      final notes = client.observations?.trim() ?? '';
      return Scaffold(
        appBar: AppBar(
          title: const Text('Cliente'),
          actions: [
            TextButton.icon(
              onPressed: () => openPage(context, ClientDetails(client: client)),
              icon: const Icon(Icons.edit_outlined, size: 20),
              label: const Text('Editar'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Content(
          width: 600,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Row(
                children: [
                  ClientAvatar(client, radius: 34),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(client.name, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          client.phoneNumber,
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          'Cliente desde ${Validator.formatDate(client.since)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _actions(client, session),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 18),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.sticky_note_2_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text('Observações'),
                    subtitle: Text(notes),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              ClientPackagesSection(
                clientId: client.id,
                clientName: client.name,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bronzes (${bronzes.length})',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (bronzes.isNotEmpty)
                    TextButton(
                      onPressed: () =>
                          openPage(context, Bronzes(clientId: client.id)),
                      child: const Text('Ver todos'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (bronzes.isEmpty)
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.wb_sunny_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                    title: const Text('Nenhum bronze salvo'),
                  ),
                )
              else
                for (final b in bronzes.take(_recent)) BronzeCard(b),
            ],
          ),
        ),
      );
    });
  }
}
