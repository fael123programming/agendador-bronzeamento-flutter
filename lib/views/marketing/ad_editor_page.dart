import 'dart:io';
import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_exporter.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

/// Seleciona imagem direto da galeria ou câmera (sem modal intermediária) e
/// grava uma cópia otimizada em `<appDocs>/ad_photos/`.
Future<String?> _pickAndSaveManagedImage(
  BuildContext context,
  ImageSource source, {
  required String prefix,
  int maxWidth = 1600,
  int maxHeight = 1920,
}) async {
  try {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxWidth.toDouble(),
      maxHeight: maxHeight.toDouble(),
      imageQuality: 88,
    );
    if (picked == null) return null;
    final photosDir = await Get.find<AdController>().photosDirectory();
    final ext = p.extension(picked.path).isEmpty
        ? '.jpg'
        : p.extension(picked.path);
    final target = File(
      p.join(
        photosDir.path,
        '${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext',
      ),
    );
    await File(picked.path).copy(target.path);
    return target.path;
  } catch (_) {
    if (context.mounted) {
      message(context, 'Não foi possível carregar a imagem. Tente novamente.');
    }
    return null;
  }
}

/// Abre a tela cheia de Dados da marca.
Future<void> openBrandForm(BuildContext context) async {
  final controller = Get.find<AdController>();
  final saved = await openPage<BrandProfile>(
    context,
    _BrandForm(initial: controller.brand.value),
  );
  if (saved != null) {
    await controller.saveBrand(saved);
    if (context.mounted) message(context, 'Dados da marca atualizados.');
  }
}

/// Abre a tela cheia de edição da legenda diretamente (em 1 toque).
Future<void> openCaptionForm(BuildContext context, DayAdDraft draft) async {
  final ads = Get.find<AdController>();
  final latest =
      ads.findDraft(weekday: draft.isCustom ? null : draft.weekday, customId: draft.customId) ??
      draft;
  final saved = await openPage<String>(
    context,
    _CaptionForm(draft: latest, brand: ads.brand.value),
  );
  if (saved == null) return;
  final current =
      ads.findDraft(weekday: draft.isCustom ? null : draft.weekday, customId: draft.customId) ??
      latest;
  await ads.updateDraft(current.copyWith(customCaption: saved));
  if (context.mounted) {
    message(
      context,
      saved.isEmpty
          ? 'Legenda automática restaurada.'
          : 'Legenda personalizada salva.',
    );
  }
}

/// Sorteia a próxima frase sugerida (pedindo confirmação apenas se houver texto digitado).
Future<void> cycleAdPhrase(BuildContext context, DayAdDraft draft) async {
  if (await _mayReplaceText(context, draft)) {
    await Get.find<AdController>().cycleCopy(draft);
  }
}

/// Exporta ou salva a arte capturada de [boundaryKey] em PNG 1080px.
Future<void> exportAdFromBoundary(
  BuildContext context, {
  required GlobalKey boundaryKey,
  required DayAdDraft draft,
  required SocialTarget target,
}) async {
  final ads = Get.find<AdController>();
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final png = await AdExporter.capturePng(boundaryKey, format: draft.format);
  final file = await AdExporter.writeTempPng(png, draft: draft);
  final caption = AdCopyBank.buildCaption(draft, ads.brand.value);
  var captionCopied = false;
  if (target == SocialTarget.instagramStory ||
      target == SocialTarget.facebookStory ||
      target == SocialTarget.tiktok) {
    try {
      await Clipboard.setData(ClipboardData(text: caption));
      captionCopied = true;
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
  if (target == SocialTarget.saveGallery) {
    if (context.mounted) {
      message(
        context,
        outcome == ExportOutcome.savedToGallery
            ? 'Arte salva na galeria em alta resolução!'
            : 'Imagem pronta para salvar no aparelho.',
      );
    }
    return;
  }
  await ads.markPublished(draft, published: true);
  if (!context.mounted) return;
  if (outcome == ExportOutcome.launchedDirect) {
    message(
      context,
      target == SocialTarget.whatsapp
          ? 'Arte enviada para o WhatsApp!'
          : captionCopied
          ? 'Abrindo ${target.label} (legenda copiada)!'
          : 'Abrindo ${target.label}!',
    );
  } else if (target != SocialTarget.system) {
    message(
      context,
      defaultTargetPlatform == TargetPlatform.android
          ? '${target.label} não encontrado — aberto o compartilhamento do aparelho.'
          : 'Aberto o compartilhamento do aparelho para ${target.label}.',
    );
  }
}

/// Troca a arte do dia pelo aviso de que não haverá atendimento, ou de volta.
/// Ao fechar, avisa quais artes por publicar ainda podem convidar para o dia.
Future<void> setDayClosed(
  BuildContext context,
  DayAdDraft draft, {
  required bool closed,
}) async {
  if (!await _mayReplaceText(context, draft)) return;
  final ads = Get.find<AdController>();
  await ads.setClosed(draft, closed: closed);
  if (!closed) return;
  final arts = await ads.artsMentioning(draft.date);
  if (arts.isEmpty || !context.mounted) return;
  final names = arts
      .map((d) => AdCopyBank.weekdayName(d.weekday).toLowerCase())
      .join(' e ');
  message(
    context,
    arts.length == 1
        ? 'Confira a arte de $names: ela pode convidar para este dia.'
        : 'Confira as artes de $names: elas podem convidar para este dia.',
  );
}

/// Pede confirmação antes de uma frase pronta apagar um texto digitado.
Future<bool> _mayReplaceText(BuildContext context, DayAdDraft draft) async =>
    !AdCopyBank.hasCustomText(draft) ||
    await confirm(
      context,
      'Trocar o texto digitado?',
      'A frase pronta vai substituir todos os textos desta arte, inclusive os que você digitou.',
      'Trocar',
    );

enum _Part {
  text('Texto'),
  style('Estilo'),
  photo('Foto');

  const _Part(this.label);
  final String label;
}

/// Edição rápida e visual da arte (semanal ou do catálogo livre).
/// A prévia fica sempre visível no topo enquanto os controles rolam abaixo.
class AdEditorPage extends StatefulWidget {
  const AdEditorPage({
    super.key,
    this.initialWeekday,
    this.customId,
  }) : assert(
         initialWeekday != null || customId != null,
         'Informe initialWeekday ou customId.',
       );

  final int? initialWeekday;
  final int? customId;

  @override
  State<AdEditorPage> createState() => _AdEditorPageState();
}

class _LivePhotoTransform {
  const _LivePhotoTransform({
    required this.storageKey,
    required this.secondPhoto,
    required this.zoom,
    required this.alignX,
    required this.alignY,
  });

  final String storageKey;
  final bool secondPhoto;
  final double zoom;
  final double alignX;
  final double alignY;

  DayAdDraft applyTo(DayAdDraft draft) {
    if (draft.storageKey != storageKey) return draft;
    return secondPhoto
        ? draft.copyWith(
            secondPhotoZoom: zoom,
            secondPhotoAlignX: alignX,
            secondPhotoAlignY: alignY,
          )
        : draft.copyWith(
            photoZoom: zoom,
            photoAlignX: alignX,
            photoAlignY: alignY,
          );
  }
}

class _AdEditorPageState extends State<AdEditorPage> {
  final _boundaryKey = GlobalKey();
  _Part _part = _Part.text;
  bool _editingSecondPhoto = false;
  bool _weatherOpen = false;
  int _weatherForceKey = 0;
  bool _fineTuningOpen = false;
  bool _exporting = false;
  _LivePhotoTransform? _livePhoto;

  AdController get _ads => Get.find<AdController>();

  DayAdDraft? _findDraft() => _ads.findDraft(
    weekday: widget.initialWeekday,
    customId: widget.customId,
  );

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

  Future<void> _pickUserPhoto(
    DayAdDraft draft,
    ImageSource source, {
    bool second = false,
  }) async {
    final path = await _pickAndSaveManagedImage(
      context,
      source,
      prefix: 'photo_${draft.storageKey}_${second ? "2" : "1"}',
    );
    if (path == null) return;
    if (!mounted) {
      try {
        final orphan = File(path);
        if (await orphan.exists()) await orphan.delete();
      } catch (_) {}
      return;
    }
    final latest = _findDraft() ?? draft;
    final nextStyle = second
        ? AdStyle.polaroid
        : (latest.style.usesPhoto ? latest.style : AdStyle.photoDay);
    await _ads.updateDraft(
      second
          ? latest.copyWith(
              style: nextStyle,
              secondPhotoPath: path,
              secondPhotoZoom: 1.0,
              secondPhotoAlignX: 0.0,
              secondPhotoAlignY: 0.0,
            )
          : latest.copyWith(
              style: nextStyle,
              photoPath: path,
              photoZoom: 1.0,
              photoAlignX: 0.0,
              photoAlignY: 0.0,
            ),
    );
    if (mounted) {
      setState(() {
        _editingSecondPhoto = second;
        _livePhoto = null;
      });
    }
  }

  Future<void> _applyCuratedPhoto(
    DayAdDraft draft,
    CuratedPhoto item, {
    bool second = false,
  }) async {
    setState(() => _livePhoto = null);
    final nextStyle = second
        ? AdStyle.polaroid
        : (draft.style.usesPhoto ? draft.style : AdStyle.photoDay);
    await _ads.updateDraft(
      second
          ? draft.copyWith(
              style: nextStyle,
              secondPhotoPath: item.ref,
              secondPhotoZoom: 1.0,
              secondPhotoAlignX: 0.0,
              secondPhotoAlignY: 0.0,
            )
          : draft.copyWith(
              style: nextStyle,
              photoPath: item.ref,
              photoZoom: 1.0,
              photoAlignX: 0.0,
              photoAlignY: 0.0,
            ),
    );
  }

  Future<void> _toggleBeforeAfter(DayAdDraft draft, bool enabled) async {
    setState(() => _livePhoto = null);
    if (enabled) {
      final fallbackSecond = CuratedPhoto.gallery
          .firstWhere(
            (p) => p.ref != draft.photoPath,
            orElse: () => CuratedPhoto.gallery.first,
          )
          .ref;
      setState(() => _editingSecondPhoto = true);
      await _ads.updateDraft(
        draft.copyWith(
          style: AdStyle.polaroid,
          secondPhotoPath:
              (draft.secondPhotoPath != null &&
                  draft.secondPhotoPath!.trim().isNotEmpty)
              ? draft.secondPhotoPath
              : fallbackSecond,
          secondPhotoZoom: 1.0,
          secondPhotoAlignX: 0.0,
          secondPhotoAlignY: 0.0,
        ),
      );
    } else {
      setState(() => _editingSecondPhoto = false);
      await _ads.updateDraft(draft.copyWith(clearSecondPhoto: true));
    }
  }

  void _handlePhotoTransform(
    DayAdDraft base, {
    required bool secondPhoto,
    required double zoom,
    required double alignX,
    required double alignY,
    required bool commit,
  }) {
    final latest = _findDraft() ?? base;
    final override = _LivePhotoTransform(
      storageKey: latest.storageKey,
      secondPhoto: secondPhoto,
      zoom: zoom,
      alignX: alignX,
      alignY: alignY,
    );
    setState(() {
      _editingSecondPhoto = secondPhoto;
      _livePhoto = commit ? null : override;
    });
    if (commit) {
      _ads.updateDraft(override.applyTo(latest));
    }
  }

  Future<void> _editTexts(
    DayAdDraft draft, {
    bool focusExtras = false,
  }) async {
    final updated = await openPage<DayAdDraft>(
      context,
      _AdTextsForm(draft: draft, focusExtras: focusExtras),
    );
    if (updated != null) {
      final latest = _findDraft() ?? draft;
      await _ads.updateDraft(
        latest.copyWith(
          kicker: updated.kicker,
          headline: updated.headline,
          subheadline: updated.subheadline,
          highlight: updated.highlight,
          priceTag: updated.priceTag,
          infoItems: updated.infoItems,
          customTitle: updated.customTitle,
          beforeLabel: updated.beforeLabel,
          afterLabel: updated.afterLabel,
        ),
      );
    }
  }

  void _handleCanvasTap(DayAdDraft draft, AdCanvasTapTarget target) {
    switch (target) {
      case AdCanvasTapTarget.texts:
        _editTexts(draft);
      case AdCanvasTapTarget.extras:
        _editTexts(draft, focusExtras: true);
      case AdCanvasTapTarget.brand:
        openBrandForm(context);
      case AdCanvasTapTarget.weather:
        setState(() {
          _part = _Part.style;
          if (!_weatherOpen) {
            _weatherOpen = true;
            _weatherForceKey++;
          }
        });
      case AdCanvasTapTarget.photo:
        setState(() {
          _part = _Part.photo;
          _editingSecondPhoto = false;
        });
      case AdCanvasTapTarget.secondPhoto:
        setState(() {
          _part = _Part.photo;
          _editingSecondPhoto = true;
        });
    }
  }

  List<Widget> _textTab(DayAdDraft draft) {
    final scheme = Theme.of(context).colorScheme;
    final hasCustomCaption = draft.customCaption.trim().isNotEmpty;
    return [
      Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
              onPressed: () => cycleAdPhrase(context, draft),
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('Nova frase'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 50)),
              onPressed: () => _editTexts(draft),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar textos'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46)),
        onPressed: () => openCaptionForm(context, draft),
        icon: Icon(
          hasCustomCaption
              ? Icons.check_circle_outline_rounded
              : Icons.notes_rounded,
          size: 18,
          color: hasCustomCaption ? scheme.primary : null,
        ),
        label: Text(
          hasCustomCaption
              ? 'Legenda personalizada (editar)'
              : 'Editar legenda do post',
        ),
      ),
      if (!draft.isCustom) ...[
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Não haverá atendimento neste dia'),
          subtitle: const Text('Troca a arte por um aviso de fechado.'),
          value: draft.closed,
          onChanged: (value) => setDayClosed(context, draft, closed: value),
        ),
      ],
    ];
  }

  String _fineTuningSummary(DayAdDraft draft) {
    final parts = <String>[
      if (draft.palette != AdPalette.auto) draft.palette.label,
      if (draft.fontPair != AdFontPair.auto) draft.fontPair.label,
      if (draft.textPosition != AdTextPosition.auto)
        'Texto: ${draft.textPosition.label.toLowerCase()}',
    ];
    return parts.isEmpty ? 'Padrão automático do modelo' : parts.join(' • ');
  }

  List<Widget> _styleTab(DayAdDraft draft, BrandProfile brand) {
    final theme = Theme.of(context);
    return [
      SegmentedButton<AdFormat>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          for (final format in AdFormat.values)
            ButtonSegment(
              value: format,
              label: Text(
                format.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        selected: {draft.format},
        onSelectionChanged: (choice) =>
            _ads.updateDraft(draft.copyWith(format: choice.single)),
      ),
      const SizedBox(height: 14),
      Text('Modelo', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      _StylePicker(
        styles: AdStyle.values,
        draft: draft,
        brand: brand,
        onSelected: (style) => _ads.updateDraft(
          draft.copyWith(
            style: style,
            showExtraServices: style == AdStyle.blackGold
                ? (draft.showExtraServices || brand.showExtraServices)
                : draft.showExtraServices,
          ),
        ),
      ),
      const SizedBox(height: 14),
      Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: ValueKey('clima_$_weatherForceKey'),
          initiallyExpanded: _weatherOpen,
          onExpansionChanged: (open) => _weatherOpen = open,
          leading: Icon(weatherMoodIcon(draft.weather)),
          title: const Text('Clima'),
          subtitle: Text(
            draft.closed
                ? 'Oculto em dia fechado'
                : !draft.showWeather
                ? 'Selo oculto nesta arte'
                : draft.weather.label,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            if (!draft.closed)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mostrar selo de clima na arte'),
                value: draft.showWeather,
                onChanged: (v) =>
                    _ads.updateDraft(draft.copyWith(showWeather: v)),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mood in WeatherMood.values)
                  ChoiceChip(
                    avatar: Icon(weatherMoodIcon(mood), size: 16),
                    label: Text(mood.label),
                    selected: draft.weather == mood,
                    onSelected: (_) =>
                        draft.weatherChosen && draft.weather == mood
                        ? _ads.releaseWeather(draft)
                        : _ads.chooseWeather(draft, mood),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              draft.closed
                  ? 'Este dia está marcado como fechado: o clima não aparece na arte.'
                  : draft.weatherChosen
                  ? 'Escolhido por você: a previsão não muda este dia. Toque de novo no clima marcado para voltar à previsão.'
                  : 'Toque num clima para fixá-lo nesta arte.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          initiallyExpanded: _fineTuningOpen,
          onExpansionChanged: (open) => _fineTuningOpen = open,
          leading: const Icon(Icons.tune_rounded),
          title: const Text('Cores, letras e selos'),
          subtitle: Text(_fineTuningSummary(draft)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Paleta de cores', style: theme.textTheme.titleSmall),
            ),
            const SizedBox(height: 8),
            _PalettePicker(
              selected: draft.palette,
              onSelected: (p) => _ads.updateDraft(draft.copyWith(palette: p)),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Tipografia', style: theme.textTheme.titleSmall),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pair in AdFontPair.values)
                    ChoiceChip(
                      label: Text(pair.label),
                      selected: draft.fontPair == pair,
                      onSelected: (_) =>
                          _ads.updateDraft(draft.copyWith(fontPair: pair)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Posição do texto',
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pos in AdTextPosition.values)
                    ChoiceChip(
                      label: Text(pos.label),
                      selected: draft.textPosition == pos,
                      onSelected: (_) =>
                          _ads.updateDraft(draft.copyWith(textPosition: pos)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Mostrar na arte',
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Logo da marca'),
                    selected: draft.showLogo,
                    onSelected: (v) =>
                        _ads.updateDraft(draft.copyWith(showLogo: v)),
                  ),
                  FilterChip(
                    label: const Text('Contatos'),
                    selected: draft.showContacts,
                    onSelected: (v) =>
                        _ads.updateDraft(draft.copyWith(showContacts: v)),
                  ),
                  FilterChip(
                    label: const Text('Lista de serviços'),
                    selected: draft.showExtraServices,
                    onSelected: (v) =>
                        _ads.updateDraft(draft.copyWith(showExtraServices: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => openBrandForm(context),
                icon: const Icon(Icons.storefront_outlined, size: 18),
                label: const Text('Dados e logo da marca'),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _photoTab(DayAdDraft draft) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasSecond =
        draft.secondPhotoPath != null &&
        draft.secondPhotoPath!.trim().isNotEmpty;
    final activeSecond = _editingSecondPhoto && hasSecond;
    final activePath = activeSecond ? draft.secondPhotoPath : draft.photoPath;
    final activeZoom = activeSecond ? draft.secondPhotoZoom : draft.photoZoom;
    final activeX = activeSecond ? draft.secondPhotoAlignX : draft.photoAlignX;
    final activeY = activeSecond ? draft.secondPhotoAlignY : draft.photoAlignY;
    final hasTransform =
        activeZoom != 1.0 || activeX != 0.0 || activeY != 0.0;

    return [
      if (hasSecond) ...[
        SegmentedButton<bool>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            ButtonSegment(
              value: false,
              label: Text(
                '1ª Foto (${draft.beforeLabel})',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment(
              value: true,
              label: Text(
                '2ª Foto (${draft.afterLabel})',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: {activeSecond},
          onSelectionChanged: (s) =>
              setState(() => _editingSecondPhoto = s.single),
        ),
        const SizedBox(height: 10),
      ],
      Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => _pickUserPhoto(
                draft,
                ImageSource.gallery,
                second: activeSecond,
              ),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Galeria'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => _pickUserPhoto(
                draft,
                ImageSource.camera,
                second: activeSecond,
              ),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Câmera'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            avatar: const Icon(Icons.compare_rounded, size: 17),
            label: const Text('Antes & Depois (2 fotos)'),
            selected: hasSecond,
            onSelected: (v) => _toggleBeforeAfter(draft, v),
          ),
          if (hasTransform)
            ActionChip(
              avatar: const Icon(Icons.center_focus_strong_outlined, size: 17),
              label: const Text('Centralizar'),
              onPressed: () {
                setState(() => _livePhoto = null);
                _ads.updateDraft(
                  activeSecond
                      ? draft.copyWith(
                          secondPhotoZoom: 1.0,
                          secondPhotoAlignX: 0.0,
                          secondPhotoAlignY: 0.0,
                        )
                      : draft.copyWith(
                          photoZoom: 1.0,
                          photoAlignX: 0.0,
                          photoAlignY: 0.0,
                        ),
                );
              },
            ),
          if (draft.style.usesPhoto && activePath != null && !activeSecond)
            ActionChip(
              avatar: const Icon(Icons.restart_alt_rounded, size: 17),
              label: const Text('Foto padrão'),
              onPressed: () {
                setState(() => _livePhoto = null);
                _ads.updateDraft(draft.copyWith(clearPhoto: true));
              },
            ),
        ],
      ),
      const SizedBox(height: 14),
      Text('Fotos prontas do estúdio', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in CuratedPhoto.gallery)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Builder(
                  builder: (_) {
                    final selected = activePath == item.ref;
                    return InkWell(
                      onTap: () => _applyCuratedPhoto(
                        draft,
                        item,
                        second: activeSecond,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 80,
                        child: Column(
                          children: [
                            Container(
                              height: 84,
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: selected
                                    ? scheme.primary
                                    : scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.asset(
                                  item.assetPath,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
          ],
        ),
      ),
      if (draft.style.usesPhoto) ...[
        const SizedBox(height: 12),
        _SliderRow(
          label: 'Iluminação solar dourada',
          valueText: '${(draft.photoWarmth * 100).round()}%',
          value: draft.photoWarmth,
          min: 0.0,
          max: 0.60,
          onChanged: (v) => _ads.updateDraft(draft.copyWith(photoWarmth: v)),
        ),
        if (draft.style == AdStyle.photoDay)
          _SliderRow(
            label: 'Contraste do fundo',
            valueText: '${(draft.photoOverlay * 100).round()}%',
            value: draft.photoOverlay,
            min: 0.10,
            max: 0.80,
            onChanged: (v) =>
                _ads.updateDraft(draft.copyWith(photoOverlay: v)),
          ),
      ],
    ];
  }

  Widget _previewHeader(
    BuildContext context,
    DayAdDraft displayDraft,
    BrandProfile brand, {
    required double maxHeight,
  }) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 260, maxHeight: maxHeight),
            child: AspectRatio(
              aspectRatio: displayDraft.format.aspectRatio,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _boundaryKey,
                    child: SizedBox(
                      width: 360,
                      child: AdCanvas(
                        draft: displayDraft,
                        brand: brand,
                        onTapTarget: (target) =>
                            _handleCanvasTap(displayDraft, target),
                        onPhotoTransform: ({
                          required secondPhoto,
                          required zoom,
                          required alignX,
                          required alignY,
                          required commit,
                        }) => _handlePhotoTransform(
                          displayDraft,
                          secondPhoto: secondPhoto,
                          zoom: zoom,
                          alignX: alignX,
                          alignY: alignY,
                          commit: commit,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          displayDraft.style.usesPhoto
              ? 'Toque nos elementos para editar • Arraste ou faça pinça na foto'
              : 'Toque direto nos elementos da arte para editar',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<_Part>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            for (final part in _Part.values)
              ButtonSegment(
                value: part,
                label: Text(
                  part.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          selected: {_part},
          onSelectionChanged: (choice) =>
              setState(() => _part = choice.single),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final draft = _findDraft();
    final brand = _ads.brand.value;
    if (draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar arte')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final displayDraft = _livePhoto?.applyTo(draft) ?? draft;
    final title = draft.isCustom
        ? draft.customTitle
        : 'Arte de ${AdCopyBank.weekdayAbbr(draft.weekday)}, ${Validator.formatDate(draft.date).substring(0, 5)}';
    final availHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final pinPreview =
        availHeight >= 520 && (availHeight / math.max(1.0, textScale)) >= 480;
    final tabChildren = switch (_part) {
      _Part.text => _textTab(displayDraft),
      _Part.style => _styleTab(displayDraft, brand),
      _Part.photo => _photoTab(displayDraft),
    };

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
        actions: [
          IconButton(
            tooltip: 'Salvar na galeria',
            onPressed: _exporting
                ? null
                : () => _export(displayDraft, SocialTarget.saveGallery),
            icon: const Icon(Icons.download_rounded),
          ),
          PopupMenuButton<SocialTarget>(
            tooltip: 'Publicar arte',
            enabled: !_exporting,
            icon: const Icon(Icons.ios_share_rounded),
            onSelected: (target) => _export(displayDraft, target),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: SocialTarget.instagramStory,
                child: Text('Enviar para Instagram'),
              ),
              PopupMenuItem(
                value: SocialTarget.whatsapp,
                child: Text('Enviar para WhatsApp'),
              ),
              PopupMenuItem(
                value: SocialTarget.facebookStory,
                child: Text('Enviar para Facebook'),
              ),
              PopupMenuItem(
                value: SocialTarget.tiktok,
                child: Text('Enviar para TikTok'),
              ),
              PopupMenuItem(
                value: SocialTarget.system,
                child: Text('Compartilhar em outros apps'),
              ),
            ],
          ),
        ],
        bottom: !_exporting
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              ),
      ),
      body: AbsorbPointer(
        absorbing: _exporting,
        child: Content(
          width: 560,
          child: pinPreview
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: _previewHeader(
                        context,
                        displayDraft,
                        brand,
                        maxHeight: (availHeight * 0.34).clamp(155.0, 240.0),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey('editor_controls_scroll_${_part.name}'),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: tabChildren,
                        ),
                      ),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  key: const ValueKey('editor_full_scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _previewHeader(
                        context,
                        displayDraft,
                        brand,
                        maxHeight: 200,
                      ),
                      const SizedBox(height: 14),
                      ...tabChildren,
                    ],
                  ),
                ),
        ),
      ),
      bottomNavigationBar: BottomAction(
        child: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Pronto'),
        ),
      ),
    );
  });
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
            const SizedBox(width: 8),
            Text(
              valueText,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _PalettePicker extends StatelessWidget {
  const _PalettePicker({
    required this.selected,
    required this.onSelected,
  });

  final AdPalette selected;
  final ValueChanged<AdPalette> onSelected;

  static (Color, Color) _swatch(AdPalette p) => switch (p) {
    AdPalette.auto => (const Color(0xFFE5BA63), const Color(0xFF4A1D0B)),
    AdPalette.champagne => (const Color(0xFFFCF3EA), const Color(0xFFC6933A)),
    AdPalette.blackGold => (const Color(0xFF120E0B), const Color(0xFFE7C06D)),
    AdPalette.terracotta => (const Color(0xFF9C4620), const Color(0xFFF6D286)),
    AdPalette.cacao => (const Color(0xFF2E170C), const Color(0xFFE2B467)),
    AdPalette.roseGold => (const Color(0xFFF6E4DD), const Color(0xFFA85D4E)),
    AdPalette.resortBlue => (const Color(0xFF0E495B), const Color(0xFFF0C975)),
  };

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final p in AdPalette.values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Builder(
              builder: (_) {
                final (c1, c2) = _swatch(p);
                return ChoiceChip(
                  avatar: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [c1, c2],
                      ),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  label: Text(p.label),
                  selected: selected == p,
                  onSelected: (_) => onSelected(p),
                );
              },
            ),
          ),
      ],
    ),
  );
}

/// Miniaturas da arte do dia em cada estilo, lado a lado.
class _StylePicker extends StatefulWidget {
  const _StylePicker({
    required this.styles,
    required this.draft,
    required this.brand,
    required this.onSelected,
  });
  final List<AdStyle> styles;
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdStyle> onSelected;

  @override
  State<_StylePicker> createState() => _StylePickerState();
}

class _StylePickerState extends State<_StylePicker> {
  static const _width = 92.0, _gap = 8.0;

  late final _scroll = ScrollController(
    initialScrollOffset: math.max(
      0,
      (widget.styles.indexOf(widget.draft.style) - 0.5) * (_width + _gap),
    ),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final style in widget.styles)
            Padding(
              padding: const EdgeInsets.only(right: _gap),
              child: Semantics(
                button: true,
                selected: widget.draft.style == style,
                label: '${style.label}: ${style.description}',
                excludeSemantics: true,
                onTap: () => widget.onSelected(style),
                child: InkWell(
                  onTap: () => widget.onSelected(style),
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: _width,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: widget.draft.style == style
                                ? scheme.primary
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: AdCanvas(
                            draft: widget.draft.copyWith(style: style),
                            brand: widget.brand,
                            borderRadius: 10,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          style.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: widget.draft.style == style
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdTextsForm extends StatefulWidget {
  const _AdTextsForm({
    required this.draft,
    this.focusExtras = false,
  });
  final DayAdDraft draft;
  final bool focusExtras;

  @override
  State<_AdTextsForm> createState() => _AdTextsFormState();
}

class _AdTextsFormState extends State<_AdTextsForm> {
  final form = GlobalKey<FormState>();
  late final titleCtrl = TextEditingController(text: widget.draft.customTitle);
  late final kicker = TextEditingController(text: widget.draft.kicker);
  late final headline = TextEditingController(text: widget.draft.headline);
  late final subheadline = TextEditingController(
    text: widget.draft.subheadline,
  );
  late final highlight = TextEditingController(text: widget.draft.highlight);
  late final priceTag = TextEditingController(text: widget.draft.priceTag);
  late final infoItems = TextEditingController(text: widget.draft.infoItems);
  late final beforeLabel = TextEditingController(
    text: widget.draft.beforeLabel,
  );
  late final afterLabel = TextEditingController(text: widget.draft.afterLabel);

  bool get _changed =>
      titleCtrl.text != widget.draft.customTitle ||
      kicker.text != widget.draft.kicker ||
      headline.text != widget.draft.headline ||
      subheadline.text != widget.draft.subheadline ||
      highlight.text != widget.draft.highlight ||
      priceTag.text != widget.draft.priceTag ||
      infoItems.text != widget.draft.infoItems ||
      beforeLabel.text != widget.draft.beforeLabel ||
      afterLabel.text != widget.draft.afterLabel;

  @override
  void dispose() {
    titleCtrl.dispose();
    kicker.dispose();
    headline.dispose();
    subheadline.dispose();
    highlight.dispose();
    priceTag.dispose();
    infoItems.dispose();
    beforeLabel.dispose();
    afterLabel.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!validateForm(form)) return;
    closePage(
      context,
      widget.draft.copyWith(
        customTitle: titleCtrl.text.trim(),
        kicker: kicker.text.trim(),
        headline: headline.text.trim(),
        subheadline: subheadline.text.trim(),
        highlight: highlight.text.trim(),
        priceTag: priceTag.text.trim(),
        infoItems: infoItems.text.trim(),
        beforeLabel: beforeLabel.text.trim().isEmpty
            ? 'ANTES'
            : beforeLabel.text.trim(),
        afterLabel: afterLabel.text.trim().isEmpty
            ? 'RESULTADO'
            : afterLabel.text.trim(),
      ),
    );
  }

  (String, String)? _infoFieldMeta(AdStyle style) => switch (style) {
    AdStyle.schedule => (
      'Horários disponíveis (um por linha)',
      'Ex.:\n08:00\n09:30\n14:00',
    ),
    AdStyle.packages => (
      'Itens inclusos no pacote (um por linha)',
      'Ex.:\nMontagem de fita\nHidratação pós-sol',
    ),
    AdStyle.careGuide => (
      'Dicas / passos do guia (um por linha)',
      'Ex.:\nEsfolie 24h antes\nVenha sem cremes',
    ),
    AdStyle.testimonial => (
      'Assinatura / nome da cliente',
      'Ex.: Mariana S. • Cliente VIP',
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final infoMeta = _infoFieldMeta(widget.draft.style);
    final hasDualPhotos =
        widget.draft.secondPhotoPath != null &&
        widget.draft.secondPhotoPath!.trim().isNotEmpty;

    return FormPage(
      form: form,
      title: 'Textos da arte',
      changed: () => _changed,
      onChanged: () => setState(() {}),
      action: 'Salvar textos',
      onAction: _confirm,
      children: [
        TextFormField(
          controller: kicker,
          textCapitalization: TextCapitalization.characters,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Etiqueta superior',
            hintText: 'Ex.: ATENDIMENTO AMANHÃ',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: headline,
          textCapitalization: TextCapitalization.sentences,
          minLines: 2,
          maxLines: 4,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Frase principal',
            alignLabelWithHint: true,
            counterText: '',
          ),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Informe a frase principal.' : null,
        ),
        TextFormField(
          controller: subheadline,
          textCapitalization: TextCapitalization.sentences,
          minLines: 3,
          maxLines: 6,
          maxLength: 140,
          decoration: const InputDecoration(
            labelText: 'Texto complementar (opcional)',
            alignLabelWithHint: true,
            counterText: '',
          ),
        ),
        TextFormField(
          controller: highlight,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 50,
          decoration: const InputDecoration(
            labelText: 'Faixa de destaque',
            hintText: 'Ex.: Últimas 2 vagas • Agende já',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: priceTag,
          autofocus: widget.focusExtras && infoMeta == null,
          maxLength: 36,
          decoration: const InputDecoration(
            labelText: 'Etiqueta de valor ou promoção (opcional)',
            hintText: 'Ex.: R\$ 80,00 ou 4 sessões por R\$ 240',
            prefixIcon: Icon(Icons.sell_outlined),
            counterText: '',
          ),
        ),
        if (infoMeta != null)
          TextFormField(
            controller: infoItems,
            autofocus: widget.focusExtras,
            minLines: widget.draft.style == AdStyle.testimonial ? 1 : 3,
            maxLines: widget.draft.style == AdStyle.testimonial ? 2 : 6,
            maxLength: 220,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: infoMeta.$1,
              hintText: infoMeta.$2,
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
        if (hasDualPhotos)
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: beforeLabel,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Selo 1ª foto',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: afterLabel,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Selo 2ª foto',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
        if (widget.draft.isCustom)
          TextFormField(
            controller: titleCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Nome desta arte no seu catálogo',
              counterText: '',
            ),
          ),
      ],
    );
  }
}

class _CaptionForm extends StatefulWidget {
  const _CaptionForm({required this.draft, required this.brand});
  final DayAdDraft draft;
  final BrandProfile brand;

  @override
  State<_CaptionForm> createState() => _CaptionFormState();
}

class _CaptionFormState extends State<_CaptionForm> {
  final form = GlobalKey<FormState>();
  late final String autoCaption = AdCopyBank.buildCaption(
    widget.draft,
    widget.brand,
    ignoreCustom: true,
  );
  late final ctrl = TextEditingController(
    text: widget.draft.customCaption.trim().isEmpty
        ? autoCaption
        : widget.draft.customCaption,
  );

  String get _normalizedResult {
    final text = ctrl.text.trim();
    return (text.isEmpty || text == autoCaption.trim()) ? '' : text;
  }

  bool get _changed => _normalizedResult != widget.draft.customCaption.trim();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
    form: form,
    title: 'Legenda da publicação',
    changed: () => _changed,
    onChanged: () => setState(() {}),
    action: 'Salvar legenda',
    onAction: () => closePage(context, _normalizedResult),
    children: [
      const Text(
        'Esta legenda é copiada automaticamente ao compartilhar no Instagram, WhatsApp, Facebook ou TikTok.',
      ),
      TextFormField(
        controller: ctrl,
        minLines: 7,
        maxLines: 14,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Texto da legenda e hashtags',
          alignLabelWithHint: true,
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => ctrl.text = autoCaption),
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: const Text('Restaurar legenda automática'),
        ),
      ),
    ],
  );
}

class _BrandForm extends StatefulWidget {
  const _BrandForm({required this.initial});
  final BrandProfile initial;

  @override
  State<_BrandForm> createState() => _BrandFormState();
}

class _BrandFormState extends State<_BrandForm> {
  final form = GlobalKey<FormState>();
  late final nameCtrl = TextEditingController(text: widget.initial.brandName);
  late final subtitleCtrl = TextEditingController(
    text: widget.initial.subtitle,
  );
  late final whatsappCtrl = TextEditingController(
    text: widget.initial.whatsapp,
  );
  late final instaCtrl = TextEditingController(text: widget.initial.instagram);
  late final ctaCtrl = TextEditingController(text: widget.initial.cta);
  late final cityCtrl = TextEditingController(text: widget.initial.city);
  late final servicesCtrl = TextEditingController(
    text: widget.initial.extraServices,
  );
  late bool showExtras = widget.initial.showExtraServices;
  late String? logoPath = widget.initial.logoPath;
  final List<String> _stagedLogos = [];
  bool _saved = false;

  BrandProfile get _profile => BrandProfile(
    brandName: nameCtrl.text.trim(),
    subtitle: subtitleCtrl.text.trim(),
    whatsapp: whatsappCtrl.text.trim(),
    instagram: instaCtrl.text.trim(),
    cta: ctaCtrl.text.trim(),
    city: cityCtrl.text.trim(),
    extraServices: servicesCtrl.text.trim(),
    showExtraServices: showExtras,
    logoPath: logoPath,
  );

  @override
  void dispose() {
    final keep = _saved ? logoPath : widget.initial.logoPath;
    for (final path in _stagedLogos) {
      if (path != keep) {
        try {
          final f = File(path);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
    nameCtrl.dispose();
    subtitleCtrl.dispose();
    whatsappCtrl.dispose();
    instaCtrl.dispose();
    ctaCtrl.dispose();
    cityCtrl.dispose();
    servicesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo(ImageSource source) async {
    final picked = await _pickAndSaveManagedImage(
      context,
      source,
      prefix: 'brand_logo',
      maxWidth: 900,
      maxHeight: 900,
    );
    if (picked == null) return;
    if (!mounted) {
      try {
        final f = File(picked);
        if (await f.exists()) await f.delete();
      } catch (_) {}
      return;
    }
    _stagedLogos.add(picked);
    setState(() => logoPath = picked);
  }

  void _save() {
    if (validateForm(form)) {
      _saved = true;
      closePage(context, _profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customFile =
        logoPath != null && File(logoPath!).existsSync()
        ? File(logoPath!)
        : null;
    return FormPage(
      form: form,
      title: 'Dados da marca',
      changed: () => !mapEquals(_profile.toMap(), widget.initial.toMap()),
      onChanged: () => setState(() {}),
      action: 'Salvar dados',
      onAction: _save,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCF3EA),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFDFA852)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: customFile != null
                        ? Image.file(customFile, fit: BoxFit.contain)
                        : Image.asset('assets/logo.jpg', fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Logo nas artes',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _pickLogo(ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 17,
                            ),
                            label: const Text('Galeria'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _pickLogo(ImageSource.camera),
                            icon: const Icon(
                              Icons.camera_alt_outlined,
                              size: 17,
                            ),
                            label: const Text('Câmera'),
                          ),
                          if (customFile != null)
                            TextButton(
                              onPressed: () => setState(() => logoPath = null),
                              child: const Text('Usar padrão'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        TextFormField(
          controller: nameCtrl,
          textCapitalization: TextCapitalization.words,
          maxLength: 32,
          decoration: const InputDecoration(
            labelText: 'Nome do espaço',
            counterText: '',
          ),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Informe o nome da marca.' : null,
        ),
        TextFormField(
          controller: subtitleCtrl,
          textCapitalization: TextCapitalization.words,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Subtítulo',
            hintText: 'Ex.: Bronzeamento Natural',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: whatsappCtrl,
          keyboardType: TextInputType.phone,
          maxLength: 24,
          decoration: const InputDecoration(
            labelText: 'WhatsApp para agendamentos',
            hintText: '(64) 99268-0255',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: instaCtrl,
          maxLength: 32,
          decoration: const InputDecoration(
            labelText: 'Instagram',
            hintText: '@fabibronze.pba',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: ctaCtrl,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Chamada de ação',
            hintText: 'Agende seu horário',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: cityCtrl,
          textCapitalization: TextCapitalization.words,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Cidade (usada na previsão do tempo)',
            hintText: 'Ex.: Piracanjuba - GO',
            counterText: '',
          ),
        ),
        TextFormField(
          controller: servicesCtrl,
          textCapitalization: TextCapitalization.sentences,
          minLines: 4,
          maxLines: 6,
          maxLength: 180,
          decoration: const InputDecoration(
            labelText: 'Lista de serviços (um por linha)',
            alignLabelWithHint: true,
            counterText: '',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Exibir serviços extras por padrão'),
          value: showExtras,
          onChanged: (v) => setState(() => showExtras = v),
        ),
      ],
    );
  }
}
