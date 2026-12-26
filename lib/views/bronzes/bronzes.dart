import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Report {
  final List<Bronze> items;
  Report(Iterable<Bronze> all, {int? clientId, DateTime? month})
    : items =
          all
              .where(
                (b) =>
                    (clientId == null || b.clientId == clientId) &&
                    (month == null ||
                        b.timestamp.year == month.year &&
                            b.timestamp.month == month.month),
              )
              .toList()
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  int get turns => items.fold(0, (n, b) => n + b.turnArounds);
  int get plannedSeconds =>
      items.fold(0, (n, b) => n + b.sessionTotalSeconds);
  Decimal get income => items.fold(Decimal.zero, (n, b) => n + b.price);
}

class Bronzes extends StatefulWidget {
  const Bronzes({super.key, this.clientId});
  final int? clientId;
  @override
  State<Bronzes> createState() => _BronzesState();
}

class _BronzesState extends State<Bronzes> {
  DateTime? month;
  @override
  Widget build(BuildContext context) {
    final clients = Get.find<ClientController>();
    final history = Get.find<BronzeController>();
    final id = widget.clientId;
    return Obx(() {
      final all = Report(history.bronzes, clientId: id);
      final periods = all.items
          .map((b) => DateTime(b.timestamp.year, b.timestamp.month))
          .toSet();
      final filter = periods.contains(month) ? month : null;
      final report = filter == null ? all : Report(all.items, month: filter);
      final names = {for (final c in clients.clients) c.id: c};
      return Scaffold(
        appBar: AppBar(
          title: Text(id == null ? 'Bronzes' : names[id]?.name ?? 'Histórico'),
        ),
        body: Content(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: 1 + report.items.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                if (all.items.isEmpty) {
                  return const EmptyView(
                    Icons.wb_sunny_outlined,
                    'Nenhum bronze salvo',
                    'Os atendimentos finalizados aparecerão aqui.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<DateTime>(
                      isExpanded: true,
                      key: ValueKey(filter),
                      initialValue: filter,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.calendar_month_outlined),
                        labelText: 'Período',
                      ),
                      items: [
                        const DropdownMenuItem(child: Text('Todo o histórico')),
                        for (final date in periods)
                          DropdownMenuItem(
                            value: date,
                            child: Text(
                              '${Validator.getMonthAbbr(date.month)} de ${date.year}',
                            ),
                          ),
                      ],
                      onChanged: (m) => setState(() => month = m),
                    ),
                    const SizedBox(height: 18),
                    SunPanel(
                      label: 'RECEITA',
                      title: money(report.income),
                      subtitle:
                          '${report.items.length} bronzes  •  ${report.turns} viradas',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 18,
                      ),
                      child: Text(
                        'Tempo previsto  •  ${durationText(report.plannedSeconds)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                );
              }
              final b = report.items[index - 1];
              final c = names[b.clientId];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: c == null
                        ? null
                        : () => openPage(context, ClientDetails(client: c)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              if (c != null) ...[
                                ClientAvatar(c),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c?.name ?? 'Cliente removida',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    Text(Validator.formatDatetime(b.timestamp)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              Text(
                                b.hasVaryingTurns
                                    ? '${b.turnArounds} viradas • ${durationText(b.sessionTotalSeconds)}'
                                    : '${b.turnArounds} × ${durationText(b.totalSecs)}',
                              ),
                              Text(
                                money(b.price),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          if (b.hasVaryingTurns) ...[
                            const SizedBox(height: 6),
                            Text(
                              b.turnDurations!
                                  .map(formatCompactTurnDuration)
                                  .join(' · '),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    });
  }
}
