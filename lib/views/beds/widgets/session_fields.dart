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

Future<int?> showTurnDurationDialog(
  BuildContext context, {
  required String title,
  required int initialSeconds,
  required TurnPresetKind kind,
  List<TurnPreset> stagePresets = const [],
}) => showDialog<int>(
  context: context,
  builder: (_) => _TurnDurationDialog(
    title: title,
    initialSeconds: initialSeconds,
    kind: kind,
    stagePresets: stagePresets,
  ),
);

class SessionFields extends StatefulWidget {
  const SessionFields({
    super.key,
    required this.initial,
    required this.onChanged,
    this.onManagePresets,
    this.showPrice = true,
  });

  final Config? initial;
  final ValueChanged<Config?> onChanged;
  final VoidCallback? onManagePresets;
  final bool showPrice;

  @override
  State<SessionFields> createState() => _SessionFieldsState();
}

class _SessionFieldsState extends State<SessionFields> {
  static const int _customDuration = -1;
  static const int _mixedDuration = -2;

  late int turns = widget.initial?.turnArounds ?? Session.defaultTurns;
  late List<int> turnDurations;
  late int macaSelection;
  late int chairSelection;
  late final List<TextEditingController> macaParts;
  late final List<TextEditingController> chairParts;
  // Mostre a precisão original dos valores antigos até que sejam corrigidos.
  late String price = _initialPrice(widget.initial?.price);

  List<TurnPreset> _presetsFor(TurnPresetKind kind) =>
      Get.isRegistered<TurnPresetController>()
          ? Get.find<TurnPresetController>().forKind(kind)
          : const [];

  @override
  void initState() {
    super.initState();
    final macaPresets = _presetsFor(TurnPresetKind.maca);
    final chairPresets = _presetsFor(TurnPresetKind.cadeira);
    final initial = widget.initial;

    final defaultMaca = initial?.macaSeconds ??
        (macaPresets.any((p) => p.seconds == TurnPreset.defaultMacaDuration)
            ? TurnPreset.defaultMacaDuration
            : (macaPresets.isNotEmpty
                  ? macaPresets.first.seconds
                  : TurnPreset.defaultMacaDuration));
    final defaultChair = initial != null && initial.turnArounds >= 3
        ? initial.chairSeconds
        : (chairPresets.any(
                (p) => p.seconds == TurnPreset.defaultCadeiraDuration,
              )
              ? TurnPreset.defaultCadeiraDuration
              : (chairPresets.isNotEmpty
                    ? chairPresets.first.seconds
                    : TurnPreset.defaultCadeiraDuration));

    turnDurations = [
      for (var t = 1; t <= Session.maxTurns; t++)
        if (initial != null && t <= initial.turnArounds)
          initial.durationForTurn(t)
        else if (TurnStep.kindForTurn(t) == TurnPresetKind.cadeira)
          defaultChair
        else
          defaultMaca,
    ];

    if (initial == null && macaPresets.isEmpty) {
      macaParts = [
        TextEditingController(text: '0'),
        TextEditingController(text: ''),
        TextEditingController(text: '0'),
      ];
      macaSelection = _customDuration;
    } else {
      macaParts = _controllersFor(defaultMaca);
      macaSelection = _computeStageSelection(
        TurnPresetKind.maca,
        macaPresets,
      );
    }

    chairParts = _controllersFor(defaultChair);
    chairSelection = _computeStageSelection(
      TurnPresetKind.cadeira,
      chairPresets,
    );
  }

  static List<TextEditingController> _controllersFor(int seconds) => [
    TextEditingController(text: (seconds ~/ 3600).toString()),
    TextEditingController(text: ((seconds % 3600) ~/ 60).toString()),
    TextEditingController(text: (seconds % 60).toString()),
  ];

  void _syncControllers(List<TextEditingController> ctrls, int seconds) {
    ctrls[0].text = (seconds ~/ 3600).toString();
    ctrls[1].text = ((seconds % 3600) ~/ 60).toString();
    ctrls[2].text = (seconds % 60).toString();
  }

  int? _parseControllers(List<TextEditingController> ctrls) {
    final h = int.tryParse(ctrls[0].text);
    final m = int.tryParse(ctrls[1].text);
    final s = int.tryParse(ctrls[2].text);
    if (h == null || m == null || s == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59 || s < 0 || s > 59) return null;
    final total = h * 3600 + m * 60 + s;
    return total > 0 ? total : null;
  }

  List<int> _turnIndicesFor(TurnPresetKind kind, {bool activeOnly = true}) {
    final limit = activeOnly ? turns : Session.maxTurns;
    return [
      for (var t = 1; t <= limit; t++)
        if (TurnStep.kindForTurn(t) == kind) t - 1,
    ];
  }

  int _computeStageSelection(TurnPresetKind kind, List<TurnPreset> presets) {
    final indices = _turnIndicesFor(kind);
    final check = indices.isNotEmpty
        ? indices
        : _turnIndicesFor(kind, activeOnly: false);
    if (check.isEmpty) {
      return presets.isNotEmpty ? presets.first.seconds : _customDuration;
    }
    final unique = {for (final idx in check) turnDurations[idx]};
    if (unique.length > 1) return _mixedDuration;
    final single = unique.single;
    return presets.any((p) => p.seconds == single) ? single : _customDuration;
  }

  @override
  void didUpdateWidget(covariant SessionFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showPrice != widget.showPrice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onChanged(value);
      });
    }
  }

  @override
  void dispose() {
    for (final c in macaParts) {
      c.dispose();
    }
    for (final c in chairParts) {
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
    final parsed = widget.showPrice ? parsePrice(price) : Decimal.zero;
    if (parsed == null) return null;
    if (macaSelection == _customDuration && _parseControllers(macaParts) == null) {
      return null;
    }
    if (turns >= 3 &&
        chairSelection == _customDuration &&
        _parseControllers(chairParts) == null) {
      return null;
    }
    final activeDurations = turnDurations.take(turns).toList();
    if (activeDurations.any((d) => d < 1 || d > 86399)) return null;
    final primaryMaca = activeDurations.first;
    final config = Config(
      defaultHours: primaryMaca ~/ 3600,
      defaultMins: (primaryMaca % 3600) ~/ 60,
      defaultSecs: primaryMaca % 60,
      turnArounds: turns,
      price: parsed,
      turnDurations: List.unmodifiable(activeDurations),
    );
    return config.valid ? config : null;
  }

  void update(VoidCallback change) {
    setState(change);
    widget.onChanged(value);
  }

  void _selectStageDuration(TurnPresetKind kind, int? choice) {
    if (choice == null || choice == _mixedDuration) return;
    final ctrls = kind == TurnPresetKind.maca ? macaParts : chairParts;
    update(() {
      if (kind == TurnPresetKind.maca) {
        macaSelection = choice;
      } else {
        chairSelection = choice;
      }
      final allIndices = _turnIndicesFor(kind, activeOnly: false);
      if (choice == _customDuration) {
        final fallback =
            _parseControllers(ctrls) ??
            (allIndices.isNotEmpty
                ? turnDurations[allIndices.first]
                : (kind == TurnPresetKind.cadeira
                      ? TurnPreset.defaultCadeiraDuration
                      : TurnPreset.defaultMacaDuration));
        _syncControllers(ctrls, fallback);
        for (final idx in allIndices) {
          turnDurations[idx] = fallback;
        }
      } else {
        _syncControllers(ctrls, choice);
        for (final idx in allIndices) {
          turnDurations[idx] = choice;
        }
      }
    });
  }

  void _onCustomChanged(TurnPresetKind kind) {
    final ctrls = kind == TurnPresetKind.maca ? macaParts : chairParts;
    final parsed = _parseControllers(ctrls);
    update(() {
      if (kind == TurnPresetKind.maca) {
        macaSelection = _customDuration;
      } else {
        chairSelection = _customDuration;
      }
      if (parsed != null) {
        for (final idx in _turnIndicesFor(kind, activeOnly: false)) {
          turnDurations[idx] = parsed;
        }
      }
    });
  }

  Future<void> _editSingleTurn(int turnNumber) async {
    final step = TurnStep.forTurn(turnNumber);
    final kind = TurnStep.kindForTurn(turnNumber);
    final presets = _presetsFor(kind);
    final chosen = await showTurnDurationDialog(
      context,
      title: step == null
          ? 'Virada $turnNumber'
          : 'Virada $turnNumber • ${step.label}',
      initialSeconds: turnDurations[turnNumber - 1],
      kind: kind,
      stagePresets: presets,
    );
    if (!mounted || chosen == null) return;
    update(() {
      turnDurations[turnNumber - 1] = chosen;
      final newSel = _computeStageSelection(kind, presets);
      if (kind == TurnPresetKind.maca) {
        macaSelection = newSel;
        if (newSel != _mixedDuration) _syncControllers(macaParts, chosen);
      } else {
        chairSelection = newSel;
        if (newSel != _mixedDuration) _syncControllers(chairParts, chosen);
      }
    });
  }

  List<TurnPreset> _dedupe(List<TurnPreset> raw) {
    final seen = <int>{};
    return [
      for (final p in raw)
        if (p.valid && seen.add(p.seconds)) p,
    ];
  }

  Widget _stageDropdown({
    required BuildContext context,
    required TurnPresetKind kind,
    required String label,
    required IconData icon,
    required int selection,
    required List<TurnPreset> presets,
    required List<TextEditingController> ctrls,
  }) {
    final unique = {
      for (final idx in _turnIndicesFor(kind)) turnDurations[idx],
    };
    final int dropdownValue;
    if (unique.length > 1) {
      dropdownValue = _mixedDuration;
    } else if (selection == _customDuration) {
      dropdownValue = _customDuration;
    } else if (selection > 0 && presets.any((p) => p.seconds == selection)) {
      dropdownValue = selection;
    } else {
      dropdownValue = _customDuration;
    }
    final isCustom = dropdownValue == _customDuration;
    final dropdownKey = ValueKey(
      '${kind.dbValue}_${dropdownValue}_${presets.map((p) => '${p.id}:${p.seconds}:${p.label}').join(',')}',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          key: dropdownKey,
          isExpanded: true,
          initialValue: dropdownValue,
          decoration: InputDecoration(
            prefixIcon: Icon(icon),
            labelText: label,
          ),
          items: [
            if (dropdownValue == _mixedDuration)
              const DropdownMenuItem<int>(
                value: _mixedDuration,
                child: Text('Personalizado por virada'),
              ),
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
          onChanged: (choice) => _selectStageDuration(kind, choice),
        ),
        if (isCustom) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, unit) in const ['Horas', 'Min', 'Seg'].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: ctrls[i],
                    selectAllOnFocus: true,
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: InputDecoration(labelText: unit),
                    onChanged: (_) => _onCustomChanged(kind),
                    validator: (s) {
                      final n = int.tryParse(s ?? '');
                      final max = i == 0 ? 23 : 59;
                      if (n == null || n > max) return '0 a $max';
                      if (i == 0 &&
                          ctrls.every((p) => int.tryParse(p.text) == 0)) {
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
      ],
    );
  }

  Widget _buildFields(BuildContext context, List<TurnPreset> allPresets) {
    final theme = Theme.of(context);
    final macaPresets = _dedupe(
      allPresets.where((p) => p.kind == TurnPresetKind.maca).toList()
        ..sort((a, b) => b.seconds.compareTo(a.seconds)),
    );
    final chairPresets = _dedupe(
      allPresets.where((p) => p.kind == TurnPresetKind.cadeira).toList()
        ..sort((a, b) => b.seconds.compareTo(a.seconds)),
    );
    final valid = value;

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
          onSelectionChanged: (choice) => update(() {
            turns = choice.single;
            if (macaSelection != _customDuration) {
              macaSelection = _computeStageSelection(
                TurnPresetKind.maca,
                macaPresets,
              );
            }
            if (turns >= 3 && chairSelection != _customDuration) {
              chairSelection = _computeStageSelection(
                TurnPresetKind.cadeira,
                chairPresets,
              );
            }
          }),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Duração das viradas',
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
        _stageDropdown(
          context: context,
          kind: TurnPresetKind.maca,
          label: turns >= 3 ? 'Tempo da Maca' : 'Tempo por virada',
          icon: Icons.bed_outlined,
          selection: macaSelection,
          presets: macaPresets,
          ctrls: macaParts,
        ),
        if (turns >= 3) ...[
          const SizedBox(height: 14),
          _stageDropdown(
            context: context,
            kind: TurnPresetKind.cadeira,
            label: 'Tempo da Cadeira',
            icon: Icons.chair_alt_outlined,
            selection: chairSelection,
            presets: chairPresets,
            ctrls: chairParts,
          ),
        ],
        const SizedBox(height: 16),
        _TurnScheduleList(
          turns: turns,
          durations: turnDurations,
          onTapTurn: _editSingleTurn,
        ),
        if (widget.showPrice) ...[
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
        ],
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
                '${durationText(valid.totalPlannedSeconds)}  (${valid.uniformDuration ? '$turns× ${formatTurnDuration(valid.seconds)}' : '$turns viradas'})',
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

class _TurnScheduleList extends StatelessWidget {
  const _TurnScheduleList({
    required this.turns,
    required this.durations,
    required this.onTapTurn,
  });

  final int turns;
  final List<int> durations;
  final ValueChanged<int> onTapTurn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final steps = TurnStep.standard.take(turns).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  turns == Session.defaultTurns
                      ? 'Sequência completa (6 viradas)'
                      : 'Sequência das viradas',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'Toque para alterar',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final step in steps)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onTapTurn(step.number),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  children: [
                    Icon(
                      turnStageIcon(step.stage),
                      size: 18,
                      color: scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${step.number} • ${step.label}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatTurnDuration(durations[step.number - 1]),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.edit_outlined,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TurnDurationDialog extends StatefulWidget {
  const _TurnDurationDialog({
    required this.title,
    required this.initialSeconds,
    required this.kind,
    required this.stagePresets,
  });

  final String title;
  final int initialSeconds;
  final TurnPresetKind kind;
  final List<TurnPreset> stagePresets;

  @override
  State<_TurnDurationDialog> createState() => _TurnDurationDialogState();
}

class _TurnDurationDialogState extends State<_TurnDurationDialog> {
  final form = GlobalKey<FormState>();
  late final List<TextEditingController> parts = [
    TextEditingController(text: (widget.initialSeconds ~/ 3600).toString()),
    TextEditingController(
      text: ((widget.initialSeconds % 3600) ~/ 60).toString(),
    ),
    TextEditingController(text: (widget.initialSeconds % 60).toString()),
  ];

  @override
  void dispose() {
    for (final c in parts) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyPreset(int seconds) {
    setState(() {
      parts[0].text = (seconds ~/ 3600).toString();
      parts[1].text = ((seconds % 3600) ~/ 60).toString();
      parts[2].text = (seconds % 60).toString();
    });
  }

  int? get _parsed {
    final h = int.tryParse(parts[0].text);
    final m = int.tryParse(parts[1].text);
    final s = int.tryParse(parts[2].text);
    if (h == null || m == null || s == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59 || s < 0 || s > 59) return null;
    final total = h * 3600 + m * 60 + s;
    return total > 0 ? total : null;
  }

  void _confirm() {
    if (!form.currentState!.validate()) return;
    final value = _parsed;
    if (value != null) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final current = _parsed;
    final presetSeconds = widget.stagePresets.isNotEmpty
        ? widget.stagePresets.map((p) => p.seconds).toList()
        : (widget.kind == TurnPresetKind.cadeira
              ? TurnPreset.defaultCadeiraSeconds
              : TurnPreset.defaultMacaSeconds);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final secs in presetSeconds)
                  ChoiceChip(
                    label: Text(formatTurnDuration(secs)),
                    selected: current == secs,
                    onSelected: (_) => _applyPreset(secs),
                  ),
              ],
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
                      selectAllOnFocus: true,
                      textInputAction: i == 2
                          ? TextInputAction.done
                          : TextInputAction.next,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: InputDecoration(labelText: label),
                      onChanged: (_) => setState(() {}),
                      onFieldSubmitted: (_) => _confirm(),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(onPressed: _confirm, child: const Text('Aplicar')),
      ],
    );
  }
}
