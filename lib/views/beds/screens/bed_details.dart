import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/packages/package_dialog.dart';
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
  bool usePackage = false;
  int? selectedPackageId;
  bool saving = false;
  String? error;

  List<BronzePackage> _activePackagesFor(int clientId) =>
      Get.isRegistered<PackageController>()
          ? Get.find<PackageController>().activeForClient(clientId)
          : const [];

  BronzePackage? _resolvedPackage() {
    final selected = client;
    if (selected == null || !usePackage) return null;
    final active = _activePackagesFor(selected.id);
    if (active.isEmpty) return null;
    for (final p in active) {
      if (p.id == selectedPackageId) return p;
    }
    return active.first;
  }

  Future<void> choose() async {
    final result = await showModalBottomSheet<Client>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _ClientPicker(),
    );
    if (mounted && result != null) {
      final active = _activePackagesFor(result.id);
      setState(() {
        client = result;
        usePackage = active.isNotEmpty;
        selectedPackageId = active.isNotEmpty ? active.first.id : null;
        error = null;
      });
    }
  }

  Future<void> createPackageForClient() async {
    final selected = client;
    if (selected == null || !Get.isRegistered<PackageController>()) return;
    final saved = await showPackageDialog(
      context,
      clientId: selected.id,
      clientName: selected.name,
    );
    if (!mounted || saved == null) return;
    setState(() {
      usePackage = true;
      selectedPackageId = saved.id;
      error = null;
    });
    message(context, 'Pacote criado e selecionado para esta maca.');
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
    final pkg = _resolvedPackage();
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
      await timers.start(selected.id, config, packageId: pkg?.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = TimerController.describe(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _buildBillingCard(BuildContext context, Client selected) {
    if (!Get.isRegistered<PackageController>()) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = Get.find<PackageController>().activeForClient(selected.id);
    if (active.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: OutlinedButton.icon(
          onPressed: saving ? null : createPackageForClient,
          icon: const Icon(Icons.loyalty_outlined, size: 18),
          label: const Text('Fechar pacote para esta cliente'),
        ),
      );
    }

    final currentPkg = active.any((p) => p.id == selectedPackageId)
        ? active.firstWhere((p) => p.id == selectedPackageId)
        : active.first;
    final nextSeq = (currentPkg.usedBronzes + 1).clamp(
      1,
      currentPkg.totalBronzes,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.loyalty_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cobrança do atendimento',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: saving ? null : createPackageForClient,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Novo'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                segments: const [
                  ButtonSegment(value: true, label: Text('Usar pacote')),
                  ButtonSegment(value: false, label: Text('Avulso')),
                ],
                selected: {usePackage},
                onSelectionChanged: saving
                    ? null
                    : (choice) => setState(() {
                        usePackage = choice.single;
                        if (usePackage) selectedPackageId = currentPkg.id;
                      }),
              ),
              if (usePackage) ...[
                const SizedBox(height: 12),
                if (active.length > 1)
                  DropdownButtonFormField<int>(
                    key: ValueKey(
                      'pkg_${currentPkg.id}_${active.map((p) => '${p.id}:${p.remainingBronzes}').join(',')}',
                    ),
                    isExpanded: true,
                    initialValue: currentPkg.id,
                    decoration: const InputDecoration(
                      labelText: 'Pacote selecionado',
                      prefixIcon: Icon(Icons.loyalty_outlined),
                    ),
                    items: [
                      for (final p in active)
                        DropdownMenuItem<int>(
                          value: p.id,
                          child: Text(
                            'Pacote de ${p.totalBronzes} • ${remainingLabel(p.remainingBronzes)} (${money(p.price)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: saving
                        ? null
                        : (id) => setState(() => selectedPackageId = id),
                  ),
                Container(
                  margin: EdgeInsets.only(top: active.length > 1 ? 10 : 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Usará o bronze $nextSeq de ${currentPkg.totalBronzes} (${remainingLabel(currentPkg.remainingBronzes)}) • Valor já contabilizado no pacote.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget bodyContent() {
      final activePkg = _resolvedPackage();
      return Form(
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
            if (client != null) _buildBillingCard(context, client!),
            const SizedBox(height: 24),
            SessionFields(
              initial: initial,
              showPrice: activePkg == null,
              onChanged: (config) => draft = config,
            ),
            const SizedBox(height: 22),
            Text(
              error ??
                  (Theme.of(context).platform == TargetPlatform.android
                      ? 'Mesmo com a tela bloqueada, você pode ajustar o tempo e iniciar a próxima virada direto pela notificação. Confira o volume de alarmes do celular.'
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
      );
    }

    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Nova maca')),
        body: Content(
          width: 540,
          child: Get.isRegistered<PackageController>()
              ? Obx(() {
                  Get.find<PackageController>().packages.length;
                  return bodyContent();
                })
              : bodyContent(),
        ),
      ),
    );
  }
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
                  final remaining = Get.isRegistered<PackageController>()
                      ? Get.find<PackageController>().remainingForClient(c.id)
                      : 0;
                  return ListTile(
                    leading: ClientAvatar(c),
                    title: Text(c.name),
                    subtitle: Text(
                      remaining > 0
                          ? '${c.phoneNumber}  •  Pacote (${remainingLabel(remaining)})'
                          : c.phoneNumber,
                    ),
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
