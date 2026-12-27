import 'dart:io';
import 'dart:math' as math;
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<void> showBrandProfileDialog(BuildContext context) async {
  final controller = Get.find<AdController>();
  final saved = await showDialog<BrandProfile>(
    context: context,
    builder: (_) => _BrandProfileDialog(initial: controller.brand.value),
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
  weather('Clima');

  const _Part(this.label);
  final String label;
}

/// Edição da arte de um dia. Cada mudança já fica salva.
class AdEditorPage extends StatefulWidget {
  const AdEditorPage({super.key, required this.initialWeekday});
  final int initialWeekday;

  @override
  State<AdEditorPage> createState() => _AdEditorPageState();
}

class _AdEditorPageState extends State<AdEditorPage> {
  _Part _part = _Part.text;

  AdController get _ads => Get.find<AdController>();

  Future<void> _pickPhoto(DayAdDraft draft) async {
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
    if (source == null || !mounted) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1920,
        imageQuality: 88,
      );
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final photosDir = Directory(p.join(dir.path, 'ad_photos'));
      if (!await photosDir.exists()) await photosDir.create(recursive: true);
      final ext = p.extension(picked.path).isEmpty
          ? '.jpg'
          : p.extension(picked.path);
      final target = File(
        p.join(
          photosDir.path,
          'photo_${draft.weekKey}_d${draft.weekday}_${DateTime.now().millisecondsSinceEpoch}$ext',
        ),
      );
      await File(picked.path).copy(target.path);
      await _ads.updateDraft(
        draft.copyWith(style: AdStyle.photoDay, photoPath: target.path),
      );
    } catch (_) {
      if (mounted) {
        message(context, 'Não foi possível carregar a foto. Tente novamente.');
      }
    }
  }

  Future<void> _editTexts(DayAdDraft draft) async {
    final updated = await showDialog<DayAdDraft>(
      context: context,
      builder: (_) => _EditAdTextsDialog(draft: draft),
    );
    if (updated != null) {
      await _ads.updateDraft(updated);
    }
  }

  Future<void> _newPhrase(DayAdDraft draft) async {
    if (await _mayReplaceText(context, draft)) await _ads.cycleCopy(draft);
  }

  List<Widget> _text(DayAdDraft draft) {
    final theme = Theme.of(context);
    return [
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
            style: theme.textTheme.bodyMedium,
          ),
        ),
      const SizedBox(height: 12),
      FilledButton.tonalIcon(
        onPressed: () => _newPhrase(draft),
        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
        label: const Text('Nova frase'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
        onPressed: () => _editTexts(draft),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Editar textos'),
      ),
      const SizedBox(height: 10),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Não haverá atendimento neste dia'),
        subtitle: const Text('A arte vira um aviso, com frases próprias.'),
        value: draft.closed,
        onChanged: (value) => setDayClosed(context, draft, closed: value),
      ),
    ];
  }

  List<Widget> _look(DayAdDraft draft, BrandProfile brand) {
    final theme = Theme.of(context);
    return [
      Text('Formato', style: theme.textTheme.titleSmall),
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
      Text('Estilo', style: theme.textTheme.titleSmall),
      Text(
        'Deslize para ver os ${AdStyle.values.length} modelos.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      _StylePicker(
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
      if (draft.style == AdStyle.photoDay) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _pickPhoto(draft),
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: Text(
                draft.photoPath == null
                    ? 'Escolher foto de fundo'
                    : 'Trocar foto',
              ),
            ),
            if (draft.photoPath != null)
              OutlinedButton.icon(
                onPressed: () =>
                    _ads.updateDraft(draft.copyWith(clearPhoto: true)),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remover foto'),
              ),
          ],
        ),
      ],
      if (draft.style == AdStyle.blackGold) ...[
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar lista de serviços extras'),
          subtitle: Text(
            brand.serviceList.isNotEmpty
                ? brand.serviceList.take(4).join(', ')
                : 'Nenhum serviço cadastrado',
          ),
          value: draft.showExtraServices,
          onChanged: (v) =>
              _ads.updateDraft(draft.copyWith(showExtraServices: v)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => showBrandProfileDialog(context),
            icon: const Icon(Icons.storefront_outlined, size: 18),
            label: const Text('Editar serviços'),
          ),
        ),
      ],
    ];
  }

  List<Widget> _weather(DayAdDraft draft) {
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
            : draft.weatherChosen
            ? 'Escolhido por você: a previsão não muda este dia. Toque de novo no clima marcado para voltar à previsão.'
            : 'Toque num clima para fixá-lo neste dia.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final draft = _ads.days.firstWhereOrNull(
      (d) => d.weekday == widget.initialWeekday,
    );
    final brand = _ads.brand.value;
    if (draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar arte')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Arte de ${AdCopyBank.weekdayAbbr(draft.weekday)}, ${Validator.formatDate(draft.date).substring(0, 5)}',
          ),
        ),
      ),
      body: Content(
        width: 560,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Center(
              child: SizedBox(
                width: draft.format == AdFormat.story ? 200 : 260,
                child: AdCanvas(draft: draft, brand: brand, borderRadius: 16),
              ),
            ),
            const SizedBox(height: 16),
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
              _Part.text => _text(draft),
              _Part.look => _look(draft, brand),
              _Part.weather => _weather(draft),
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

/// Miniaturas da arte do dia em cada estilo, lado a lado.
class _StylePicker extends StatefulWidget {
  const _StylePicker({
    required this.draft,
    required this.brand,
    required this.onSelected,
  });
  final DayAdDraft draft;
  final BrandProfile brand;
  final ValueChanged<AdStyle> onSelected;

  @override
  State<_StylePicker> createState() => _StylePickerState();
}

class _StylePickerState extends State<_StylePicker> {
  static const _width = 92.0, _gap = 8.0;

  /// Começa com o estilo em uso à vista e um pedaço do anterior ao lado.
  late final _scroll = ScrollController(
    initialScrollOffset: math.max(
      0,
      (widget.draft.style.index - 0.5) * (_width + _gap),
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
          for (final style in AdStyle.values)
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

class _EditAdTextsDialog extends StatefulWidget {
  const _EditAdTextsDialog({required this.draft});
  final DayAdDraft draft;

  @override
  State<_EditAdTextsDialog> createState() => _EditAdTextsDialogState();
}

class _EditAdTextsDialogState extends State<_EditAdTextsDialog> {
  final form = GlobalKey<FormState>();
  late final kickerCtrl = TextEditingController(text: widget.draft.kicker);
  late final headlineCtrl = TextEditingController(text: widget.draft.headline);
  late final subCtrl = TextEditingController(text: widget.draft.subheadline);
  late final highlightCtrl = TextEditingController(
    text: widget.draft.highlight,
  );

  @override
  void dispose() {
    kickerCtrl.dispose();
    headlineCtrl.dispose();
    subCtrl.dispose();
    highlightCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
      context,
      widget.draft.copyWith(
        kicker: kickerCtrl.text.trim(),
        headline: headlineCtrl.text.trim(),
        subheadline: subCtrl.text.trim(),
        highlight: highlightCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Editar textos da arte'),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: kickerCtrl,
            textCapitalization: TextCapitalization.characters,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Etiqueta superior',
              hintText: 'Ex.: ATENDIMENTO AMANHÃ',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: headlineCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Frase principal',
              counterText: '',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Informe a frase principal.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: subCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            maxLength: 140,
            decoration: const InputDecoration(
              labelText: 'Texto complementar (opcional)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: highlightCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 50,
            decoration: const InputDecoration(
              labelText: 'Faixa de destaque',
              hintText: 'Ex.: Últimas 2 vagas • Agende já',
              counterText: '',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(onPressed: _confirm, child: const Text('Aplicar')),
    ],
  );
}

class _BrandProfileDialog extends StatefulWidget {
  const _BrandProfileDialog({required this.initial});
  final BrandProfile initial;

  @override
  State<_BrandProfileDialog> createState() => _BrandProfileDialogState();
}

class _BrandProfileDialogState extends State<_BrandProfileDialog> {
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

  @override
  void dispose() {
    nameCtrl.dispose();
    subtitleCtrl.dispose();
    whatsappCtrl.dispose();
    instaCtrl.dispose();
    ctaCtrl.dispose();
    cityCtrl.dispose();
    servicesCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
      context,
      BrandProfile(
        brandName: nameCtrl.text.trim(),
        subtitle: subtitleCtrl.text.trim(),
        whatsapp: whatsappCtrl.text.trim(),
        instagram: instaCtrl.text.trim(),
        cta: ctaCtrl.text.trim(),
        city: cityCtrl.text.trim(),
        extraServices: servicesCtrl.text.trim(),
        showExtraServices: showExtras,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Dados da marca'),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Nome da marca'),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Informe o nome.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: subtitleCtrl,
            decoration: const InputDecoration(labelText: 'Subtítulo'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: whatsappCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'WhatsApp'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: instaCtrl,
            decoration: const InputDecoration(labelText: 'Instagram'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: ctaCtrl,
            decoration: const InputDecoration(labelText: 'Chamada de ação'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: cityCtrl,
            decoration: const InputDecoration(labelText: 'Cidade'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: servicesCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Serviços (um por linha)',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Exibir serviços no estilo Black & Gold'),
            value: showExtras,
            onChanged: (v) => setState(() => showExtras = v),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(onPressed: _save, child: const Text('Salvar')),
    ],
  );
}
