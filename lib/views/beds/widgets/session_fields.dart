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

/// "6 viradas • 1h40"
String sessionSummary(Config config) =>
    '${countText(config.turnArounds, 'virada', 'viradas')} • ${formatCompactTurnDuration(config.totalPlannedSeconds)}';

/// Texto inicial do preço. Mostre a precisão original dos valores antigos até
/// que sejam corrigidos.
String priceText(Decimal? value) => value == null
    ? ''
    : (value.scale > 2 ? value.toString() : value.toStringAsFixed(2))
          .replaceFirst('.', ',');

class PriceField extends StatelessWidget {
  const PriceField({super.key, required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: initial,
    selectAllOnFocus: true,
    onChanged: onChanged,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: const InputDecoration(
      labelText: 'Preço do bronze',
      prefixText: 'R\$ ',
      hintText: '0,00',
    ),
    validator: (s) => parsePrice(s ?? '') == null
        ? 'Informe um preço entre 0 e 99.999.999,99.'
        : null,
  );
}

IconData turnStageIcon(TurnStage stage) => switch (stage) {
  TurnStage.maca => Icons.bed_outlined,
  TurnStage.cadeira => Icons.chair_alt_outlined,
  TurnStage.brucos => Icons.airline_seat_flat_outlined,
};

/// Horas, minutos e segundos lado a lado.
class TimeFields extends StatelessWidget {
  const TimeFields({
    super.key,
    required this.parts,
    this.autofocus = false,
    this.onDone,
  });
  final List<TextEditingController> parts;

  /// Abre já nos minutos, que quase sempre é o que muda.
  final bool autofocus;

  /// Chamado ao concluir pelo teclado, quando este é o último campo.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      for (final (i, label) in const ['Horas', 'Min', 'Seg'].indexed)
        Expanded(
          child: TextFormField(
            controller: parts[i],
            autofocus: autofocus && i == 1,
            selectAllOnFocus: true,
            style: Theme.of(context).textTheme.headlineSmall,
            textInputAction: i == 2 && onDone != null
                ? TextInputAction.done
                : TextInputAction.next,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            // O número é grande; vazio, o nome do campo não caberia no lugar.
            decoration: InputDecoration(
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            onFieldSubmitted: i == 2 && onDone != null
                ? (_) => onDone!()
                : null,
            validator: (s) {
              final n = int.tryParse(s ?? '');
              final max = i == 0 ? 23 : 59;
              if (n == null || n > max) return '0 a $max';
              if (i == 0 && parts.every((p) => int.tryParse(p.text) == 0)) {
                return 'Tempo zero';
              }
              return null;
            },
          ),
        ),
    ],
  );
}

/// Escolha do tempo de uma virada. Devolve os segundos. A etapa vai no corpo
/// da tela: o nome é longo demais para a barra do topo.
Future<int?> openTurnDurationForm(
  BuildContext context, {
  required String title,
  required String? step,
  required int initialSeconds,
  required TurnPresetKind kind,
  List<TurnPreset> stagePresets = const [],
}) => openPage<int>(
  context,
  _TurnDurationForm(
    title: title,
    step: step,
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
    this.timesOnly = false,
  });

  final Config? initial;
  final ValueChanged<Config?> onChanged;

  /// Sem o preço nem o tempo total, que a Nova maca mostra por conta própria.
  final bool timesOnly;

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
  late String price = priceText(widget.initial?.price);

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
  void dispose() {
    for (final c in macaParts) {
      c.dispose();
    }
    for (final c in chairParts) {
      c.dispose();
    }
    super.dispose();
  }

  Config? get value {
    final parsed = widget.timesOnly ? Decimal.zero : parsePrice(price);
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
    final chosen = await openTurnDurationForm(
      context,
      title: 'Virada $turnNumber',
      step: step?.label,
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
        Text('Duração das viradas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        _stageDropdown(
          context: context,
          kind: TurnPresetKind.maca,
          label: switch (turns) {
            <= 2 => 'Tempo por virada',
            <= 4 => 'Maca',
            _ => 'Maca e de bruços',
          },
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
            label: 'Cadeira',
            icon: Icons.chair_alt_outlined,
            selection: chairSelection,
            presets: chairPresets,
            ctrls: chairParts,
          ),
        ],
        const SizedBox(height: 8),
        _TurnScheduleList(
          turns: turns,
          durations: turnDurations,
          onTapTurn: _editSingleTurn,
        ),
        if (!widget.timesOnly) ...[
          const SizedBox(height: 16),
          PriceField(
            initial: price,
            onChanged: (s) => update(() => price = s),
          ),
          const SizedBox(height: 20),
        ],
        if (!widget.timesOnly && valid != null)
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

/// Tempo diferente numa virada só: fica recolhido, porque quase nunca muda.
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
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const PageStorageKey('mudar_virada'),
        tilePadding: EdgeInsets.zero,
        title: const Text('Mudar uma virada'),
        subtitle: Text(
          durations.take(turns).map(formatCompactTurnDuration).join(' · '),
        ),
        children: [
          for (final step in TurnStep.standard.take(turns))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(turnStageIcon(step.stage), color: scheme.primary),
              title: Text('${step.number} • ${step.label}'),
              trailing: Text(
                formatTurnDuration(durations[step.number - 1]),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                ),
              ),
              onTap: () => onTapTurn(step.number),
            ),
        ],
      ),
    );
  }
}

class _TurnDurationForm extends StatefulWidget {
  const _TurnDurationForm({
    required this.title,
    required this.step,
    required this.initialSeconds,
    required this.kind,
    required this.stagePresets,
  });

  final String title;
  final String? step;
  final int initialSeconds;
  final TurnPresetKind kind;
  final List<TurnPreset> stagePresets;

  @override
  State<_TurnDurationForm> createState() => _TurnDurationFormState();
}

class _TurnDurationFormState extends State<_TurnDurationForm> {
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
    parts[0].text = (seconds ~/ 3600).toString();
    parts[1].text = ((seconds % 3600) ~/ 60).toString();
    parts[2].text = (seconds % 60).toString();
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
    if (!validateForm(form)) return;
    final value = _parsed;
    if (value != null) closePage(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final current = _parsed;
    final presetSeconds = widget.stagePresets.isNotEmpty
        ? widget.stagePresets.map((p) => p.seconds).toList()
        : (widget.kind == TurnPresetKind.cadeira
              ? TurnPreset.defaultCadeiraSeconds
              : TurnPreset.defaultMacaSeconds);
    return FormPage(
      form: form,
      title: widget.title,
      changed: () => current != widget.initialSeconds,
      onChanged: () => setState(() {}),
      action: 'Aplicar',
      onAction: _confirm,
      children: [
        if (widget.step case final step?)
          Text(step, style: Theme.of(context).textTheme.titleLarge),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final secs in presetSeconds)
              ChoiceChip(
                label: Text(formatTurnDuration(secs)),
                selected: current == secs,
                onSelected: (_) => _applyPreset(secs),
              ),
          ],
        ),
        TimeFields(parts: parts, onDone: _confirm),
      ],
    );
  }
}
