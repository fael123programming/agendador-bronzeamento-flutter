import 'dart:io';
import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String?> _pickAndSaveManagedImage(
  BuildContext context, {
  required String prefix,
  int maxWidth = 1600,
  int maxHeight = 1920,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Escolher da galeria'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Tirar foto agora'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  try {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxWidth.toDouble(),
      maxHeight: maxHeight.toDouble(),
      imageQuality: 88,
    );
    if (picked == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(dir.path, 'ad_photos'));
    if (!await photosDir.exists()) await photosDir.create(recursive: true);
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
  look('Visual'),
  photo('Foto'),
  weather('Clima');

  const _Part(this.label);
  final String label;
}

/// Edição completa da arte (semanal ou do catálogo livre). Cada mudança já fica salva.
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

class _AdEditorPageState extends State<AdEditorPage> {
  _Part _part = _Part.text;
  AdCategory? _categoryFilter;
  bool _editingSecondPhoto = false;

  AdController get _ads => Get.find<AdController>();

  DayAdDraft? _findDraft() => _ads.findDraft(
    weekday: widget.initialWeekday,
    customId: widget.customId,
  );

  Future<void> _pickUserPhoto(
    DayAdDraft draft, {
    bool second = false,
  }) async {
    final path = await _pickAndSaveManagedImage(
      context,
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
    if (mounted) setState(() => _editingSecondPhoto = second);
  }

  Future<void> _applyCuratedPhoto(
    DayAdDraft draft,
    CuratedPhoto item, {
    bool second = false,
  }) async {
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

  Future<void> _editCaption(DayAdDraft draft, BrandProfile brand) async {
    final saved = await openPage<String>(
      context,
      _CaptionForm(draft: draft, brand: brand),
    );
    if (saved == null) return;
    final latest = _findDraft() ?? draft;
    await _ads.updateDraft(latest.copyWith(customCaption: saved));
    if (mounted) {
      message(
        context,
        saved.isEmpty
            ? 'Legenda automática restaurada.'
            : 'Legenda personalizada salva.',
      );
    }
  }

  Future<void> _newPhrase(DayAdDraft draft) async {
    if (await _mayReplaceText(context, draft)) await _ads.cycleCopy(draft);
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
        setState(() => _part = _Part.weather);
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

  String _extrasSummaryLabel(AdStyle style) => switch (style) {
    AdStyle.schedule => 'Horários disponíveis',
    AdStyle.packages => 'Benefícios do pacote',
    AdStyle.careGuide => 'Passos de cuidado',
    AdStyle.testimonial => 'Assinatura da cliente',
    _ => 'Etiqueta de valor / oferta',
  };

  List<Widget> _textTab(DayAdDraft draft, BrandProfile brand) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasExtras =
        draft.priceTag.trim().isNotEmpty ||
        draft.infoItems.trim().isNotEmpty ||
        draft.style.category == AdCategory.commercial;

    return [
      Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () => _newPhrase(draft),
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('Nova frase'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
              onPressed: () => _editTexts(draft),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar textos'),
            ),
          ),
        ],
      ),
      if (hasExtras) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => _editTexts(draft, focusExtras: true),
          icon: const Icon(Icons.sell_outlined, size: 18),
          label: Text('Editar ${_extrasSummaryLabel(draft.style).toLowerCase()}'),
        ),
      ],
      const SizedBox(height: 10),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () => _editCaption(draft, brand),
        icon: Icon(
          draft.customCaption.trim().isEmpty
              ? Icons.notes_rounded
              : Icons.check_circle_outline_rounded,
          size: 18,
          color: draft.customCaption.trim().isEmpty ? null : scheme.primary,
        ),
        label: Text(
          draft.customCaption.trim().isEmpty
              ? 'Personalizar legenda do post'
              : 'Legenda personalizada ativa (editar)',
        ),
      ),
      if (!draft.isCustom) ...[
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Não haverá atendimento neste dia'),
          subtitle: const Text('A arte vira um aviso, com frases próprias.'),
          value: draft.closed,
          onChanged: (value) => setDayClosed(context, draft, closed: value),
        ),
      ],
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              for (final line in [
                draft.kicker,
                draft.headline,
                draft.subheadline,
                draft.highlight,
              ].where((line) => line.trim().isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    line,
                    textAlign: TextAlign.center,
                    style: line == draft.headline
                        ? theme.textTheme.titleMedium
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              if (draft.priceTag.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Tag('Oferta: ${draft.priceTag.trim()}'),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _lookTab(DayAdDraft draft, BrandProfile brand) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filteredStyles = _categoryFilter == null
        ? AdStyle.values
        : AdStyle.values
              .where((s) => s.category == _categoryFilter)
              .toList();

    return [
      Text('Formato da publicação', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      SegmentedButton<AdFormat>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          for (final format in AdFormat.values)
            ButtonSegment(value: format, label: Text(format.label)),
        ],
        selected: {draft.format},
        onSelectionChanged: (choice) =>
            _ads.updateDraft(draft.copyWith(format: choice.single)),
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(
            child: Text('Modelo de design', style: theme.textTheme.titleSmall),
          ),
          Text(
            '${filteredStyles.length} ${filteredStyles.length == 1 ? "opção" : "opções"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: const Text('Todos'),
                selected: _categoryFilter == null,
                onSelected: (_) => setState(() => _categoryFilter = null),
              ),
            ),
            for (final cat in AdCategory.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(cat.label),
                  selected: _categoryFilter == cat,
                  onSelected: (_) => setState(
                    () => _categoryFilter = _categoryFilter == cat ? null : cat,
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _StylePicker(
        styles: filteredStyles,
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
      const SizedBox(height: 18),
      Text('Paleta de cores', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      _PalettePicker(
        selected: draft.palette,
        onSelected: (p) => _ads.updateDraft(draft.copyWith(palette: p)),
      ),
      const SizedBox(height: 18),
      Text('Tipografia (fontes)', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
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
      const SizedBox(height: 18),
      Text('Posição do texto', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      SegmentedButton<AdTextPosition>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          for (final pos in AdTextPosition.values)
            ButtonSegment(value: pos, label: Text(pos.label)),
        ],
        selected: {draft.textPosition},
        onSelectionChanged: (choice) =>
            _ads.updateDraft(draft.copyWith(textPosition: choice.single)),
      ),
      const SizedBox(height: 18),
      Text('Elementos visíveis na arte', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            label: const Text('Selo de clima'),
            selected: draft.showWeather,
            onSelected: (v) =>
                _ads.updateDraft(draft.copyWith(showWeather: v)),
          ),
          FilterChip(
            label: const Text('Logo da marca'),
            selected: draft.showLogo,
            onSelected: (v) => _ads.updateDraft(draft.copyWith(showLogo: v)),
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
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => openBrandForm(context),
          icon: const Icon(Icons.storefront_outlined, size: 18),
          label: const Text('Configurar logo, contatos e serviços da marca'),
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

    return [
      if (!draft.style.usesPhoto)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'O modelo atual (“${draft.style.label}”) não exibe foto.',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Escolha qualquer foto abaixo ou mude para um modelo fotográfico:',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _ads.updateDraft(
                          draft.copyWith(style: AdStyle.photoDay),
                        ),
                        icon: const Icon(Icons.blur_on_rounded, size: 18),
                        label: const Text('Foto & Vidro'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _ads.updateDraft(
                          draft.copyWith(style: AdStyle.polaroid),
                        ),
                        icon: const Icon(Icons.crop_portrait_rounded, size: 18),
                        label: const Text('Moldura Marquinha'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      if (hasSecond) ...[
        SegmentedButton<bool>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            ButtonSegment(
              value: false,
              label: Text('1ª Foto (${draft.beforeLabel})'),
            ),
            ButtonSegment(
              value: true,
              label: Text('2ª Foto (${draft.afterLabel})'),
            ),
          ],
          selected: {activeSecond},
          onSelectionChanged: (s) =>
              setState(() => _editingSecondPhoto = s.single),
        ),
        const SizedBox(height: 12),
      ],
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.tonalIcon(
            onPressed: () => _pickUserPhoto(draft, second: activeSecond),
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: Text(
              activePath == null
                  ? 'Escolher da câmera ou galeria'
                  : 'Trocar foto ${activeSecond ? "2" : ""}'.trim(),
            ),
          ),
          if (!hasSecond)
            OutlinedButton.icon(
              onPressed: () => _pickUserPhoto(draft, second: true),
              icon: const Icon(Icons.compare_rounded, size: 18),
              label: const Text('Adicionar Antes & Depois'),
            )
          else
            OutlinedButton.icon(
              onPressed: () {
                setState(() => _editingSecondPhoto = false);
                _ads.updateDraft(draft.copyWith(clearSecondPhoto: true));
              },
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Voltar para 1 foto'),
            ),
          if (activePath != null && !activeSecond)
            TextButton.icon(
              onPressed: () =>
                  _ads.updateDraft(draft.copyWith(clearPhoto: true)),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const Text('Usar foto padrão'),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text(
        'Galeria pronta do estúdio',
        style: theme.textTheme.titleSmall,
      ),
      Text(
        'Toque para aplicar na ${activeSecond ? "2ª foto" : "arte"}:',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 108,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: CuratedPhoto.gallery.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final item = CuratedPhoto.gallery[i];
            final selected = activePath == item.ref;
            return InkWell(
              onTap: () =>
                  _applyCuratedPhoto(draft, item, second: activeSecond),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 82,
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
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
      if (draft.style.usesPhoto) ...[
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Enquadramento e iluminação',
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (activeZoom != 1.0 || activeX != 0.0 || activeY != 0.0)
              TextButton(
                onPressed: () => _ads.updateDraft(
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
                ),
                child: const Text('Centralizar'),
              ),
          ],
        ),
        _SliderRow(
          label: 'Zoom',
          valueText: '${activeZoom.toStringAsFixed(1)}×',
          value: activeZoom,
          min: 1.0,
          max: 2.5,
          onChanged: (v) => _ads.updateDraft(
            activeSecond
                ? draft.copyWith(secondPhotoZoom: v)
                : draft.copyWith(photoZoom: v),
          ),
        ),
        _SliderRow(
          label: 'Posição horizontal',
          valueText: activeX == 0
              ? 'Centro'
              : (activeX < 0 ? 'Esquerda' : 'Direita'),
          value: activeX,
          min: -1.0,
          max: 1.0,
          onChanged: (v) => _ads.updateDraft(
            activeSecond
                ? draft.copyWith(secondPhotoAlignX: v)
                : draft.copyWith(photoAlignX: v),
          ),
        ),
        _SliderRow(
          label: 'Posição vertical',
          valueText: activeY == 0
              ? 'Centro'
              : (activeY < 0 ? 'Acima' : 'Abaixo'),
          value: activeY,
          min: -1.0,
          max: 1.0,
          onChanged: (v) => _ads.updateDraft(
            activeSecond
                ? draft.copyWith(secondPhotoAlignY: v)
                : draft.copyWith(photoAlignY: v),
          ),
        ),
        _SliderRow(
          label: 'Brilho solar (filtro dourado)',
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

  List<Widget> _weatherTab(DayAdDraft draft) {
    final theme = Theme.of(context);
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final mood in WeatherMood.values)
            ChoiceChip(
              avatar: Icon(weatherMoodIcon(mood), size: 16),
              label: Text(mood.label),
              selected: draft.weather == mood,
              onSelected: (_) => draft.weatherChosen && draft.weather == mood
                  ? _ads.releaseWeather(draft)
                  : _ads.chooseWeather(draft, mood),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        draft.closed
            ? 'Este dia está marcado como fechado: o clima não aparece na arte.'
            : !draft.showWeather
            ? 'O selo do clima está oculto nesta arte. Você pode reativá-lo na aba Visual.'
            : draft.weatherChosen
            ? 'Escolhido por você: a previsão não muda este dia. Toque de novo no clima marcado para voltar à previsão.'
            : 'Toque num clima para fixá-lo nesta arte.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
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
    final previewWidth = switch (draft.format) {
      AdFormat.story => 205.0,
      AdFormat.portrait => 235.0,
      AdFormat.square => 260.0,
    };
    final title = draft.isCustom
        ? draft.customTitle
        : 'Arte de ${AdCopyBank.weekdayAbbr(draft.weekday)}, ${Validator.formatDate(draft.date).substring(0, 5)}';

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
      ),
      body: Content(
        width: 560,
        child: ListView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(1400),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Center(
              child: SizedBox(
                width: previewWidth,
                child: AdCanvas(
                  draft: draft,
                  brand: brand,
                  borderRadius: 16,
                  onTapTarget: (target) => _handleCanvasTap(draft, target),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Toque direto nos elementos da arte para editar',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<_Part>(
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              segments: [
                for (final part in _Part.values)
                  ButtonSegment(value: part, label: Text(part.label)),
              ],
              selected: {_part},
              onSelectionChanged: (choice) =>
                  setState(() => _part = choice.single),
            ),
            const SizedBox(height: 18),
            ...switch (_part) {
              _Part.text => _textTab(draft, brand),
              _Part.look => _lookTab(draft, brand),
              _Part.photo => _photoTab(draft),
              _Part.weather => _weatherTab(draft),
            },
          ],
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
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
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
  static const _width = 94.0, _gap = 8.0;

  late final _scroll = ScrollController(
    initialScrollOffset: math.max(
      0,
      (widget.styles.indexOf(widget.draft.style) - 0.5) * (_width + _gap),
    ),
  );

  @override
  void didUpdateWidget(covariant _StylePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.styles.length != oldWidget.styles.length &&
        _scroll.hasClients) {
      final idx = widget.styles.indexOf(widget.draft.style);
      final target = math.max(0.0, (idx - 0.5) * (_width + _gap));
      _scroll.jumpTo(
        target.clamp(0.0, _scroll.position.maxScrollExtent),
      );
    }
  }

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
        'Esta legenda é copiada automaticamente ao compartilhar no Instagram, WhatsApp ou Facebook.',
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

  Future<void> _pickLogo() async {
    final picked = await _pickAndSaveManagedImage(
      context,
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
        logoPath != null && File(logoPath!).existsSync() ? File(logoPath!) : null;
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
                        runSpacing: 4,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _pickLogo,
                            icon: const Icon(Icons.upload_outlined, size: 17),
                            label: Text(
                              customFile == null
                                  ? 'Enviar minha logo'
                                  : 'Trocar logo',
                            ),
                          ),
                          if (logoPath != null)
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
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Nome da marca'),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Informe o nome.' : null,
        ),
        TextFormField(
          controller: subtitleCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Subtítulo'),
        ),
        TextFormField(
          controller: whatsappCtrl,
          textInputAction: TextInputAction.next,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'WhatsApp'),
        ),
        TextFormField(
          controller: instaCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Instagram'),
        ),
        TextFormField(
          controller: ctaCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Chamada de ação'),
        ),
        TextFormField(
          controller: cityCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Cidade'),
        ),
        TextFormField(
          controller: servicesCtrl,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Serviços (um por linha)',
            alignLabelWithHint: true,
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
