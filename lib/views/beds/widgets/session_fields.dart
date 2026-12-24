import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Decimal? parsePrice(String input) {
  final normalized = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(normalized)) return null;
  return Decimal.tryParse(normalized);
}

class SessionFields extends StatefulWidget {
  const SessionFields({
    super.key,
    required this.initial,
    required this.onChanged,
  });
  final Config? initial;
  final ValueChanged<Config?> onChanged;
  @override
  State<SessionFields> createState() => _SessionFieldsState();
}

class _SessionFieldsState extends State<SessionFields> {
  late int turns = widget.initial?.turnArounds ?? 4;
  late final parts = [
    widget.initial?.defaultHours.toString() ?? '0',
    widget.initial?.defaultMins.toString() ?? '',
    widget.initial?.defaultSecs.toString() ?? '0',
  ];
  // Mostre a precisão original dos valores antigos até que sejam corrigidos.
  late String price = _initialPrice(widget.initial?.price);

  static String _initialPrice(Decimal? value) {
    if (value == null) return '';
    return (value.scale > 2 ? value.toString() : value.toStringAsFixed(2))
        .replaceFirst('.', ',');
  }

  Config? get value {
    final parsed = parsePrice(price);
    if (parsed == null) return null;
    final config = Config(
      defaultHours: int.tryParse(parts.first) ?? -1,
      defaultMins: int.tryParse(parts[1]) ?? -1,
      defaultSecs: int.tryParse(parts.last) ?? -1,
      turnArounds: turns,
      price: parsed,
    );
    return config.valid ? config : null;
  }

  void update(VoidCallback change) {
    setState(change);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valid = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Número de viradas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            for (int i = 1; i <= 4; i++)
              ButtonSegment(value: i, label: Text('$i')),
          ],
          selected: {turns},
          onSelectionChanged: (choice) => update(() => turns = choice.single),
        ),
        const SizedBox(height: 24),
        Text('Duração de cada virada', style: theme.textTheme.titleMedium),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, label) in const ['Horas', 'Min', 'Seg'].indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: parts[i],
                  selectAllOnFocus: true,
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: InputDecoration(labelText: label),
                  onChanged: (s) => update(() => parts[i] = s),
                  validator: (s) {
                    final n = int.tryParse(s ?? '');
                    final max = i == 0 ? 23 : 59;
                    if (n == null || n > max) return '0 a $max';
                    if (i == 0 && parts.every((p) => int.tryParse(p) == 0)) {
                      return 'Tempo zero';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ],
        ),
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
                durationText(valid.seconds * turns),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
      ],
    );
  }
}
