import 'dart:async';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_exporter.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_editor_page.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Anúncios: a arte de hoje pronta para postar e os outros dias da semana.
class AdsPage extends StatefulWidget {
  const AdsPage({super.key});

  @override
  State<AdsPage> createState() => _AdsPageState();
}

class _AdsPageState extends State<AdsPage> with WidgetsBindingObserver {
  final _boundaryKey = GlobalKey();
  AdController get _ads => Get.find<AdController>();
  bool _exporting = false;
  Timer? _midnight;
  late DateTime _today = DateUtils.dateOnly(_ads.clock());

  /// Dia da semana escolhido na faixa. Nulo mostra o de hoje.
  int? _picked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_ads.days.isEmpty) _ads.init();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Também roda quando se fecha o que estava aberto por cima.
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
    final today = DateUtils.dateOnly(now);
    if (today != _today) {
      setState(() {
        _today = today;
        _picked = null;
      });
    }
    _ads.followToday();
  }

  void _goToToday() {
    setState(() => _picked = null);
    _ads.goToCurrentWeek();
  }

  Future<void> _syncWeather() async {
    await _ads.syncWeatherForecast();
    final msg = _ads.weatherStatus.value;
    if (mounted && msg != null) message(context, msg);
  }

  Future<void> _resetWeek() async {
    final accepted = await confirm(
      context,
      'Restaurar artes desta semana?',
      'Os textos, estilos e climas editados voltarão para as sugestões automáticas, e os dias fechados voltarão a abrir. As fotos escolhidas e as marcas de publicado desta semana também serão apagadas.',
      'Restaurar',
    );
    if (!accepted) return;
    await _ads.resetCurrentWeek();
    if (mounted) message(context, 'Artes da semana restauradas.');
  }

  Future<void> _copyCaption(DayAdDraft draft) async {
    final caption = AdCopyBank.buildCaption(draft, _ads.brand.value);
    await Clipboard.setData(ClipboardData(text: caption));
    if (mounted) message(context, 'Legenda copiada!');
  }

  Future<void> _export(DayAdDraft draft, SocialTarget target) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size;
      final png = await AdExporter.capturePng(
        _boundaryKey,
        format: draft.format,
      );
      final file = await AdExporter.writeTempPng(png, draft: draft);
      final caption = AdCopyBank.buildCaption(draft, _ads.brand.value);
      // Copia a legenda automaticamente no Instagram/Facebook para facilitar colar.
      if (target == SocialTarget.instagramStory ||
          target == SocialTarget.facebookStory) {
        try {
          await Clipboard.setData(ClipboardData(text: caption));
        } catch (_) {}
      }
      final outcome = await AdExporter.share(
        file: file,
        target: target,
        format: draft.format,
        caption: caption,
        shareOrigin: origin,
      );
      if (outcome == ExportOutcome.dismissed) return;
      await _ads.markPublished(draft, published: true);
      if (!mounted) return;
      if (outcome == ExportOutcome.launchedDirect) {
        message(
          context,
          target == SocialTarget.whatsapp
              ? 'Arte enviada para o WhatsApp!'
              : 'Abrindo ${target.label} (legenda copiada)!',
        );
      } else if (target != SocialTarget.system) {
        message(
          context,
          '${target.label} não encontrado — aberto o compartilhamento do aparelho.',
        );
      }
    } catch (_) {
      if (mounted) {
        message(context, 'Não foi possível exportar a arte. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _weekBar(BuildContext context, DateTime monday, bool showsToday) {
    final theme = Theme.of(context);
    String short(DateTime date) => Validator.formatDate(date).substring(0, 5);
    return Row(
      children: [
        IconButton(
          tooltip: 'Semana anterior',
          onPressed: () => _ads.shiftWeek(-1),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                monday == AdCopyBank.mondayOf(_today)
                    ? 'Esta semana'
                    : 'Semana de ${monday.year}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${short(monday)} a ${short(DateTime(monday.year, monday.month, monday.day + 6))}',
                style: theme.textTheme.titleMedium,
              ),
              Text(
                '${_ads.publishedCount} de 7 dias publicados',
                style: theme.textTheme.bodySmall,
              ),
              if (!showsToday)
                TextButton(
                  onPressed: _goToToday,
                  child: const Text('Ir para hoje'),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Próxima semana',
          onPressed: () => _ads.shiftWeek(1),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  Widget _preview(DayAdDraft draft, BrandProfile brand) {
    final story = draft.format == AdFormat.story;
    return Center(
      child: Container(
        width: story ? 240 : 300,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        // A arte capturada tem sempre a mesma medida. Assim o PNG sai com
        // 1080 px, seja qual for o tamanho mostrado na tela.
        child: FittedBox(
          child: RepaintBoundary(
            key: _boundaryKey,
            child: SizedBox(
              width: 360,
              child: AdCanvas(draft: draft, brand: brand),
            ),
          ),
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, DayAdDraft draft, BrandProfile brand) =>
      Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Legenda'),
          subtitle: const Text('Copiada automaticamente ao exportar'),
          trailing: IconButton(
            tooltip: 'Copiar legenda',
            onPressed: () => _copyCaption(draft),
            icon: const Icon(Icons.copy_rounded),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            SelectableText(
              AdCopyBank.buildCaption(draft, brand),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );

  Widget _day(BuildContext context, DayAdDraft draft, BrandProfile brand) {
    final theme = Theme.of(context);
    final date =
        '${AdCopyBank.weekdayName(draft.weekday)}, ${Validator.formatDate(draft.date).substring(0, 5)}';
    final tomorrow = DateTime(_today.year, _today.month, _today.day + 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          draft.date == _today
              ? 'Hoje • $date'
              : draft.date == tomorrow
              ? 'Amanhã • $date'
              : date,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
              onPressed: () => openPage(
                context,
                AdEditorPage(initialWeekday: draft.weekday),
              ),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar arte'),
            ),
            FilterChip(
              tooltip: draft.published
                  ? 'Marcar como não publicado'
                  : 'Marcar como publicado',
              label: Text(draft.published ? 'Publicado' : 'Marcar publicado'),
              selected: draft.published,
              onSelected: (value) =>
                  _ads.markPublished(draft, published: value),
            ),
            FilterChip(
              tooltip: draft.closed
                  ? 'Voltar ao anúncio normal'
                  : 'Avisar que não haverá atendimento',
              label: Text(draft.closed ? 'Fechado' : 'Marcar fechado'),
              selected: draft.closed,
              onSelected: (value) =>
                  setDayClosed(context, draft, closed: value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _preview(draft, brand),
        const SizedBox(height: 18),
        _caption(context, draft, brand),
      ],
    );
  }

  Widget _exportBar(BuildContext context, DayAdDraft draft) {
    final scheme = Theme.of(context).colorScheme;
    VoidCallback? send(SocialTarget target) =>
        _exporting ? null : () => _export(draft, target);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 3,
              child: _exporting
                  ? const LinearProgressIndicator(minHeight: 3)
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 8),
              child: Row(
                children: [
                  for (final (label, icon, color, target) in const [
                    (
                      'Instagram',
                      Icons.camera_alt_outlined,
                      Color(0xFFC13584),
                      SocialTarget.instagramStory,
                    ),
                    (
                      'WhatsApp',
                      Icons.chat_rounded,
                      Color(0xFF1E9B4B),
                      SocialTarget.whatsapp,
                    ),
                    (
                      'Facebook',
                      Icons.facebook_rounded,
                      Color(0xFF1877F2),
                      SocialTarget.facebookStory,
                    ),
                  ]) ...[
                    Expanded(
                      child: _ExportButton(
                        label: label,
                        icon: icon,
                        color: color,
                        onPressed: send(target),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  IconButton.filledTonal(
                    tooltip: 'Compartilhar em outros apps',
                    onPressed: send(SocialTarget.system),
                    icon: const Icon(Icons.share_outlined),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final days = _ads.days.toList();
    final brand = _ads.brand.value;
    final weekday = _picked ?? _today.weekday;
    final draft = days.firstWhereOrNull((d) => d.weekday == weekday);
    final loading = _ads.loadingWeather.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anúncios'),
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: 'Mais opções',
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _syncWeather,
                enabled: !loading,
                child: const Text('Atualizar previsão do tempo'),
              ),
              PopupMenuItem(
                value: () => showBrandProfileDialog(context),
                child: const Text('Dados da marca'),
              ),
              PopupMenuItem(
                value: _resetWeek,
                child: const Text('Restaurar sugestões da semana'),
              ),
            ],
          ),
          const SettingsButton(),
        ],
        bottom: !loading
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              ),
      ),
      body: draft == null
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              // A arte na tela é a que está sendo capturada.
              absorbing: _exporting,
              child: Content(
                width: 560,
                // Pinta a arte inteira mesmo fora da vista. Uma ListView não
                // pintaria, e não haveria o que exportar.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _weekBar(
                        context,
                        _ads.weekStart.value,
                        draft.date == _today,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final d in days)
                            Expanded(
                              child: _DayThumb(
                                key: ValueKey('dia_${d.weekday}'),
                                draft: d,
                                brand: brand,
                                today: d.date == _today,
                                selected: d.weekday == weekday,
                                onTap: () =>
                                    setState(() => _picked = d.weekday),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _day(context, draft, brand),
                    ],
                  ),
                ),
              ),
            ),
      bottomNavigationBar: draft == null ? null : _exportBar(context, draft),
    );
  });
}

/// Miniatura de um dia na faixa da semana.
class _DayThumb extends StatelessWidget {
  const _DayThumb({
    super.key,
    required this.draft,
    required this.brand,
    required this.today,
    required this.selected,
    required this.onTap,
  });

  final DayAdDraft draft;
  final BrandProfile brand;
  final bool today, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final abbr = AdCopyBank.weekdayAbbr(draft.weekday);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        if (today) 'Hoje',
        AdCopyBank.weekdayName(draft.weekday),
        'dia ${draft.date.day}',
        if (draft.closed) 'fechado',
        if (draft.published) 'publicado',
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: Center(
                        child: AdCanvas(
                          draft: draft,
                          brand: brand,
                          borderRadius: 7,
                        ),
                      ),
                    ),
                  ),
                  if (draft.published)
                    const Positioned(
                      top: -3,
                      right: -3,
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: Color(0xFF1E9B4B),
                        child: Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${today ? 'Hoje' : abbr}\n${draft.date.day}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: today ? scheme.primary : scheme.onSurfaceVariant,
                    fontWeight: today || selected
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 15),
        const SizedBox(width: 4),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}
