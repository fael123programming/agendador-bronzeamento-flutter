import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum _Scope {
  month('Mês'),
  year('Ano'),
  all('Tudo');

  const _Scope(this.label);
  final String label;
}

enum _Metric {
  income('Receita'),
  bronzes('Bronzes'),
  clients('Clientes');

  const _Metric(this.label);
  final String label;
}

/// Receita, números e atendimentos de um mês, de um ano ou de todo o histórico.
class Summary extends StatefulWidget {
  const Summary({super.key});
  @override
  State<Summary> createState() => _SummaryState();
}

class _SummaryState extends State<Summary> {
  _Scope scope = _Scope.month;
  _Metric metric = _Metric.income;

  /// Mês escolhido. Nulo acompanha o mês corrente.
  DateTime? chosen;

  static DateTime _month(DateTime date) => DateTime(date.year, date.month);

  Widget _periodBar(DateTime month, DateTime first, DateTime last) {
    final yearly = scope == _Scope.year;
    final title = switch (scope) {
      _Scope.month => monthLabel(month),
      _Scope.year => '${month.year}',
      _Scope.all => 'Todo o histórico',
    };
    final text = Text(
      title,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge,
    );
    if (scope == _Scope.all) {
      return SizedBox(height: 48, child: Center(child: text));
    }
    void move(int step) {
      final target = DateTime(
        month.year + (yearly ? step : 0),
        month.month + (yearly ? 0 : step),
      );
      setState(
        () => chosen = target.isBefore(first)
            ? first
            : target.isAfter(last)
            ? last
            : target,
      );
    }

    final hasPrevious = yearly ? month.year > first.year : month.isAfter(first);
    final hasNext = yearly ? month.year < last.year : month.isBefore(last);
    return Row(
      children: [
        IconButton(
          tooltip: yearly ? 'Ano anterior' : 'Mês anterior',
          onPressed: hasPrevious ? () => move(-1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(child: text),
        IconButton(
          tooltip: yearly ? 'Próximo ano' : 'Próximo mês',
          onPressed: hasNext ? () => move(1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  Widget _months(
    int year,
    List<Decimal> totals,
    DateTime first,
    DateTime last,
  ) {
    final theme = Theme.of(context);
    final income = metric == _Metric.income;
    final max = totals.reduce((a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mês a mês', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            SegmentedButton<_Metric>(
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              segments: [
                for (final m in _Metric.values)
                  ButtonSegment(value: m, label: Text(m.label)),
              ],
              selected: {metric},
              onSelectionChanged: (s) => setState(() => metric = s.single),
            ),
            const SizedBox(height: 8),
            for (final (i, n) in totals.indexed)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap:
                    DateTime(year, i + 1).isBefore(first) ||
                        DateTime(year, i + 1).isAfter(last)
                    ? null
                    : () => setState(() {
                        chosen = DateTime(year, i + 1);
                        scope = _Scope.month;
                      }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(
                          Validator.getMonthAbbr(i + 1),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: max == Decimal.zero
                              ? 0
                              : n.toDouble() / max.toDouble(),
                          borderRadius: BorderRadius.circular(8),
                          stopIndicatorRadius: 0,
                          minHeight: 12,
                          color: theme.colorScheme.tertiary,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: income ? 104 : 40,
                        child: Text(
                          income ? money(n) : '$n',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clients = Get.find<ClientController>();
    final history = Get.find<BronzeController>();
    final timers = Get.find<TimerController>();
    final packages = Get.isRegistered<PackageController>()
        ? Get.find<PackageController>()
        : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resumo'),
        actions: const [SettingsButton()],
      ),
      body: Content(
        child: Obx(() {
          final all = Report(
            history.bronzes,
            packages: packages?.packages ?? const <BronzePackage>[],
          );
          final people = clients.clients.toList();
          final current = _month(timers.today.value);
          var first = current, last = current;
          for (final date in [
            ...all.items.map((b) => b.timestamp),
            ...all.packages.map((p) => p.createdAt),
            ...people.map((c) => c.since),
          ]) {
            final month = _month(date);
            if (month.isBefore(first)) first = month;
            if (month.isAfter(last)) last = month;
          }
          final month = chosen ?? current;
          final report = switch (scope) {
            _Scope.month => Report(
              all.items,
              packages: all.packages,
              month: month,
            ),
            _Scope.year => Report(
              all.items,
              packages: all.packages,
              year: month.year,
            ),
            _Scope.all => all,
          };
          final added = people
              .where(
                (c) => switch (scope) {
                  _Scope.month => _month(c.since) == month,
                  _Scope.year => c.since.year == month.year,
                  _Scope.all => true,
                },
              )
              .toList();
          final totals = List.filled(12, Decimal.zero);
          void add(DateTime date, Decimal n) => totals[date.month - 1] += n;
          switch (metric) {
            case _Metric.income:
              for (final b in report.items) {
                add(b.timestamp, b.price);
              }
              for (final p in report.packages) {
                add(p.createdAt, p.price);
              }
            case _Metric.bronzes:
              for (final b in report.items) {
                add(b.timestamp, Decimal.one);
              }
            case _Metric.clients:
              for (final c in added) {
                add(c.since, Decimal.one);
              }
          }
          final empty = report.items.isEmpty && report.packages.isEmpty;
          return ReportList(
            report: report,
            clients: {for (final c in people) c.id: c},
            header: [
              SegmentedButton<_Scope>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                segments: [
                  for (final s in _Scope.values)
                    ButtonSegment(value: s, label: Text(s.label)),
                ],
                selected: {scope},
                onSelectionChanged: (s) => setState(() => scope = s.single),
              ),
              const SizedBox(height: 8),
              _periodBar(month, first, last),
              const SizedBox(height: 8),
              SunPanel(
                label: 'RECEITA',
                title: money(report.income),
                subtitle: report.packages.isEmpty
                    ? null
                    : 'Avulsos ${money(report.bronzeIncome)}\nPacotes ${money(report.packageIncome)}',
              ),
              const SizedBox(height: 12),
              _Numbers([
                ('Bronzes', '${report.items.length}'),
                (
                  scope == _Scope.all ? 'Clientes' : 'Clientes novas',
                  '${added.length}',
                ),
                ('Viradas', '${report.turns}'),
                ('Tempo previsto', durationText(report.plannedSeconds)),
              ]),
              if (scope == _Scope.year) ...[
                const SizedBox(height: 12),
                _months(month.year, totals, first, last),
              ],
              if (empty)
                EmptyView(
                  Icons.wb_sunny_outlined,
                  all.items.isEmpty && all.packages.isEmpty
                      ? 'Nenhum bronze salvo'
                      : 'Nenhum bronze neste período',
                  'Os atendimentos finalizados aparecerão aqui.',
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers(this.values);
  final List<(String, String)> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, size) {
        const gap = 10.0;
        final columns = size.maxWidth >= 520 ? 4 : 2;
        final width = (size.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (label, value) in values)
              SizedBox(
                width: width,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(value, style: theme.textTheme.titleLarge),
                        ),
                        Text(
                          label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
