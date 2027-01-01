import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_copy_bank.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Renderiza `*negrito*`, `_itálico_` e `~tachado~` no padrão visual do
/// WhatsApp (sem atravessar quebras de linha e sem alterar underscores internos
/// em palavras ou arrobas como `@fabi_bronze_go`).
TextSpan buildWhatsAppTextSpan(String text, TextStyle? baseStyle) {
  final pattern = RegExp(
    r'(?<![\p{L}\p{N}])\*(?!\s)([^*\n]+?)(?<!\s)\*(?![\p{L}\p{N}])'
    r'|(?<![\p{L}\p{N}])_(?!\s)([^_\n]+?)(?<!\s)_(?![\p{L}\p{N}])'
    r'|(?<![\p{L}\p{N}])~(?!\s)([^~\n]+?)(?<!\s)~(?![\p{L}\p{N}])',
    unicode: true,
  );
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final bold = match.group(1);
    final italic = match.group(2);
    final strike = match.group(3);
    if (bold != null) {
      spans.add(
        TextSpan(
          text: bold,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    } else if (italic != null) {
      spans.add(
        TextSpan(
          text: italic,
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
      );
    } else if (strike != null) {
      spans.add(
        TextSpan(
          text: strike,
          style: const TextStyle(decoration: TextDecoration.lineThrough),
        ),
      );
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }
  return TextSpan(style: baseStyle, children: spans);
}

Future<CustomWhatsAppTemplate?> openWhatsAppTemplateForm(
  BuildContext context, {
  CustomWhatsAppTemplate? existing,
  WhatsAppTopic initialTopic = WhatsAppTopic.custom,
  String initialTitle = '',
  String initialBody = '',
}) => openPage<CustomWhatsAppTemplate>(
  context,
  _WhatsAppTemplateForm(
    existing: existing,
    initialTopic: initialTopic,
    initialTitle: initialTitle,
    initialBody: initialBody,
  ),
);

class WhatsAppTemplatesPage extends StatelessWidget {
  const WhatsAppTemplatesPage({super.key});

  Future<void> _openEditor(
    BuildContext context, {
    CustomWhatsAppTemplate? existing,
  }) async {
    final saved = await openWhatsAppTemplateForm(context, existing: existing);
    if (saved != null && context.mounted) {
      message(
        context,
        existing == null ? 'Modelo salvo.' : 'Modelo atualizado.',
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    CustomWhatsAppTemplate item,
  ) async {
    final accepted = await confirm(
      context,
      'Excluir “${item.title}”?',
      'Este modelo personalizado será removido da sua lista.',
      'Excluir',
      destructive: true,
    );
    if (!accepted) return;
    try {
      await ensureWhatsAppController().deleteTemplate(item);
      if (context.mounted) message(context, 'Modelo excluído.');
    } catch (_) {
      if (context.mounted) {
        message(context, 'Não foi possível excluir o modelo.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ensureWhatsAppController();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Modelos de mensagem'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'novo_modelo_wpp',
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Novo modelo'),
      ),
      body: Content(
        width: 600,
        child: Obx(() {
          final voice = controller.voice.value;
          final items = controller.templates.toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Como as mensagens prontas falam',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Você também pode mudar essa opção na hora de enviar para cada cliente.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<WhatsAppVoice>(
                        showSelectedIcon: false,
                        expandedInsets: EdgeInsets.zero,
                        segments: [
                          for (final v in WhatsAppVoice.values)
                            ButtonSegment(
                              value: v,
                              icon: Icon(
                                v == WhatsAppVoice.personal
                                    ? Icons.person_outline
                                    : Icons.storefront_outlined,
                                size: 18,
                              ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(v.label),
                              ),
                            ),
                        ],
                        selected: {voice},
                        onSelectionChanged: (s) async {
                          try {
                            await controller.setVoice(s.single);
                          } catch (_) {
                            if (context.mounted) {
                              message(
                                context,
                                'Não foi possível salvar a preferência.',
                              );
                            }
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        voice.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  items.isEmpty
                      ? 'Seus modelos personalizados'
                      : 'Seus modelos (${items.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (items.isEmpty)
                EmptyView(
                  Icons.bookmarks_outlined,
                  'Crie seus próprios modelos',
                  'O app já traz 80 mensagens prontas por assunto. Aqui você pode cadastrar textos com o seu jeito de falar.',
                  action: FilledButton.icon(
                    onPressed: () => _openEditor(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Criar meu primeiro modelo'),
                  ),
                )
              else
                for (final item in items)
                  Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openEditor(context, existing: item),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                backgroundColor: scheme.primaryContainer,
                                foregroundColor: scheme.onPrimaryContainer,
                                child: Icon(item.topic.icon, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          item.title,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        Tag(item.topic.label),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.body,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Excluir ${item.title}',
                                onPressed: () => _delete(context, item),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          );
        }),
      ),
    );
  }
}

class _WhatsAppTemplateForm extends StatefulWidget {
  const _WhatsAppTemplateForm({
    this.existing,
    required this.initialTopic,
    required this.initialTitle,
    required this.initialBody,
  });

  final CustomWhatsAppTemplate? existing;
  final WhatsAppTopic initialTopic;
  final String initialTitle;
  final String initialBody;

  @override
  State<_WhatsAppTemplateForm> createState() => _WhatsAppTemplateFormState();
}

class _WhatsAppTemplateFormState extends State<_WhatsAppTemplateForm> {
  final form = GlobalKey<FormState>();
  late WhatsAppTopic topic = widget.existing?.topic ?? widget.initialTopic;
  late final titleController = TextEditingController(
    text: widget.existing?.title ?? widget.initialTitle,
  );
  late final bodyController = TextEditingController(
    text: widget.existing?.body ?? widget.initialBody,
  );
  late final List<Object> initial;
  bool saving = false;
  String? error;

  List<Object> get _values => [
    topic,
    titleController.text.trim(),
    bodyController.text.trim(),
  ];

  @override
  void initState() {
    super.initState();
    initial = _values;
  }

  @override
  void dispose() {
    titleController.dispose();
    bodyController.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    final text = bodyController.text;
    final sel = bodyController.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final needsSpaceBefore =
        start > 0 && !RegExp(r'[\s\n(*_~]').hasMatch(text[start - 1]);
    final prefix = needsSpaceBefore ? ' ' : '';
    final replacement = '$prefix$token';
    final updated = text.replaceRange(start, end, replacement);
    bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
    setState(() {});
  }

  void _wrapFormatting(String marker, String placeholderWord) {
    final text = bodyController.text;
    final sel = bodyController.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final selectedText = text.substring(sel.start, sel.end).trim();
      if (selectedText.isNotEmpty) {
        final wrapped = '$marker$selectedText$marker';
        final updated = text.replaceRange(sel.start, sel.end, wrapped);
        bodyController.value = TextEditingValue(
          text: updated,
          selection: TextSelection.collapsed(
            offset: sel.start + wrapped.length,
          ),
        );
        setState(() {});
        return;
      }
    }
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final snippet = '$marker$placeholderWord$marker';
    final updated = text.replaceRange(start, end, snippet);
    bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection(
        baseOffset: start + marker.length,
        extentOffset: start + marker.length + placeholderWord.length,
      ),
    );
    setState(() {});
  }

  ClientMessageContext _sampleContext() {
    final ads = Get.isRegistered<AdController>()
        ? Get.find<AdController>()
        : null;
    final now = ads?.clock() ?? DateTime.now();
    final brand = ads?.brand.value ?? BrandProfile.defaults;
    final sampleClient = Client(
      id: 0,
      name: 'Camila Oliveira',
      phoneNumber: '(64) 99999-0000',
      since: now.subtract(const Duration(days: 60)),
      bronzes: 2.obs,
    );
    final samplePkg = BronzePackage(
      id: 0,
      clientId: 0,
      totalBronzes: 4,
      usedBronzes: 2,
      price: Decimal.parse('240.00'),
      createdAt: now.subtract(const Duration(days: 20)),
    );
    return ClientMessageContext(
      client: sampleClient,
      now: now,
      brandName: brand.brandName,
      rawCity: brand.city,
      showExtraServices: brand.showExtraServices,
      extraServices: brand.serviceList,
      activePackage: samplePkg,
      totalRemainingBronzes: 2,
      completedPackagesCount: 0,
      totalBronzesDone: 2,
      lastBronzeDate: now.subtract(const Duration(days: 15)),
      todayWeather: (
        mood: WeatherMood.sunny,
        maxTempC: 31,
        closed: false,
        fromForecast: true,
      ),
    );
  }

  Future<void> _save() async {
    if (saving) return;
    setState(() => error = null);
    if (!validateForm(form)) return;
    setState(() => saving = true);
    try {
      final controller = ensureWhatsAppController();
      final existing = widget.existing;
      final item = existing == null
          ? CustomWhatsAppTemplate.toSave(
              topic: topic,
              title: titleController.text.trim(),
              body: bodyController.text.trim(),
              createdAt: controller.clock(),
            )
          : existing.copyWith(
              topic: topic,
              title: titleController.text.trim(),
              body: bodyController.text.trim(),
            );
      final saved = await controller.saveTemplate(item);
      if (mounted) closePage(context, saved);
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível salvar o modelo.';
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final wpp = ensureWhatsAppController();
    final previewText = bodyController.text.trim().isEmpty
        ? ''
        : WhatsAppCopyBank.interpolateCustom(
            bodyController.text,
            _sampleContext(),
            wpp.voice.value,
          );

    return FormPage(
      form: form,
      title: widget.existing == null ? 'Novo modelo' : 'Editar modelo',
      changed: () => !listEquals(_values, initial),
      onChanged: () => setState(() {}),
      saving: saving,
      error: error,
      action: 'Salvar modelo',
      onAction: _save,
      children: [
        TextFormField(
          controller: titleController,
          autofocus: widget.existing == null && widget.initialTitle.isEmpty,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 48,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nome do modelo',
            hintText: 'Ex.: Promoção de quinta, Aviso de chuva',
            prefixIcon: Icon(Icons.label_outline_rounded),
            counterText: '',
          ),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Dê um nome para identificar o modelo.' : null,
        ),
        DropdownButtonFormField<WhatsAppTopic>(
          isExpanded: true,
          initialValue: topic,
          decoration: const InputDecoration(
            labelText: 'Assunto onde este modelo aparece',
            prefixIcon: Icon(Icons.folder_open_outlined),
          ),
          items: [
            for (final t in WhatsAppTopic.values)
              DropdownMenuItem(
                value: t,
                child: Text(
                  t == WhatsAppTopic.custom
                      ? 'Apenas em Meus modelos'
                      : '${t.label} (e também em Meus modelos)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => topic = value);
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Inserir dados automáticos da cliente',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Toque nos botões abaixo para preencher automaticamente o nome, saudação ou saldo de cada cliente:',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in WhatsAppPlaceholder.all)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(p.label),
                    onPressed: () => _insertToken(p.token),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.format_bold_rounded, size: 16),
                  label: const Text('Negrito'),
                  onPressed: () => _wrapFormatting('*', 'destaque'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.format_italic_rounded, size: 16),
                  label: const Text('Itálico'),
                  onPressed: () => _wrapFormatting('_', 'detalhe'),
                ),
              ],
            ),
          ],
        ),
        TextFormField(
          controller: bodyController,
          textCapitalization: TextCapitalization.sentences,
          maxLength: CustomWhatsAppTemplate.maxBodyLength,
          minLines: 5,
          maxLines: 12,
          decoration: const InputDecoration(
            labelText: 'Texto da mensagem',
            hintText:
                'Ex.: Oi, {nome}! {saudacao} ☀️ Passando pra avisar que ainda faltam *{restantes}* no seu pacote!',
            alignLabelWithHint: true,
            counterText: '',
          ),
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Escreva o texto da mensagem.' : null,
        ),
        if (previewText.isNotEmpty)
          Card(
            color: scheme.secondaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Prévia no WhatsApp (exemplo com Camila)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  RichText(
                    text: buildWhatsAppTextSpan(
                      previewText,
                      theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
