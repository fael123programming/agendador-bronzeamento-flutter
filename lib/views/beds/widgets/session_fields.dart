import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

Decimal? parsePrice(String input) {
  final normalized = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(normalized)) return null;
  return Decimal.tryParse(normalized);
}

IconData turnStageIcon(TurnStage stage) => switch (stage) {
  TurnStage.maca => Icons.bed_outlined,
  TurnStage.cadeira => Icons.chair_alt_outlined,
  TurnStage.brucos => Icons.airline_seat_flat_outlined,
};

class SessionFields extends StatefulWidget {
  const SessionFields({
    super.key,
    required this.initial,
    required this.onChanged,
    this.onManagePresets,
  });

  final Config? initial;
  final ValueChanged<Config?> onChanged;
  final VoidCallback? onManagePresets;

  @override
  State<SessionFields> createState() => _SessionFieldsState();
}

class _SessionFieldsState extends State<SessionFields> {
  static const int _customDuration = -1;

  late int turns = widget.initial?.turnArounds ?? Session.defaultTurns;
  late int selectedDuration;
  late final List<TextEditingController> parts;
  // Mostre a precisão original dos valores antigos até que sejam corrigidos.
  late String price = _initialPrice(widget.initial?.price);

  List<TurnPreset> get _presets => Get.isRegistered<TurnPresetController>()
      ? Get.find<TurnPresetController>().presets.toList()
      : const [];

  @override
  void initState() {
    super.initState();
    final presets = _presets;
    final initial = widget.initial;
    if (initial != null) {
      parts = [
        TextEditingController(text: initial.defaultHours.toString()),
        TextEditingController(text: initial.defaultMins.toString()),
        TextEditingController(text: initial.defaultSecs.toString()),
      ];
      selectedDuration = presets.any((p) => p.seconds == initial.seconds)
          ? initial.seconds
          : _customDuration;
    } else if (presets.isNotEmpty) {
      final first = presets.first;
      parts = [
        TextEditingController(text: first.hours.toString()),
        TextEditingController(text: first.mins.toString()),
        TextEditingController(text: first.secs.toString()),
      ];
      selectedDuration = first.seconds;
    } else {
      parts = [
        TextEditingController(text: '0'),
        TextEditingController(text: ''),
        TextEditingController(text: '0'),
      ];
      selectedDuration = _customDuration;
    }
  }

  @override
  void dispose() {
    for (final c in parts) {
      c.dispose();
    }
    super.dispose();
  }

  static String _initialPrice(Decimal? value) {
    if (value == null) return '';
    return (value.scale > 2 ? value.toString() : value.toStringAsFixed(2))
        .replaceFirst('.', ',');
  }

  Config? get value {
    final parsed = parsePrice(price);
    if (parsed == null) return null;
    final config = Config(
      defaultHours: int.tryParse(parts[0].text) ?? -1,
      defaultMins: int.tryParse(parts[1].text) ?? -1,
      defaultSecs: int.tryParse(parts[2].text) ?? -1,
      turnArounds: turns,
      price: parsed,
    );
    return config.valid ? config : null;
  }

  void update(VoidCallback change) {
    setState(change);
    widget.onChanged(value);
  }

  void _selectDuration(int? choice) {
    if (choice == null) return;
    update(() {
      selectedDuration = choice;
      if (choice != _customDuration) {
        parts[0].text = (choice ~/ 3600).toString();
        parts[1].text = ((choice % 3600) ~/ 60).toString();
        parts[2].text = (choice % 60).toString();
      }
    });
  }

  Widget _buildFields(BuildContext context, List<TurnPreset> rawPresets) {
    final seenSeconds = <int>{};
    final presets = [
      for (final preset in rawPresets)
        if (preset.valid && seenSeconds.add(preset.seconds)) preset,
    ];
    final theme = Theme.of(context);
    final valid = value;
    final hasPreset =
        selectedDuration != _customDuration &&
        presets.any((p) => p.seconds == selectedDuration);
    final dropdownValue = hasPreset ? selectedDuration : _customDuration;
    final isCustom = dropdownValue == _customDuration;
    final dropdownKey = ValueKey(
      '${dropdownValue}_${presets.map((p) => '${p.id}:${p.seconds}:${p.label}').join(',')}',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Número de viradas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
          ),
          segments: [
            for (int i = 1; i <= Session.maxTurns; i++)
              ButtonSegment(value: i, label: Text('$i')),
          ],
          selected: {turns},
          onSelectionChanged: (choice) => update(() => turns = choice.single),
        ),
        const SizedBox(height: 12),
        _TurnFlowSummary(turns: turns),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Duração de cada virada',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (widget.onManagePresets != null)
              TextButton.icon(
                onPressed: widget.onManagePresets,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Opções'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          key: dropdownKey,
          isExpanded: true,
          initialValue: dropdownValue,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.timer_outlined),
            labelText: 'Tempo por virada',
          ),
          items: [
            for (final preset in presets)
              DropdownMenuItem<int>(
                value: preset.seconds,
                child: Text(
                  preset.displayName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const DropdownMenuItem<int>(
              value: _customDuration,
              child: Text('Outro tempo (definir na hora)'),
            ),
          ],
          onChanged: _selectDuration,
        ),
        if (isCustom) ...[
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, label) in const ['Horas', 'Min', 'Seg'].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: parts[i],
                    selectAllOnFocus: true,
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: InputDecoration(labelText: label),
                    onChanged: (_) => update(() {}),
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
        ],
        const SizedBox(height: 24),
        TextFormField(
          initialValue: price,
          selectAllOnFocus: true,
          onChanged: (s) => update(() => price = s),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Preço do bronze',
            prefixText: 'R\$ ',
            hintText: '0,00',
          ),
          validator: (s) => parsePrice(s ?? '') == null
              ? 'Informe um preço entre 0 e 99.999.999,99.'
              : null,
        ),
        const SizedBox(height: 20),
        if (valid != null)
          Card(
            child: ListTile(
              leading: Icon(
                Icons.timelapse_rounded,
                color: theme.colorScheme.primary,
              ),
              title: const Text('Tempo total previsto'),
              subtitle: Text(
                '${durationText(valid.seconds * turns)}  ($turns× ${formatTurnDuration(valid.seconds)})',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Get.isRegistered<TurnPresetController>()) {
      final controller = Get.find<TurnPresetController>();
      return Obx(() => _buildFields(context, controller.presets.toList()));
    }
    return _buildFields(context, const []);
  }
}

class _TurnFlowSummary extends StatelessWidget {
  const _TurnFlowSummary({required this.turns});
  final int turns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final steps = TurnStep.standard.take(turns).toList();
    final groups = <(TurnStage, List<TurnStep>)>[];
    for (final step in steps) {
      if (groups.isNotEmpty && groups.last.$1 == step.stage) {
        groups.last.$2.add(step);
      } else {
        groups.add((step.stage, [step]));
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            turns == Session.defaultTurns
                ? 'Sequência completa (6 viradas)'
                : 'Sequência das viradas',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final (index, group) in groups.indexed) ...[
            if (index > 0) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  turnStageIcon(group.$1),
                  size: 18,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface,
                      ),
                      children: [
                        TextSpan(
                          text: group.$2.length == 1
                              ? '${group.$2.first.number} • ${group.$1.description}: '
                              : '${group.$2.first.number}–${group.$2.last.number} • ${group.$1.description}: ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(
                          text: group.$2.map((s) => s.side).join(' → '),
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
