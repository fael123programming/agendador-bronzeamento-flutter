import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_message_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Cadastro e edição de um pacote. Devolve o pacote salvo.
Future<BronzePackage?> openPackageForm(
  BuildContext context, {
  required int clientId,
  required String clientName,
  BronzePackage? existing,
  int minTotal = 1,
}) => openPage<BronzePackage>(
  context,
  _PackageForm(
    clientId: clientId,
    clientName: clientName,
    existing: existing,
    minTotal: minTotal,
  ),
);

String remainingLabel(int remaining) =>
    remaining == 1 ? '1 restante' : '$remaining restantes';

class _PackageForm extends StatefulWidget {
  const _PackageForm({
    required this.clientId,
    required this.clientName,
    this.existing,
    required this.minTotal,
  });

  final int clientId;
  final String clientName;
  final BronzePackage? existing;
  final int minTotal;

  @override
  State<_PackageForm> createState() => _PackageFormState();
}

class _PackageFormState extends State<_PackageForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController qtyController = TextEditingController(
    text: widget.existing?.totalBronzes.toString() ?? '',
  );
  late final TextEditingController priceController = TextEditingController(
    text: widget.existing == null
        ? ''
        : (widget.existing!.price.scale > 2
                  ? widget.existing!.price.toString()
                  : widget.existing!.price.toStringAsFixed(2))
              .replaceFirst('.', ','),
  );
  late final TextEditingController notesController = TextEditingController(
    text: widget.existing?.observations ?? '',
  );
  late final List<String> initial;
  bool saving = false;
  String? error;

  List<String> get _values => [
    qtyController.text,
    priceController.text,
    notesController.text,
  ];

  @override
  void initState() {
    super.initState();
    initial = _values;
  }

  @override
  void dispose() {
    qtyController.dispose();
    priceController.dispose();
    notesController.dispose();
    super.dispose();
  }

  int? get _qty => int.tryParse(qtyController.text.trim());
  Decimal? get _price => parsePrice(priceController.text);

  Future<void> _save() async {
    if (saving) return;
    setState(() => error = null);
    if (!validateForm(form)) return;
    final qty = _qty;
    final price = _price;
    if (qty == null || price == null) return;
    setState(() => saving = true);
    try {
      final existing = widget.existing;
      final pkg = existing == null
          ? BronzePackage.toSave(
              clientId: widget.clientId,
              totalBronzes: qty,
              price: price,
              observations: notesController.text.trim(),
            )
          : existing.copyWith(
              totalBronzes: qty,
              price: price,
              observations: notesController.text.trim(),
              clearObservations: notesController.text.trim().isEmpty,
            );
      final saved = await Get.find<PackageController>().save(pkg);
      if (mounted) closePage(context, saved);
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          error = e.message?.toString() ?? 'Confira os dados do pacote.';
          saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível salvar o pacote.';
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qty = _qty;
    final price = _price;
    final perBronze = qty != null && qty > 0 && price != null
        ? Decimal.parse((price.toDouble() / qty).toStringAsFixed(2))
        : null;
    final quickCounts = [
      for (final n in const [3, 4, 5, 6, 10])
        if (n >= widget.minTotal) n,
    ];

    return FormPage(
      form: form,
      title: widget.existing == null ? 'Novo pacote' : 'Editar pacote',
      changed: () => !listEquals(_values, initial),
      onChanged: () => setState(() {}),
      saving: saving,
      error: error,
      action: 'Salvar pacote',
      onAction: _save,
      children: [
        Text(widget.clientName, style: theme.textTheme.titleLarge),
        if (quickCounts.isNotEmpty)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final n in quickCounts)
                ChoiceChip(
                  label: Text('$n bronzes'),
                  selected: qty == n,
                  onSelected: (_) => qtyController.text = '$n',
                ),
            ],
          ),
        TextFormField(
          controller: qtyController,
          autofocus: widget.existing == null,
          selectAllOnFocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: InputDecoration(
            labelText: 'Quantidade de bronzes',
            prefixIcon: const Icon(Icons.wb_sunny_outlined),
            helperText: widget.minTotal > 1
                ? 'Mínimo ${widget.minTotal} (já usados ou em maca)'
                : null,
          ),
          validator: (s) {
            final n = int.tryParse((s ?? '').trim());
            if (n == null || n < widget.minTotal || n > 999) {
              return 'Informe entre ${widget.minTotal} e 999.';
            }
            return null;
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            TextFormField(
              controller: priceController,
              selectAllOnFocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Valor do pacote',
                prefixIcon: Icon(Icons.payments_outlined),
                prefixText: 'R\$ ',
                hintText: '0,00',
              ),
              validator: (s) => parsePrice(s ?? '') == null
                  ? 'Informe um valor entre 0 e 99.999.999,99.'
                  : null,
            ),
            // Fora do campo: a mensagem de erro tomaria o lugar.
            if (perBronze != null)
              Text(
                'Equivale a ${money(perBronze)} por bronze',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        TextFormField(
          controller: notesController,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 120,
          minLines: 3,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Observação (opcional)',
            hintText: 'Ex.: Pago no Pix, validade 60 dias',
            alignLabelWithHint: true,
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class ClientPackagesSection extends StatelessWidget {
  const ClientPackagesSection({
    super.key,
    required this.clientId,
    required this.clientName,
  });

  final int clientId;
  final String clientName;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<PackageController>()) return const SizedBox.shrink();
    final packages = Get.find<PackageController>();
    final timers = Get.isRegistered<TimerController>()
        ? Get.find<TimerController>()
        : null;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Future<void> openEditor([BronzePackage? existing]) async {
      final reserved =
          existing != null && timers != null && timers.usingPackage(existing.id)
          ? 1
          : 0;
      final minTotal = existing == null
          ? 1
          : (existing.usedBronzes + reserved).clamp(1, 999);
      final saved = await openPackageForm(
        context,
        clientId: clientId,
        clientName: clientName,
        existing: existing,
        minTotal: minTotal,
      );
      if (saved != null && context.mounted) {
        message(
          context,
          existing == null ? 'Pacote cadastrado.' : 'Pacote atualizado.',
        );
      }
    }

    Future<void> closeRemaining(BronzePackage pkg) async {
      if (timers != null && timers.usingPackage(pkg.id)) {
        message(
          context,
          'Este pacote está em uso. Salve ou cancele a maca primeiro.',
        );
        return;
      }
      final accepted = await confirm(
        context,
        'Encerrar saldo deste pacote?',
        'O total será ajustado para ${pkg.usedBronzes} bronzes concluídos e os ${pkg.remainingBronzes} restantes serão encerrados, mantendo o valor na receita.',
        'Encerrar saldo',
      );
      if (!accepted) return;
      try {
        await packages.save(pkg.copyWith(totalBronzes: pkg.usedBronzes));
        if (context.mounted) message(context, 'Saldo do pacote encerrado.');
      } catch (_) {
        if (context.mounted) {
          message(context, 'Não foi possível encerrar o pacote.');
        }
      }
    }

    Future<void> remove(BronzePackage pkg) async {
      if (timers != null && timers.usingPackage(pkg.id)) {
        message(
          context,
          'Este pacote está em uso. Salve ou cancele a maca antes de excluí-lo.',
        );
        return;
      }
      final accepted = await confirm(
        context,
        'Excluir pacote?',
        pkg.usedBronzes > 0
            ? 'O valor de ${money(pkg.price)} deixará de constar na receita. Os ${pkg.usedBronzes} bronzes já concluídos continuarão no histórico.'
            : 'Este pacote de ${pkg.totalBronzes} bronzes (${money(pkg.price)}) será removido.',
        'Excluir',
        destructive: true,
      );
      if (!accepted) return;
      try {
        await packages.delete(pkg);
        if (context.mounted) message(context, 'Pacote excluído.');
      } catch (_) {
        if (context.mounted) {
          message(context, 'Não foi possível excluir o pacote.');
        }
      }
    }

    return Obx(() {
      final list = packages.forClient(clientId);
      final activeSessions = timers?.sessions.toList() ?? const [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pacotes de bronze',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () => openEditor(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo pacote'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (list.isEmpty)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.loyalty_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                title: const Text('Nenhum pacote cadastrado'),
                subtitle: const Text(
                  'Cadastre um pacote com a quantidade e o valor combinados.',
                ),
              ),
            )
          else
            for (final pkg in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Builder(
                  builder: (_) {
                    final inUse = activeSessions.any(
                      (s) => s.packageId == pkg.id,
                    );
                    final progress = pkg.totalBronzes > 0
                        ? (pkg.usedBronzes / pkg.totalBronzes).clamp(0.0, 1.0)
                        : 1.0;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.loyalty_outlined,
                                  size: 20,
                                  color: pkg.isActive
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Pacote de ${pkg.totalBronzes} ${pkg.totalBronzes == 1 ? "bronze" : "bronzes"}',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                if (pkg.isActive &&
                                    Get.isRegistered<ClientController>())
                                  Builder(
                                    builder: (context) {
                                      final client =
                                          Get.find<ClientController>()
                                              .findById(clientId);
                                      if (client == null) {
                                        return const SizedBox.shrink();
                                      }
                                      return IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Avisar pacote no WhatsApp',
                                        onPressed: () => openWhatsAppComposer(
                                          context,
                                          client,
                                          initialTopic: WhatsAppTopic.packages,
                                          preferredPackageId: pkg.id,
                                        ),
                                        icon: WhatsAppIcon(
                                          size: 20,
                                          color: scheme.tertiary,
                                        ),
                                      );
                                    },
                                  ),
                                PopupMenuButton<String>(
                                  tooltip: 'Opções do pacote',
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      openEditor(pkg);
                                    } else if (value == 'close') {
                                      closeRemaining(pkg);
                                    } else if (value == 'delete') {
                                      remove(pkg);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar pacote'),
                                    ),
                                    if (pkg.isActive &&
                                        pkg.usedBronzes > 0 &&
                                        !inUse)
                                      const PopupMenuItem(
                                        value: 'close',
                                        child: Text('Encerrar saldo restante'),
                                      ),
                                    if (!inUse)
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Excluir pacote'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: inUse
                                              ? scheme.tertiaryContainer
                                              : pkg.isActive
                                              ? scheme.primaryContainer
                                              : scheme.surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          inUse
                                              ? 'Em uso na maca'
                                              : pkg.isActive
                                              ? remainingLabel(
                                                  pkg.remainingBronzes,
                                                )
                                              : 'Concluído',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: inUse
                                                    ? scheme.onTertiaryContainer
                                                    : pkg.isActive
                                                    ? scheme.onPrimaryContainer
                                                    : scheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        money(pkg.price),
                                        style: theme.textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 7,
                                    borderRadius: BorderRadius.circular(8),
                                    stopIndicatorRadius: 0,
                                    color: pkg.isActive
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    backgroundColor:
                                        scheme.surfaceContainerHighest,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${pkg.usedBronzes} de ${pkg.totalBronzes} usados  •  ${Validator.formatDate(pkg.createdAt)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  if (pkg.observations != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      pkg.observations!,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
        ],
      );
    });
  }
}
