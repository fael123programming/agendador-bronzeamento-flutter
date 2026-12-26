import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class TurnPresetsPage extends StatelessWidget {
  const TurnPresetsPage({super.key});

  Future<void> _openEditor(BuildContext context, {TurnPreset? preset}) async {
    final saved = await showDialog<TurnPreset>(
      context: context,
      builder: (_) => _TurnPresetDialog(preset: preset),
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
      'Excluir ${preset.formattedDuration}?',
      'Esta opção deixará de aparecer na lista rápida ao iniciar uma maca.',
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
    return Scaffold(
      appBar: AppBar(title: const Text('Opções de virada')),
      floatingActionButton: Obx(
        () => controller.presets.isEmpty
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                heroTag: 'turn_presets',
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add),
                label: const Text('Nova opção'),
              ),
      ),
      body: Content(
        width: 540,
        child: Obx(() {
          final items = controller.presets.toList();
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                EmptyView(
                  Icons.timer_outlined,
                  'Nenhuma opção cadastrada',
                  'Cadastre tempos como 30 min ou 25 min para selecionar rapidamente ao iniciar uma maca.',
                  action: FilledButton.icon(
                    onPressed: () => _openEditor(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Nova opção'),
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
                child: Text(
                  'Cadastre os tempos de virada mais usados no estúdio (ex.: 30 min, 25 min, 20 min). Eles aparecem no menu ao iniciar uma maca.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final preset in items)
                Padding(
                  key: ValueKey(preset.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        foregroundColor: theme.colorScheme.onPrimaryContainer,
                        child: const Icon(Icons.timer_outlined),
                      ),
                      title: Text(
                        preset.displayName,
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        '${durationText(preset.seconds)}  •  ${Session.defaultTurns} viradas: ${durationText(preset.seconds * Session.defaultTurns)}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Excluir ${preset.formattedDuration}',
                        onPressed: () => _delete(context, preset),
                        icon: const Icon(Icons.delete_outline),
                      ),
                      onTap: () => _openEditor(context, preset: preset),
                    ),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _TurnPresetDialog extends StatefulWidget {
  const _TurnPresetDialog({this.preset});
  final TurnPreset? preset;

  @override
  State<_TurnPresetDialog> createState() => _TurnPresetDialogState();
}

class _TurnPresetDialogState extends State<_TurnPresetDialog> {
  final form = GlobalKey<FormState>();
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
        label: labelController.text.trim(),
      );
      final saved = await Get.find<TurnPresetController>().save(preset);
      if (mounted) Navigator.pop(context, saved);
    } on UniqueConstraintException {
      if (mounted) {
        setState(() {
          error = 'Já existe uma opção cadastrada com esse tempo.';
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
                hintText: 'Ex.: Pele clara, Sol forte',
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
