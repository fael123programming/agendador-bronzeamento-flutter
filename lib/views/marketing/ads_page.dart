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

enum _AdsSection {
  week('Semana'),
  catalog('Catálogo livre');

  const _AdsSection(this.label);
  final String label;
}

/// Anúncios: a arte de hoje pronta para postar, os dias da semana e o catálogo livre.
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

  _AdsSection _section = _AdsSection.week;

  /// Dia da semana escolhido na faixa. Nulo mostra o de hoje.
  int? _picked;

  /// Arte escolhida no Catálogo Livre. Nulo mostra a mais recente.
  int? _pickedCustomId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_ads.days.isEmpty) _ads.init();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  Future<void> _openEditorFor(DayAdDraft draft) => openPage(
    context,
    draft.isCustom
        ? AdEditorPage(customId: draft.customId)
        : AdEditorPage(initialWeekday: draft.weekday),
  );

  Future<void> _openNewCatalogPicker() async {
    final chosen = await openPage<CatalogTheme>(
      context,
      const _NewCatalogArtPage(),
    );
    if (chosen == null || !mounted) return;
    final created = await _ads.createCatalogAd(chosen);
    if (!mounted) return;
    setState(() {
      _section = _AdsSection.catalog;
      _pickedCustomId = created.customId;
    });
    if (created.customId != null) {
      await openPage(context, AdEditorPage(customId: created.customId));
    }
  }

  Future<void> _duplicateToCatalog(DayAdDraft draft) async {
    final created = await _ads.duplicateToCatalog(draft);
    if (!mounted) return;
    setState(() {
      _section = _AdsSection.catalog;
      _pickedCustomId = created.customId;
    });
    message(context, 'Cópia salva no seu Catálogo livre!');
  }

  Future<void> _deleteCatalogArt(DayAdDraft draft) async {
    final accepted = await confirm(
      context,
      'Excluir esta arte extra?',
      'A arte “${draft.customTitle}” será removida do seu catálogo livre.',
      'Excluir',
      destructive: true,
    );
    if (!accepted) return;
    await _ads.deleteCatalogAd(draft);
    if (!mounted) return;
    setState(() => _pickedCustomId = _ads.customAds.firstOrNull?.customId);
    message(context, 'Arte removida do catálogo.');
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
      await exportAdFromBoundary(
        context,
        boundaryKey: _boundaryKey,
        draft: draft,
        target: target,
      );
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
    final width = switch (draft.format) {
      AdFormat.story => 240.0,
      AdFormat.portrait => 272.0,
      AdFormat.square => 300.0,
    };
    return Center(
      child: Semantics(
        button: true,
        label: 'Toque na arte para editar',
        child: GestureDetector(
          onTap: () => _openEditorFor(draft),
          child: Container(
            width: width,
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
            // A arte capturada tem sempre 360 px de largura lógica (3× = 1080 px).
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
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, DayAdDraft draft, BrandProfile brand) =>
      Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            draft.customCaption.trim().isEmpty
                ? 'Legenda'
                : 'Legenda personalizada',
          ),
          subtitle: const Text('Copiada automaticamente ao exportar'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Editar legenda',
                onPressed: () => openCaptionForm(context, draft),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Copiar legenda',
                onPressed: () => _copyCaption(draft),
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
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

  Widget _dayView(BuildContext context, DayAdDraft draft, BrandProfile brand) {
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
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 42)),
              onPressed: () => _openEditorFor(draft),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar arte'),
            ),
            ActionChip(
              avatar: const Icon(Icons.auto_awesome_outlined, size: 17),
              label: const Text('Nova frase'),
              onPressed: () => cycleAdPhrase(context, draft),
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

  Widget _catalogView(
    BuildContext context,
    List<DayAdDraft> items,
    DayAdDraft? active,
    BrandProfile brand,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (items.isEmpty || active == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Seu catálogo livre de artes',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Crie posts extras de horários, promoções, antes e depois, dicas de cuidados ou depoimentos sem alterar as artes da semana.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _openNewCatalogPicker,
                icon: const Icon(Icons.add),
                label: const Text('Nova arte'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                return InkWell(
                  onTap: _openNewCatalogPicker,
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 68,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer.withValues(
                                alpha: 0.55,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              size: 28,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Nova arte',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final d = items[index - 1];
              final selected = d.customId == active.customId;
              return InkWell(
                onTap: () => setState(() => _pickedCustomId = d.customId),
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 68,
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: selected
                                ? scheme.primary
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: AspectRatio(
                            aspectRatio: 9 / 16,
                            child: AdCanvas(
                              draft: d,
                              brand: brand,
                              borderRadius: 8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d.customTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Text(
          active.customTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 42)),
              onPressed: () => _openEditorFor(active),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar arte'),
            ),
            ActionChip(
              avatar: const Icon(Icons.auto_awesome_outlined, size: 17),
              label: const Text('Nova frase'),
              onPressed: () => cycleAdPhrase(context, active),
            ),
            IconButton.outlined(
              tooltip: 'Duplicar arte',
              onPressed: () => _duplicateToCatalog(active),
              icon: const Icon(Icons.copy_all_outlined, size: 19),
            ),
            IconButton.outlined(
              tooltip: 'Excluir arte',
              onPressed: () => _deleteCatalogArt(active),
              icon: Icon(
                Icons.delete_outline,
                size: 19,
                color: scheme.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _preview(active, brand),
        const SizedBox(height: 18),
        _caption(context, active, brand),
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
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      for (final (i, item) in const [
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
                        (
                          'TikTok',
                          Icons.tiktok_rounded,
                          Color(0xFF111111),
                          SocialTarget.tiktok,
                        ),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _ExportButton(
                            label: item.$1,
                            icon: item.$2,
                            color: item.$3,
                            onPressed: send(item.$4),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: send(SocialTarget.saveGallery),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Salvar na galeria'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Tooltip(
                          message: 'Compartilhar em outros apps',
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: send(SocialTarget.system),
                            icon: const Icon(Icons.share_outlined, size: 18),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Outros apps'),
                            ),
                          ),
                        ),
                      ),
                    ],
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
    final customList = _ads.customAds.toList();
    final brand = _ads.brand.value;
    final weekday = _picked ?? _today.weekday;
    final weekDraft = days.firstWhereOrNull((d) => d.weekday == weekday);
    final catalogDraft =
        customList.firstWhereOrNull((d) => d.customId == _pickedCustomId) ??
        customList.firstOrNull;
    final activeDraft = _section == _AdsSection.week ? weekDraft : catalogDraft;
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
                value: () => openBrandForm(context),
                child: const Text('Dados da marca'),
              ),
              if (activeDraft != null && !activeDraft.isCustom)
                PopupMenuItem(
                  value: () => _duplicateToCatalog(activeDraft),
                  child: const Text('Salvar cópia no catálogo livre'),
                ),
              if (_section == _AdsSection.week)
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
      body: weekDraft == null && _section == _AdsSection.week
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              absorbing: _exporting,
              child: Content(
                width: 560,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<_AdsSection>(
                        showSelectedIcon: false,
                        expandedInsets: EdgeInsets.zero,
                        segments: [
                          ButtonSegment(
                            value: _AdsSection.week,
                            label: Text(
                              _AdsSection.week.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: _AdsSection.catalog,
                            label: Text(
                              customList.isEmpty
                                  ? _AdsSection.catalog.label
                                  : '${_AdsSection.catalog.label} (${customList.length})',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_section},
                        onSelectionChanged: (s) =>
                            setState(() => _section = s.single),
                      ),
                      const SizedBox(height: 10),
                      if (_section == _AdsSection.week && weekDraft != null) ...[
                        _weekBar(
                          context,
                          _ads.weekStart.value,
                          weekDraft.date == _today,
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
                        _dayView(context, weekDraft, brand),
                      ] else
                        _catalogView(context, customList, catalogDraft, brand),
                    ],
                  ),
                ),
              ),
            ),
      bottomNavigationBar: activeDraft == null
          ? null
          : _exportBar(context, activeDraft),
    );
  });
}

/// Tela cheia e limpa para escolher o objetivo de uma nova arte do Catálogo livre.
class _NewCatalogArtPage extends StatelessWidget {
  const _NewCatalogArtPage();

  static (IconData, String) _meta(CatalogTheme theme) => switch (theme) {
    CatalogTheme.schedule => (
      Icons.schedule_rounded,
      'Divulgue os horários livres e vagas do dia.',
    ),
    CatalogTheme.packages => (
      Icons.loyalty_outlined,
      'Apresente pacotes, combos e valores promocionais.',
    ),
    CatalogTheme.result => (
      Icons.auto_awesome_mosaic_outlined,
      'Mostre fotos de marquinha ou comparativo Antes & Depois.',
    ),
    CatalogTheme.preCare => (
      Icons.spa_outlined,
      'Oriente a cliente sobre como se preparar antes da sessão.',
    ),
    CatalogTheme.postCare => (
      Icons.water_drop_outlined,
      'Dicas para hidratar e manter a cor dourada por mais tempo.',
    ),
    CatalogTheme.testimonial => (
      Icons.star_outline_rounded,
      'Destaque elogios e avaliações 5 estrelas de clientes.',
    ),
    CatalogTheme.editorial => (
      Icons.workspace_premium_outlined,
      'Comunicado elegante estilo capa de revista.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Nova arte do catálogo')),
      body: Content(
        width: 560,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (final item in CatalogTheme.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Builder(
                  builder: (_) {
                    final (icon, subtitle) = _meta(item);
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          child: Icon(icon, color: scheme.onPrimaryContainer),
                        ),
                        title: Text(item.label),
                        subtitle: Text(subtitle),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => closePage(context, item),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final needsBorder = isDark && color.computeLuminance() < 0.05;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        minimumSize: const Size(0, 48),
        side: needsBorder
            ? BorderSide(color: Colors.white.withValues(alpha: 0.24))
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
