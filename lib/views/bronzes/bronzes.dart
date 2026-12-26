import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/screens/client_page.dart';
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
    int? year,
  }) : items =
           all
               .where(
                 (b) =>
                     (clientId == null || b.clientId == clientId) &&
                     (year == null || b.timestamp.year == year) &&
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
                     (year == null || p.createdAt.year == year) &&
                     (month == null ||
                         p.createdAt.year == month.year &&
                             p.createdAt.month == month.month),
               )
               .toList()
             ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int get turns => items.fold(0, (n, b) => n + b.turnArounds);
  int get plannedSeconds => items.fold(0, (n, b) => n + b.sessionTotalSeconds);
  Decimal get bronzeIncome => items.fold(Decimal.zero, (n, b) => n + b.price);
  Decimal get packageIncome =>
      packages.fold(Decimal.zero, (n, p) => n + p.price);
  Decimal get income => bronzeIncome + packageIncome;
}

/// Histórico completo de uma cliente, com receita e período.
class Bronzes extends StatefulWidget {
  const Bronzes({super.key, required this.clientId});
  final int clientId;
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
      final all = Report(
        history.bronzes,
        packages: packageCtrl?.packages ?? const <BronzePackage>[],
        clientId: id,
      );
      final periods = {
        for (final b in all.items)
          DateTime(b.timestamp.year, b.timestamp.month),
        for (final p in all.packages)
          DateTime(p.createdAt.year, p.createdAt.month),
      }.toList()..sort((a, b) => b.compareTo(a));
      final filter = periods.contains(month) ? month : null;
      final report = filter == null
          ? all
          : Report(all.items, packages: all.packages, month: filter);
      final client = clients.clients.firstWhereOrNull((c) => c.id == id);
      return Scaffold(
        appBar: AppBar(title: Text(client?.name ?? 'Histórico')),
        body: Content(
          child: all.items.isEmpty && all.packages.isEmpty
              ? ListView(
                  children: const [
                    EmptyView(
                      Icons.wb_sunny_outlined,
                      'Nenhum bronze salvo',
                      'Os atendimentos finalizados aparecerão aqui.',
                    ),
                  ],
                )
              : ReportList(
                  report: report,
                  header: [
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
                            child: Text(monthLabel(date)),
                          ),
                      ],
                      onChanged: (m) => setState(() => month = m),
                    ),
                    const SizedBox(height: 18),
                    SunPanel(
                      label: 'RECEITA',
                      title: money(report.income),
                      subtitle: [
                        countText(report.items.length, 'bronze', 'bronzes'),
                        if (report.packages.isNotEmpty)
                          countText(
                            report.packages.length,
                            'pacote',
                            'pacotes',
                          ),
                        countText(report.turns, 'virada', 'viradas'),
                        if (report.items.isNotEmpty)
                          'Tempo previsto ${durationText(report.plannedSeconds)}',
                      ].join('  •  '),
                    ),
                  ],
                ),
        ),
      );
    });
  }
}

/// "Dezembro de 2026"
String monthLabel(DateTime date) =>
    '${Validator.monthNames[date.month - 1]} de ${date.year}';

/// Pacotes e atendimentos de um período, montados conforme a rolagem.
class ReportList extends StatelessWidget {
  const ReportList({
    super.key,
    required this.report,
    required this.header,
    this.clients,
  });
  final Report report;
  final List<Widget> header;

  /// Com o mapa de clientes, cada cartão mostra o nome e abre a ficha.
  final Map<int, Client>? clients;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Text(text, style: style),
    );
    final packages = report.packages, items = report.items;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList.list(children: header),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (packages.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: title('Pacotes fechados (${packages.length})'),
                ),
                SliverList.builder(
                  itemCount: packages.length,
                  itemBuilder: (_, i) => _PackageCard(packages[i], clients),
                ),
              ],
              if (items.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: title('Atendimentos (${items.length})'),
                ),
                SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) => BronzeCard(items[i], clients: clients),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard(this.package, this.clients);
  final BronzePackage package;
  final Map<int, Client>? clients;

  @override
  Widget build(BuildContext context) {
    final p = package;
    final client = clients?[p.clientId];
    final size = 'Pacote de ${countText(p.totalBronzes, 'bronze', 'bronzes')}';
    return _RecordCard(
      client: client,
      title: clients == null ? size : client?.name ?? 'Cliente removida',
      lines: [
        if (clients != null) size,
        '${p.usedBronzes} de ${p.totalBronzes} usados • ${p.isActive ? remainingLabel(p.remainingBronzes) : "concluído"}',
        Validator.formatDate(p.createdAt),
      ],
      price: money(p.price),
    );
  }
}

/// Um atendimento salvo.
class BronzeCard extends StatelessWidget {
  const BronzeCard(this.bronze, {super.key, this.clients});
  final Bronze bronze;
  final Map<int, Client>? clients;

  @override
  Widget build(BuildContext context) {
    final b = bronze;
    final client = clients?[b.clientId];
    final date = Validator.formatDatetime(b.timestamp);
    final badge = b.packageBadge;
    return _RecordCard(
      client: client,
      title: clients == null ? date : client?.name ?? 'Cliente removida',
      lines: [
        if (clients != null) date,
        b.hasVaryingTurns
            ? '${countText(b.turnArounds, 'virada', 'viradas')} • ${durationText(b.sessionTotalSeconds)}'
            : '${b.turnArounds} × ${durationText(b.totalSecs)}',
        if (b.hasVaryingTurns)
          b.turnDurations!.map(formatCompactTurnDuration).join(' · '),
      ],
      tag: badge,
      price: badge == null || b.price != Decimal.zero ? money(b.price) : null,
    );
  }
}

/// Cartão de um pacote ou atendimento. Com a cliente, abre a ficha dela.
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.client,
    required this.title,
    required this.lines,
    this.tag,
    this.price,
  });
  final Client? client;
  final String title;
  final List<String> lines;
  final String? tag, price;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = client;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: c == null
              ? null
              : () => openPage(context, ClientPage(clientId: c.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (c != null) ...[ClientAvatar(c), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      for (final line in lines)
                        Text(
                          line,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (tag != null) Tag(tag!),
                    if (price != null)
                      Text(price!, style: theme.textTheme.titleMedium),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
