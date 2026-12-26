import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_details.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/packages/package_dialog.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Report {
  final List<Bronze> items;
  final List<BronzePackage> packages;
  Report(
    Iterable<Bronze> all, {
    Iterable<BronzePackage> packages = const [],
    int? clientId,
    DateTime? month,
  }) : items =
           all
               .where(
                 (b) =>
                     (clientId == null || b.clientId == clientId) &&
                     (month == null ||
                         b.timestamp.year == month.year &&
                             b.timestamp.month == month.month),
               )
               .toList()
             ..sort((a, b) => b.timestamp.compareTo(a.timestamp)),
       packages =
           packages
               .where(
                 (p) =>
                     (clientId == null || p.clientId == clientId) &&
                     (month == null ||
                         p.createdAt.year == month.year &&
                             p.createdAt.month == month.month),
               )
               .toList()
             ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int get turns => items.fold(0, (n, b) => n + b.turnArounds);
  int get plannedSeconds =>
      items.fold(0, (n, b) => n + b.sessionTotalSeconds);
  Decimal get bronzeIncome => items.fold(Decimal.zero, (n, b) => n + b.price);
  Decimal get packageIncome =>
      packages.fold(Decimal.zero, (n, p) => n + p.price);
  Decimal get income => bronzeIncome + packageIncome;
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
    final packageCtrl = Get.isRegistered<PackageController>()
        ? Get.find<PackageController>()
        : null;
    final id = widget.clientId;
    return Obx(() {
      final allPackages =
          packageCtrl?.packages.toList() ?? const <BronzePackage>[];
      final all = Report(history.bronzes, packages: allPackages, clientId: id);
      final periods =
          {
            ...all.items.map(
              (b) => DateTime(b.timestamp.year, b.timestamp.month),
            ),
            ...all.packages.map(
              (p) => DateTime(p.createdAt.year, p.createdAt.month),
            ),
          }.toList()..sort((a, b) => b.compareTo(a));
      final filter = periods.contains(month) ? month : null;
      final report = filter == null
          ? all
          : Report(all.items, packages: all.packages, month: filter);
      final names = {for (final c in clients.clients) c.id: c};
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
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
                if (all.items.isEmpty && all.packages.isEmpty) {
                  return const EmptyView(
                    Icons.wb_sunny_outlined,
                    'Nenhum bronze salvo',
                    'Os atendimentos finalizados aparecerão aqui.',
                  );
                }
                final pkgCount = report.packages.length;
                final panelSubtitle = pkgCount > 0
                    ? '${report.items.length} bronzes  •  $pkgCount ${pkgCount == 1 ? "pacote" : "pacotes"}  •  ${report.turns} viradas'
                    : '${report.items.length} bronzes  •  ${report.turns} viradas';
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
                      subtitle: panelSubtitle,
                    ),
                    if (report.packages.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
                        child: Text(
                          'Pacotes fechados',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      for (final p in report.packages)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              onTap: names[p.clientId] == null
                                  ? null
                                  : () => openPage(
                                      context,
                                      ClientDetails(client: names[p.clientId]),
                                    ),
                              leading: CircleAvatar(
                                backgroundColor: scheme.primaryContainer,
                                foregroundColor: scheme.onPrimaryContainer,
                                child: const Icon(Icons.loyalty_outlined),
                              ),
                              title: Text(
                                '${names[p.clientId]?.name ?? "Cliente removida"} • ${p.totalBronzes} ${p.totalBronzes == 1 ? "bronze" : "bronzes"}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${p.usedBronzes}/${p.totalBronzes} usados (${p.isActive ? remainingLabel(p.remainingBronzes) : "concluído"})  •  ${Validator.formatDate(p.createdAt)}',
                              ),
                              trailing: Text(
                                money(p.price),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                          ),
                        ),
                    ],
                    if (report.items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 16,
                        ),
                        child: Text(
                          'Tempo previsto  •  ${durationText(report.plannedSeconds)}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                  ],
                );
              }
              final b = report.items[index - 1];
              final c = names[b.clientId];
              final badge = b.packageBadge;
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
                                      style: theme.textTheme.titleMedium,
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
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              Text(
                                b.hasVaryingTurns
                                    ? '${b.turnArounds} viradas • ${durationText(b.sessionTotalSeconds)}'
                                    : '${b.turnArounds} × ${durationText(b.totalSecs)}',
                              ),
                              if (badge != null && b.price == Decimal.zero)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    badge,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                )
                              else
                                Text(
                                  badge != null
                                      ? '$badge  •  ${money(b.price)}'
                                      : money(b.price),
                                  style: theme.textTheme.titleMedium,
                                ),
                            ],
                          ),
                          if (b.hasVaryingTurns) ...[
                            const SizedBox(height: 6),
                            Text(
                              b.turnDurations!
                                  .map(formatCompactTurnDuration)
                                  .join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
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
