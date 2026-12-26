import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/packages/package_dialog.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Nova maca: primeiro a cliente, depois um resumo já preenchido.
class BedDetails extends StatefulWidget {
  const BedDetails({super.key, this.client});
  final Client? client;
  @override
  State<BedDetails> createState() => _BedDetailsState();
}

class _BedDetailsState extends State<BedDetails> {
  final timers = Get.find<TimerController>();
  final packages = Get.isRegistered<PackageController>()
      ? Get.find<PackageController>()
      : null;
  final form = GlobalKey<FormState>();
  final initial = Get.find<ConfigController>().current.value;
  late Config? times = initial;
  late String price = priceText(initial?.price);
  late bool adjusting = initial == null;
  Client? client;
  late bool picking;
  bool usePackage = false;
  int? selectedPackageId;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    picking = widget.client == null;
    if (widget.client != null) _use(widget.client!);
  }

  List<BronzePackage> _active(Client client) =>
      packages?.activeForClient(client.id) ?? const [];

  BronzePackage? _selectedPackage() {
    if (client == null || !usePackage) return null;
    final active = _active(client!);
    return active.firstWhereOrNull((p) => p.id == selectedPackageId) ??
        active.firstOrNull;
  }

  /// Volta à lista de clientes. Os campos de tempo são refeitos na volta: um
  /// valor inválido, que eles não guardam, dá lugar ao padrão.
  void _change() => setState(() {
    picking = true;
    times ??= initial;
  });

  void _use(Client selected) {
    if (client == selected) return;
    final active = _active(selected);
    client = selected;
    usePackage = active.isNotEmpty;
    selectedPackageId = active.firstOrNull?.id;
    error = null;
  }

  Future<void> createPackage() async {
    final selected = client!;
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
    final selected = client!;
    final pkg = _selectedPackage();
    final cost = pkg == null ? parsePrice(price) : Decimal.zero;
    if (!validateForm(form) || times == null || cost == null) return;
    final config = times!.withPrice(cost);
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
      if (mounted) _close();
    } catch (e) {
      if (mounted) setState(() => error = TimerController.describe(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// Mostra a maca que acabou de começar, também quando a tela foi aberta pela
  /// ficha da cliente.
  void _close() {
    final covered = !(ModalRoute.of(context)?.isCurrent ?? true);
    if (covered || !Get.isRegistered<HomeController>()) {
      closePage<void>(context);
    } else {
      Get.find<HomeController>().returnToBeds();
    }
  }

  Widget _title(BuildContext context, String text) =>
      Text(text, style: Theme.of(context).textTheme.titleMedium);

  Widget _billing(BuildContext context, Client selected) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = _active(selected);
    final pkg = _selectedPackage();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _title(context, 'Cobrança')),
                if (packages != null)
                  TextButton.icon(
                    onPressed: saving ? null : createPackage,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Novo pacote'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (active.isNotEmpty) ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                segments: const [
                  ButtonSegment(value: true, label: Text('Usar pacote')),
                  ButtonSegment(value: false, label: Text('Avulso')),
                ],
                selected: {pkg != null},
                onSelectionChanged: saving
                    ? null
                    : (choice) => setState(() => usePackage = choice.single),
              ),
              const SizedBox(height: 14),
            ],
            if (pkg == null)
              PriceField(initial: price, onChanged: (s) => price = s)
            else ...[
              if (active.length > 1) ...[
                DropdownButtonFormField<int>(
                  key: ValueKey(
                    'pkg_${pkg.id}_${active.map((p) => '${p.id}:${p.remainingBronzes}').join(',')}',
                  ),
                  isExpanded: true,
                  initialValue: pkg.id,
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
                const SizedBox(height: 10),
              ],
              Text(
                'Usará o bronze ${(pkg.usedBronzes + 1).clamp(1, pkg.totalBronzes)} de ${pkg.totalBronzes} (${remainingLabel(pkg.remainingBronzes)}). O valor já entrou na receita com o pacote.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _times(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          title: _title(context, 'Tempos'),
          subtitle: Text(
            times == null ? 'Confira os tempos' : sessionSummary(times!),
          ),
          trailing: adjusting
              ? null
              : TextButton.icon(
                  onPressed: () => setState(() => adjusting = true),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Ajustar'),
                ),
        ),
        // Depois de abertos, os campos ficam à vista: um valor inválido
        // nunca impede o início sem mostrar o motivo.
        if (adjusting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SessionFields(
              initial: times ?? initial,
              timesOnly: true,
              onChanged: (config) => setState(() => times = config),
            ),
          ),
      ],
    ),
  );

  Widget _summary(BuildContext context, Client selected) => Form(
    key: form,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
              leading: ClientAvatar(selected),
              title: Text(selected.name),
              subtitle: Text(selected.phoneNumber),
              trailing: TextButton(
                onPressed: saving ? null : _change,
                child: const Text('Trocar'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _billing(context, selected),
          const SizedBox(height: 14),
          _times(context),
          const SizedBox(height: 18),
          Text(
            Theme.of(context).platform == TargetPlatform.android
                ? 'O alarme toca mesmo com a tela bloqueada. Confira o volume de alarmes do celular.'
                : 'Para avisar com a tela bloqueada, o app precisa de permissão para notificações.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Widget content() {
      final selected = client;
      if (picking || selected == null) {
        return _ClientPicker(
          onPicked: (c) => setState(() {
            _use(c);
            picking = false;
          }),
        );
      }
      return _summary(context, selected);
    }

    final choosing = picking || client == null;
    final canLeave = !saving && (!picking || client == null);
    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !saving) setState(() => picking = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(choosing ? 'Escolher cliente' : 'Nova maca'),
        ),
        body: Content(
          width: 540,
          child: packages == null
              ? content()
              : Obx(() {
                  packages!.packages.length;
                  return content();
                }),
        ),
        bottomNavigationBar: choosing
            ? null
            : BottomAction(
                error: error,
                child: FilledButton.icon(
                  onPressed: saving ? null : start,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(saving ? 'Agendando…' : 'Iniciar maca'),
                ),
              ),
      ),
    );
  }
}

class _ClientPicker extends StatefulWidget {
  const _ClientPicker({required this.onPicked});
  final ValueChanged<Client> onPicked;
  @override
  State<_ClientPicker> createState() => _ClientPickerState();
}

class _ClientPickerState extends State<_ClientPicker> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final saved = await openPage<Client>(
      context,
      ClientDetails(name: search.text.trim()),
    );
    if (mounted && saved != null) widget.onPicked(saved);
  }

  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final clients = Get.find<ClientController>();
    final packages = Get.isRegistered<PackageController>()
        ? Get.find<PackageController>()
        : null;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: search,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar cliente',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: Obx(() {
            final text = search.text.trim().toLowerCase();
            final busy = {for (final s in timers.sessions) s.clientId: s.bed};
            final matches = clients.clients
                .where((c) => c.name.toLowerCase().contains(text))
                .toList();
            // As que já estão em atendimento ficam no fim, sem poder escolher.
            final ordered = [
              ...matches.where((c) => !busy.containsKey(c.id)),
              ...matches.where((c) => busy.containsKey(c.id)),
            ];
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: ordered.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: const Icon(Icons.person_add_alt_1_outlined),
                    ),
                    title: const Text('Cadastrar nova cliente'),
                    onTap: _create,
                  );
                }
                final c = ordered[i - 1];
                final bed = busy[c.id];
                final remaining = packages?.remainingForClient(c.id) ?? 0;
                return ListTile(
                  enabled: bed == null,
                  leading: ClientAvatar(c),
                  title: Text(c.name),
                  subtitle: Text(
                    bed != null
                        ? 'Em atendimento na maca $bed'
                        : remaining > 0
                        ? '${c.phoneNumber}  •  Pacote (${remainingLabel(remaining)})'
                        : c.phoneNumber,
                  ),
                  onTap: () => widget.onPicked(c),
                );
              },
            );
          }),
        ),
      ],
    );
  }
}
