import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int? selected;
  int metric = 1;
  static const labels = ['Clientes', 'Bronzes', 'Receita'];

  @override
  Widget build(BuildContext context) {
    final clients = Get.find<ClientController>();
    final history = Get.find<BronzeController>();
    final packages = Get.isRegistered<PackageController>()
        ? Get.find<PackageController>()
        : null;
    final theme = Theme.of(context);
    return Obx(() {
      final current = DateTime.now().year;
      final pkgList = packages?.packages.toList() ?? const <BronzePackage>[];
      final years = {
        current,
        ...clients.clients.map((c) => c.since.year),
        ...history.bronzes.map((b) => b.timestamp.year),
        ...pkgList.map((p) => p.createdAt.year),
      }.toList()..sort((a, b) => b.compareTo(a));
      final year = years.contains(selected) ? selected! : current;
      final totals = List.filled(12, Decimal.zero);
      if (metric == 0) {
        for (final c in clients.clients.where((c) => c.since.year == year)) {
          totals[c.since.month - 1] += Decimal.one;
        }
      } else {
        for (final b in history.bronzes.where(
          (b) => b.timestamp.year == year,
        )) {
          totals[b.timestamp.month - 1] += metric == 1 ? Decimal.one : b.price;
        }
        if (metric == 2) {
          for (final p in pkgList.where((p) => p.createdAt.year == year)) {
            totals[p.createdAt.month - 1] += p.price;
          }
        }
      }
      final sum = totals.reduce((a, b) => a + b);
      final max = totals.reduce((a, b) => a > b ? a : b);
      String format(Decimal n) => metric == 2 ? money(n) : n.toString();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Resumo'),
          actions: [
            PopupMenuButton<int>(
              tooltip: 'Escolher ano',
              initialValue: year,
              onSelected: (y) => setState(() => selected = y),
              itemBuilder: (_) => [
                for (final y in years)
                  PopupMenuItem(value: y, child: Text('$y')),
              ],
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 18),
                    const SizedBox(width: 8),
                    Text('$year', style: theme.textTheme.titleMedium),
                    const Icon(Icons.expand_more),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: Content(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              SunPanel(
                label: '${labels[metric].toUpperCase()} EM $year',
                title: format(sum),
                subtitle: const [
                  'Novos cadastros',
                  'Atendimentos salvos',
                  'Avulsos e pacotes fechados',
                ][metric],
              ),
              const SizedBox(height: 20),
              SegmentedButton<int>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                segments: [
                  for (final (i, label) in labels.indexed)
                    ButtonSegment(value: i, label: Text(label)),
                ],
                selected: {metric},
                onSelectionChanged: (s) => setState(() => metric = s.single),
              ),
              const SizedBox(height: 22),
              Text('Por mês', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      for (final (i, n) in totals.indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 44,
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
                                  color: metric == 2
                                      ? theme.colorScheme.tertiary
                                      : theme.colorScheme.primary,
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                              const SizedBox(width: 14),
                              SizedBox(
                                width: metric == 2 ? 104 : 44,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    format(n),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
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
        ),
      );
    });
  }
}
