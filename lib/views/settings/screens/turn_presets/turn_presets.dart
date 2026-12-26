import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class TurnPresetsPage extends StatelessWidget {
  const TurnPresetsPage({super.key});

  Future<void> _openEditor(
    BuildContext context, {
    TurnPreset? preset,
    TurnPresetKind initialKind = TurnPresetKind.maca,
  }) async {
    final saved = await showDialog<TurnPreset>(
      context: context,
      builder: (_) =>
          _TurnPresetDialog(preset: preset, initialKind: initialKind),
    );
    if (saved != null && context.mounted) {
      message(
        context,
        preset == null
            ? 'Opção de virada adicionada.'
            : 'Opção de virada atualizada.',
      );
    }
  }

  Future<void> _delete(BuildContext context, TurnPreset preset) async {
    final accepted = await confirm(
      context,
      'Excluir ${preset.formattedDuration} (${preset.kind.label})?',
      'Esta opção deixará de aparecer na lista rápida de ${preset.kind.label.toLowerCase()}.',
      'Excluir',
      destructive: true,
    );
    if (!accepted) return;
    try {
      await Get.find<TurnPresetController>().delete(preset);
      if (context.mounted) message(context, 'Opção removida.');
    } catch (_) {
      if (context.mounted) {
        message(context, 'Não foi possível remover esta opção.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<TurnPresetController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget section(
      TurnPresetKind kind,
      String title,
      String subtitle,
      IconData icon,
      List<TurnPreset> items,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            children: [
              Icon(icon, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openEditor(context, initialKind: kind),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Adicionar'),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          Card(
            child: ListTile(
              title: Text(
                'Nenhuma opção para ${kind.label.toLowerCase()}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              trailing: TextButton(
                onPressed: () => _openEditor(context, initialKind: kind),
                child: const Text('Cadastrar'),
              ),
            ),
          )
        else
          for (final preset in items)
            Padding(
              key: ValueKey(preset.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  leading: CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Icon(icon),
                  ),
                  title: Text(
                    preset.displayName,
                    style: theme.textTheme.titleMedium,
                  ),
                  subtitle: Text(durationText(preset.seconds)),
                  trailing: IconButton(
                    tooltip:
                        'Excluir ${preset.formattedDuration} (${kind.label})',
                    onPressed: () => _delete(context, preset),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  onTap: () => _openEditor(context, preset: preset),
                ),
              ),
            ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Opções de virada')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'turn_presets',
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Nova opção'),
      ),
      body: Content(
        width: 540,
        child: Obx(() {
          final macaItems = controller.forKind(TurnPresetKind.maca);
          final chairItems = controller.forKind(TurnPresetKind.cadeira);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
                child: Text(
                  'Cadastre os tempos usados para Maca (ex.: 15, 20 e 25 min) e Cadeira (ex.: 10 e 12 min). Eles também aparecem para ajuste rápido na tela bloqueada.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              section(
                TurnPresetKind.maca,
                'Maca',
                'Viradas 1–2 (deitada) e 5–6 (de bruços)',
                Icons.bed_outlined,
                macaItems,
              ),
              const SizedBox(height: 16),
              section(
                TurnPresetKind.cadeira,
                'Cadeira',
                'Viradas 3–4 (sentada)',
                Icons.chair_alt_outlined,
                chairItems,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _TurnPresetDialog extends StatefulWidget {
  const _TurnPresetDialog({this.preset, required this.initialKind});
  final TurnPreset? preset;
  final TurnPresetKind initialKind;

  @override
  State<_TurnPresetDialog> createState() => _TurnPresetDialogState();
}

class _TurnPresetDialogState extends State<_TurnPresetDialog> {
  final form = GlobalKey<FormState>();
  late TurnPresetKind kind = widget.preset?.kind ?? widget.initialKind;
  late final List<TextEditingController> parts = [
    TextEditingController(text: widget.preset?.hours.toString() ?? '0'),
    TextEditingController(text: widget.preset?.mins.toString() ?? ''),
    TextEditingController(text: widget.preset?.secs.toString() ?? '0'),
  ];
  late final TextEditingController labelController = TextEditingController(
    text: widget.preset?.label ?? '',
  );
  bool saving = false;
  String? error;

  @override
  void dispose() {
    for (final c in parts) {
      c.dispose();
    }
    labelController.dispose();
    super.dispose();
  }

  int? get _seconds {
    final h = int.tryParse(parts[0].text);
    final m = int.tryParse(parts[1].text);
    final s = int.tryParse(parts[2].text);
    if (h == null || m == null || s == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59 || s < 0 || s > 59) return null;
    final total = h * 3600 + m * 60 + s;
    return total > 0 ? total : null;
  }

  Future<void> _save() async {
    if (saving) return;
    setState(() => error = null);
    if (!form.currentState!.validate()) return;
    final total = _seconds;
    if (total == null) return;
    setState(() => saving = true);
    try {
      final preset = TurnPreset(
        id: widget.preset?.id ?? -1,
        seconds: total,
        kind: kind,
        label: labelController.text.trim(),
      );
      final saved = await Get.find<TurnPresetController>().save(preset);
      if (mounted) Navigator.pop(context, saved);
    } on UniqueConstraintException {
      if (mounted) {
        setState(() {
          error =
              'Já existe uma opção de ${kind.label.toLowerCase()} cadastrada com esse tempo.';
          saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível salvar esta opção.';
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.preset == null
            ? 'Nova opção de virada'
            : 'Editar opção de virada',
      ),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TurnPresetKind>(
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(
                  value: TurnPresetKind.maca,
                  label: Text('Maca'),
                  icon: Icon(Icons.bed_outlined, size: 18),
                ),
                ButtonSegment(
                  value: TurnPresetKind.cadeira,
                  label: Text('Cadeira'),
                  icon: Icon(Icons.chair_alt_outlined, size: 18),
                ),
              ],
              selected: {kind},
              onSelectionChanged: (choice) =>
                  setState(() => kind = choice.single),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, label) in const ['Horas', 'Min', 'Seg'].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: parts[i],
                      autofocus: i == 1 && widget.preset == null,
                      selectAllOnFocus: true,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: InputDecoration(labelText: label),
                      validator: (s) {
                        final n = int.tryParse(s ?? '');
                        final max = i == 0 ? 23 : 59;
                        if (n == null || n > max) return '0 a $max';
                        if (i == 0 &&
                            parts.every((p) => int.tryParse(p.text) == 0)) {
                          return 'Tempo zero';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: labelController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'Descrição (opcional)',
                hintText: 'Ex.: Sol forte, Nublado, Pele clara',
                counterText: '',
              ),
              onFieldSubmitted: (_) => _save(),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: Text(saving ? 'Salvando…' : 'Salvar'),
        ),
      ],
    );
  }
}
