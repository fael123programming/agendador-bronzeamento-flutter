import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BedDetails extends StatefulWidget {
  const BedDetails({super.key});
  @override
  State<BedDetails> createState() => _BedDetailsState();
}

class _BedDetailsState extends State<BedDetails> {
  final timers = Get.find<TimerController>();
  final form = GlobalKey<FormState>();
  final initial = Get.find<ConfigController>().current.value;
  late Config? draft = initial;
  Client? client;
  bool saving = false;
  String? error;

  Future<void> choose() async {
    final result = await showModalBottomSheet<Client>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _ClientPicker(),
    );
    if (mounted && result != null) {
      setState(() {
        client = result;
        error = null;
      });
    }
  }

  Future<void> start() async {
    if (saving) return;
    final selected = client;
    if (selected == null) {
      await choose();
      return;
    }
    if (!form.currentState!.validate() || draft == null) return;
    final config = draft!;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final notes = selected.observations?.trim();
      if (notes != null &&
          notes.isNotEmpty &&
          !await confirm(
            context,
            'Observações de ${selected.name}',
            notes,
            'Iniciar maca',
          )) {
        return;
      }
      if (!mounted) return;
      await timers.start(selected.id, config);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = TimerController.describe(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Nova maca')),
      body: Content(
        width: 540,
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onTap: saving ? null : choose,
                  leading: client == null
                      ? const Icon(Icons.person_search_outlined)
                      : ClientAvatar(client!),
                  title: Text(client?.name ?? 'Escolher cliente'),
                  subtitle: client == null ? null : Text(client!.phoneNumber),
                  trailing: const Icon(Icons.expand_more_rounded),
                ),
              ),
              const SizedBox(height: 26),
              SessionFields(
                initial: initial,
                onChanged: (config) => draft = config,
              ),
              const SizedBox(height: 22),
              Text(
                error ??
                    (Theme.of(context).platform == TargetPlatform.android
                        ? 'Mesmo com a tela bloqueada, o alarme toca até você confirmar a virada direto pela notificação ou cancelar a maca. Confira o volume de alarmes do celular.'
                        : 'Para avisar com a tela bloqueada, o app precisa de notificações. A próxima virada só começa após sua confirmação.'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: error == null
                      ? null
                      : Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: saving ? null : start,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(saving ? 'Agendando…' : 'Iniciar maca'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ClientPicker extends StatefulWidget {
  const _ClientPicker();
  @override
  State<_ClientPicker> createState() => _ClientPickerState();
}

class _ClientPickerState extends State<_ClientPicker> {
  String search = '';
  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final clients = Get.find<ClientController>();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar cliente disponível',
            ),
            onChanged: (text) =>
                setState(() => search = text.trim().toLowerCase()),
          ),
          Flexible(
            child: Obx(() {
              final matches = clients.clients
                  .where(
                    (c) =>
                        !timers.busy(c.id) &&
                        c.name.toLowerCase().contains(search),
                  )
                  .toList();
              if (matches.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text('Nenhuma cliente disponível.'),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                itemCount: matches.length,
                itemBuilder: (context, i) {
                  final c = matches[i];
                  return ListTile(
                    leading: ClientAvatar(c),
                    title: Text(c.name),
                    subtitle: Text(c.phoneNumber),
                    onTap: () => Navigator.pop(context, c),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}
