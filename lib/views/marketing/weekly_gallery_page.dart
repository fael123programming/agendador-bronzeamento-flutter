import 'dart:async';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class WeeklyGalleryPage extends StatefulWidget {
  const WeeklyGalleryPage({super.key});

  @override
  State<WeeklyGalleryPage> createState() => _WeeklyGalleryPageState();
}

class _WeeklyGalleryPageState extends State<WeeklyGalleryPage>
    with WidgetsBindingObserver {
  AdController get _ads => Get.find<AdController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_ads.days.isEmpty) {
      _ads.init();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Também roda quando se fecha o que estava aberto por cima da galeria.
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _followToday());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _followToday();
  }

  Timer? _midnight;

  /// Atualiza "Hoje" e a semana quando a data vira. Com o editor ou um diálogo
  /// por cima, espera a volta: trocar a semana ali mudaria a arte em edição.
  void _followToday() {
    if (!mounted) return;
    _midnight?.cancel();
    final now = _ads.clock();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now) +
          const Duration(seconds: 1),
      _followToday,
    );
    if (ModalRoute.of(context)?.isCurrent == false) return;
    setState(() {});
    _ads.followToday();
  }

  String _weekRangeLabel(DateTime monday) {
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final start = Validator.formatDate(monday).substring(0, 5);
    final end = Validator.formatDate(sunday).substring(0, 5);
    return '$start a $end';
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _syncWeather() async {
    await _ads.syncWeatherForecast();
    final msg = _ads.weatherStatus.value;
    if (mounted && msg != null) message(context, msg);
  }

  Future<void> _resetWeek() async {
    final accepted = await confirm(
      context,
      'Restaurar artes desta semana?',
      'Os textos, estilos e climas editados voltarão para as sugestões automáticas. As fotos escolhidas e as marcas de publicado desta semana também serão apagadas.',
      'Restaurar',
    );
    if (!accepted) return;
    await _ads.resetCurrentWeek();
    if (mounted) message(context, 'Artes da semana restauradas.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anúncios da semana'),
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Atualizar previsão do tempo',
              onPressed: _ads.loadingWeather.value ? null : _syncWeather,
              icon: _ads.loadingWeather.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_sync_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Dados da marca',
            onPressed: () => showBrandProfileDialog(context),
            icon: const Icon(Icons.storefront_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Mais opções',
            onSelected: (value) {
              if (value == 'reset') _resetWeek();
              if (value == 'today') _ads.goToCurrentWeek();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'today', child: Text('Ir para semana atual')),
              PopupMenuItem(
                value: 'reset',
                child: Text('Restaurar sugestões da semana'),
              ),
            ],
          ),
        ],
      ),
      body: Content(
        width: 920,
        child: Obx(() {
          final days = _ads.days.toList();
          final brand = _ads.brand.value;
          final monday = _ads.weekStart.value;
          final now = _ads.clock();
          final today = DateTime(now.year, now.month, now.day);
          final tomorrow = DateTime(today.year, today.month, today.day + 1);
          final currentMonday = AdCopyBank.mondayOf(today);
          final isCurrentWeek = _sameDay(monday, currentMonday);
          final published = _ads.publishedCount;

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 720
                  ? 4
                  : width >= 500
                  ? 3
                  : 2;

              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      IconButton(
                                        tooltip: 'Semana anterior',
                                        onPressed: () => _ads.shiftWeek(-1),
                                        icon: const Icon(
                                          Icons.chevron_left_rounded,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          children: [
                                            Text(
                                              isCurrentWeek
                                                  ? 'Esta semana'
                                                  : 'Semana de ${monday.year}',
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                    color: scheme.primary,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            Text(
                                              _weekRangeLabel(monday),
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Próxima semana',
                                        onPressed: () => _ads.shiftWeek(1),
                                        icon: const Icon(
                                          Icons.chevron_right_rounded,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      6,
                                      10,
                                      4,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '$published de 7 dias publicados',
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ),
                                            if (!isCurrentWeek)
                                              TextButton(
                                                onPressed: _ads.goToCurrentWeek,
                                                style: TextButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                child: const Text('Hoje'),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        LinearProgressIndicator(
                                          value: published / 7,
                                          minHeight: 7,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          stopIndicatorRadius: 0,
                                          backgroundColor:
                                              scheme.surfaceContainerHighest,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Toque em qualquer dia para personalizar frase, estilo, clima e exportar para Stories, WhatsApp ou Facebook.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.56,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final draft = days[index];
                        final isToday = _sameDay(draft.date, today);
                        final isTomorrow = _sameDay(draft.date, tomorrow);
                        return _WeeklyAdTile(
                          draft: draft,
                          brand: brand,
                          isToday: isToday,
                          isTomorrow: isTomorrow,
                          onTap: () => openPage(
                            context,
                            AdEditorPage(initialWeekday: draft.weekday),
                          ),
                        );
                      }, childCount: days.length),
                    ),
                  ),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}

class _WeeklyAdTile extends StatelessWidget {
  const _WeeklyAdTile({
    required this.draft,
    required this.brand,
    required this.isToday,
    required this.isTomorrow,
    required this.onTap,
  });

  final DayAdDraft draft;
  final BrandProfile brand;
  final bool isToday;
  final bool isTomorrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dayLabel =
        '${AdCopyBank.weekdayAbbr(draft.weekday)} • ${Validator.formatDate(draft.date).substring(0, 5)}';

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isToday
              ? scheme.primary
              : scheme.outlineVariant.withValues(alpha: 0.6),
          width: isToday ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: Center(
                      child: AdCanvas(draft: draft, brand: brand),
                    ),
                  ),
                  if (isToday || isTomorrow)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isToday ? scheme.primary : scheme.tertiary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isToday ? 'HOJE' : 'AMANHÃ',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isToday
                                ? scheme.onPrimary
                                : scheme.onTertiary,
                            fontWeight: FontWeight.w800,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                    ),
                  if (draft.published)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFF1E9B4B),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        weatherMoodIcon(draft.weather),
                        size: 14,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    draft.style.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
