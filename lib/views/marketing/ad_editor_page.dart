import 'dart:io';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_exporter.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/marketing/ad_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class AdEditorPage extends StatefulWidget {
  const AdEditorPage({super.key, required this.initialWeekday});
  final int initialWeekday;

  @override
  State<AdEditorPage> createState() => _AdEditorPageState();
}

class _AdEditorPageState extends State<AdEditorPage> {
  final _boundaryKey = GlobalKey();
  late int _weekday = widget.initialWeekday;
  bool _exporting = false;

  AdController get _ads => Get.find<AdController>();

  DayAdDraft? get _draft {
    for (final d in _ads.days) {
      if (d.weekday == _weekday) return d;
    }
    return _ads.days.isEmpty ? null : _ads.days.first;
  }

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
    if (AdCopyBank.hasCustomText(draft) &&
        !await confirm(
          context,
          'Trocar o texto digitado?',
          'A frase pronta vai substituir todos os textos desta arte, inclusive os que você digitou.',
          'Trocar',
        )) {
      return;
    }
    await _ads.cycleCopy(draft);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Obx(() {
      final draft = _draft;
      final brand = _ads.brand.value;
      if (draft == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Anúncio')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final caption = AdCopyBank.buildCaption(draft, brand);

      return Scaffold(
        appBar: AppBar(
          title: Text(
            '${AdCopyBank.weekdayAbbr(draft.weekday)} • ${Validator.formatDate(draft.date).substring(0, 5)}',
          ),
          actions: [
            IconButton(
              tooltip: draft.published
                  ? 'Marcar como não publicado'
                  : 'Marcar como publicado',
              onPressed: () =>
                  _ads.markPublished(draft, published: !draft.published),
              icon: Icon(
                draft.published
                    ? Icons.check_circle_rounded
                    : Icons.check_circle_outline_rounded,
                color: draft.published ? scheme.primary : null,
              ),
            ),
            IconButton(
              tooltip: 'Dados da marca',
              onPressed: () => showBrandProfileDialog(context),
              icon: const Icon(Icons.storefront_outlined),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border(
                top: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
            ),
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
                  padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ExportButton(
                          label: 'Instagram',
                          icon: Icons.camera_alt_outlined,
                          color: const Color(0xFFC13584),
                          onPressed: _exporting
                              ? null
                              : () => _export(draft, SocialTarget.instagramStory),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ExportButton(
                          label: 'WhatsApp',
                          icon: Icons.chat_rounded,
                          color: const Color(0xFF1E9B4B),
                          onPressed: _exporting
                              ? null
                              : () => _export(draft, SocialTarget.whatsapp),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ExportButton(
                          label: 'Facebook',
                          icon: Icons.facebook_rounded,
                          color: const Color(0xFF1877F2),
                          onPressed: _exporting
                              ? null
                              : () => _export(draft, SocialTarget.facebookStory),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'Compartilhar em outros apps',
                        onPressed: _exporting
                            ? null
                            : () => _export(draft, SocialTarget.system),
                        icon: const Icon(Icons.share_outlined),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Content(
          width: 600,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Navegador rápido entre os 7 dias da semana.
              Row(
                children: [
                  IconButton(
                    tooltip: 'Dia anterior',
                    onPressed: _weekday > 1
                        ? () => setState(() => _weekday--)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      AdCopyBank.weekdayName(draft.weekday),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo dia',
                    onPressed: _weekday < 7
                        ? () => setState(() => _weekday++)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Prévia da arte (capturada em PNG 1080px pelo RepaintBoundary).
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: draft.format == AdFormat.story ? 280 : 330,
                  ),
                  child: DecoratedBox(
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: AdCanvas(draft: draft, brand: brand),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // Ações rápidas de texto.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _newPhrase(draft),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('Nova frase'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _editTexts(draft),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar textos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _copyCaption(draft),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copiar legenda'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Formato (Stories 9:16 vs Feed 1:1).
              Text('Formato da arte', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<AdFormat>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                segments: [
                  for (final format in AdFormat.values)
                    ButtonSegment(
                      value: format,
                      label: Text(format.label),
                      icon: Icon(
                        format == AdFormat.story
                            ? Icons.stay_current_portrait_rounded
                            : Icons.crop_square_rounded,
                        size: 18,
                      ),
                    ),
                ],
                selected: {draft.format},
                onSelectionChanged: (choice) =>
                    _ads.updateDraft(draft.copyWith(format: choice.single)),
              ),
              const SizedBox(height: 18),
              // Estilo visual.
              Text('Estilo visual', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final style in AdStyle.values)
                    ChoiceChip(
                      label: Text(style.label),
                      selected: draft.style == style,
                      onSelected: (_) => _ads.updateDraft(
                        draft.copyWith(
                          style: style,
                          showExtraServices: style == AdStyle.blackGold
                              ? (draft.showExtraServices ||
                                    brand.showExtraServices)
                              : draft.showExtraServices,
                        ),
                      ),
                    ),
                ],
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
                        : 'Configure os serviços em Dados da marca',
                  ),
                  value: draft.showExtraServices,
                  onChanged: (v) =>
                      _ads.updateDraft(draft.copyWith(showExtraServices: v)),
                ),
              ],
              const SizedBox(height: 18),
              // Clima / Sol do dia.
              Text('Clima e sol do dia', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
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
              if (draft.weatherChosen) ...[
                const SizedBox(height: 8),
                Text(
                  'Escolhido por você: a previsão não muda este dia. Toque de novo no clima marcado para voltar à previsão.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              // Legenda pronta para acompanhar a postagem.
              Card(
                child: ExpansionTile(
                  leading: Icon(Icons.notes_rounded, color: scheme.primary),
                  title: const Text('Legenda pronta para postar'),
                  subtitle: const Text('Copiada automaticamente ao exportar'),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    SelectableText(caption, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _copyCaption(draft),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copiar texto'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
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
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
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
