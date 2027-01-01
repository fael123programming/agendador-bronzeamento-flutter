import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/utils/sender.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_templates_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_copy_bank.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Abre a tela contextualizada de mensagens para WhatsApp da [client].
Future<void> openWhatsAppComposer(
  BuildContext context,
  Client client, {
  WhatsAppTopic? initialTopic,
  int? preferredPackageId,
}) => openPage<void>(
  context,
  WhatsAppMessagePage(
    clientId: client.id,
    initialTopic: initialTopic,
    preferredPackageId: preferredPackageId,
  ),
);

/// Envia imediatamente a saudação simples padrão ("Olá, Nome! Bom dia!").
Future<void> openQuickWhatsApp(BuildContext context, Client client) async {
  final ctx = ensureWhatsAppController().buildContext(client);
  final sent = await sendCustomWppMessage(
    client.phoneNumber,
    'Olá, ${ctx.firstName}! ${ctx.greeting}!',
  );
  if (!sent && context.mounted) {
    message(context, 'Não foi possível abrir o WhatsApp.');
  }
}

class WhatsAppMessagePage extends StatefulWidget {
  const WhatsAppMessagePage({
    super.key,
    required this.clientId,
    this.initialTopic,
    this.preferredPackageId,
  });

  final int clientId;
  final WhatsAppTopic? initialTopic;
  final int? preferredPackageId;

  @override
  State<WhatsAppMessagePage> createState() => _WhatsAppMessagePageState();
}

class _WhatsAppMessagePageState extends State<WhatsAppMessagePage> {
  final clients = Get.find<ClientController>();
  WhatsAppController get _wpp => ensureWhatsAppController();

  WhatsAppTopic? _topic;
  int _optionIndex = 0;
  bool _editing = false;
  bool _sending = false;
  String? _customEditedText;
  String? _lastSentText;
  late final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final Worker _clientWorker;

  @override
  void initState() {
    super.initState();
    _clientWorker = ever(clients.clients, (_) {
      if (mounted && clients.findById(widget.clientId) == null) {
        closePage<void>(context);
      }
    });
  }

  @override
  void dispose() {
    _clientWorker.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _hasEditedTemplate(String templateText) {
    final cleanTemplate = templateText.trim();
    if (_editing) {
      final typed = _textController.text.trim();
      return typed.isNotEmpty && typed != cleanTemplate;
    }
    return _customEditedText != null &&
        _customEditedText!.trim() != cleanTemplate;
  }

  bool _hasUnsentEdits(String templateText) {
    if (!_hasEditedTemplate(templateText)) return false;
    final current =
        (_editing ? _textController.text : (_customEditedText ?? '')).trim();
    return current != _lastSentText;
  }

  Future<bool> _confirmDiscardEdits(String templateText) async {
    if (!_hasEditedTemplate(templateText)) return true;
    return confirm(
      context,
      'Trocar o texto editado?',
      'Você alterou algumas palavras da mensagem. Deseja substituir pelo novo modelo?',
      'Trocar',
    );
  }

  Future<void> _selectTopic(
    WhatsAppTopic next, {
    required WhatsAppTopic activeTopic,
    required String templateText,
  }) async {
    if (activeTopic == next) return;
    if (!await _confirmDiscardEdits(templateText) || !mounted) return;
    _focusNode.unfocus();
    setState(() {
      _topic = next;
      _optionIndex = 0;
      _customEditedText = null;
      _lastSentText = null;
      _editing = false;
    });
  }

  Future<void> _stepOption(
    int total,
    int delta, {
    required int currentSafeIndex,
    required String templateText,
  }) async {
    if (total <= 1) return;
    if (!await _confirmDiscardEdits(templateText) || !mounted) return;
    _focusNode.unfocus();
    setState(() {
      _optionIndex = (currentSafeIndex + delta) % total;
      if (_optionIndex < 0) _optionIndex += total;
      _customEditedText = null;
      _lastSentText = null;
      _editing = false;
    });
  }

  Future<void> _changeVoice(
    WhatsAppVoice voice, {
    required String templateText,
  }) async {
    if (_wpp.voice.value == voice) return;
    if (!await _confirmDiscardEdits(templateText) || !mounted) return;
    _focusNode.unfocus();
    try {
      await _wpp.setVoice(voice);
      if (mounted) {
        setState(() {
          _customEditedText = null;
          _lastSentText = null;
          _editing = false;
        });
      }
    } catch (_) {
      if (mounted) {
        message(context, 'Não foi possível salvar a preferência.');
      }
    }
  }

  void _startEditing(String activeText) {
    _textController.text = activeText;
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _finishEditing(String templateText) {
    final typed = _textController.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      _editing = false;
      _customEditedText =
          (typed.isEmpty || typed == templateText.trim()) ? null : typed;
    });
  }

  void _restoreTemplate(String templateText) {
    FocusScope.of(context).unfocus();
    _textController.text = templateText;
    setState(() {
      _customEditedText = null;
      _lastSentText = null;
      _editing = false;
    });
  }

  Future<void> _syncWeather() async {
    if (!Get.isRegistered<AdController>()) return;
    final ads = Get.find<AdController>();
    await ads.syncWeatherForecast();
    final status = ads.weatherStatus.value;
    if (mounted && status != null) message(context, status);
  }

  Future<void> _saveCurrentAsCustom(
    WhatsAppTopic activeTopic,
    String currentText,
  ) async {
    final textToSave = _editing
        ? _textController.text.trim()
        : currentText.trim();
    if (textToSave.isEmpty) return;
    final saved = await openWhatsAppTemplateForm(
      context,
      initialTopic: activeTopic,
      initialBody: textToSave,
    );
    if (saved != null && mounted) {
      setState(() {
        _topic = saved.topic;
        _optionIndex = 0;
        _customEditedText = null;
        _lastSentText = null;
        _editing = false;
      });
      message(context, 'Salvo em Meus modelos!');
    }
  }

  Future<void> _copyText(String activeText) async {
    final text = _editing ? _textController.text.trim() : activeText.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) message(context, 'Mensagem copiada!');
  }

  Future<void> _send(Client client, String activeText) async {
    if (_sending) return;
    final finalMessage =
        (_editing ? _textController.text : activeText).trim();
    if (finalMessage.isEmpty) {
      message(context, 'A mensagem não pode ficar em branco.');
      return;
    }
    setState(() => _sending = true);
    try {
      final launched = await sendCustomWppMessage(
        client.phoneNumber,
        finalMessage,
      );
      if (launched && mounted) {
        _lastSentText = finalMessage;
      } else if (!launched && mounted) {
        message(context, 'Não foi possível abrir o WhatsApp.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _clientHeader(
    BuildContext context,
    Client client,
    ClientMessageContext ctx,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final loadingWeather =
        Get.isRegistered<AdController>() &&
        Get.find<AdController>().loadingWeather.value;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClientAvatar(client, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(client.name, style: theme.textTheme.titleMedium),
                      Text(
                        client.phoneNumber,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final tag in ctx.summaryTags) Tag(tag),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: WhatsAppIcon(size: 15, color: scheme.tertiary),
                  label: const Text('Só dar oi'),
                  onPressed: () => openQuickWhatsApp(context, client),
                ),
                if (!ctx.hasLiveForecast && Get.isRegistered<AdController>())
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: loadingWeather
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wb_sunny_outlined, size: 16),
                    label: Text(
                      loadingWeather ? 'Consultando…' : 'Atualizar clima',
                    ),
                    onPressed: loadingWeather ? null : _syncWeather,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _voiceSelector(
    BuildContext context,
    WhatsAppVoice currentVoice,
    String brandName,
    String templateText,
  ) {
    final theme = Theme.of(context);
    final shortBrand = brandName.length > 16
        ? 'Nome do espaço'
        : 'Espaço ($brandName)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('Como falar na mensagem', style: theme.textTheme.titleSmall),
        ),
        SegmentedButton<WhatsAppVoice>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            const ButtonSegment(
              value: WhatsAppVoice.personal,
              icon: Icon(Icons.person_outline, size: 18),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('1ª pessoa (Eu)'),
              ),
            ),
            ButtonSegment(
              value: WhatsAppVoice.studio,
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(shortBrand),
              ),
            ),
          ],
          selected: {currentVoice},
          onSelectionChanged: (s) =>
              _changeVoice(s.single, templateText: templateText),
        ),
      ],
    );
  }

  Widget _topicSelector(
    BuildContext context,
    WhatsAppTopic activeTopic,
    WhatsAppTopic recommended,
    int customTotal,
    String templateText,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text('Assunto', style: theme.textTheme.titleMedium),
              Tag('Sugerido: ${recommended.label}'),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final topic in WhatsAppTopic.values)
              ChoiceChip(
                avatar: Icon(topic.icon, size: 17),
                label: Text(
                  topic == WhatsAppTopic.custom && customTotal > 0
                      ? '${topic.label} ($customTotal)'
                      : topic.label,
                ),
                selected: topic == activeTopic,
                onSelected: (_) => _selectTopic(
                  topic,
                  activeTopic: activeTopic,
                  templateText: templateText,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _messageBubbleSection(
    BuildContext context, {
    required WhatsAppTopic activeTopic,
    required List<WhatsAppMessageOption> options,
    required int safeIndex,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    if (options.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.bookmark_add_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Você ainda não salvou modelos próprios',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Cadastre mensagens com o seu jeito de falar e use marcadores automáticos de nome, saudação e saldo de pacote.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () async {
                  final saved = await openWhatsAppTemplateForm(context);
                  if (saved != null && context.mounted) {
                    message(context, 'Modelo criado!');
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Criar meu modelo'),
              ),
            ],
          ),
        ),
      );
    }

    final current = options[safeIndex];
    final templateText = current.body;
    final activeText = _customEditedText ?? templateText;
    final hasEdited = _hasEditedTemplate(templateText);
    final bubbleBg = dark
        ? const Color(0xFF1F2E22)
        : const Color(0xFFEFF7EB);
    final bubbleBorder = dark
        ? const Color(0xFF35533B)
        : const Color(0xFFC5DFB9);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (options.length > 1)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Modelo anterior',
                    onPressed: () => _stepOption(
                      options.length,
                      -1,
                      currentSafeIndex: safeIndex,
                      templateText: templateText,
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                Flexible(
                  child: Text(
                    'Modelo ${safeIndex + 1} de ${options.length} • ${current.title}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (options.length > 1)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Próximo modelo',
                    onPressed: () => _stepOption(
                      options.length,
                      1,
                      currentSafeIndex: safeIndex,
                      templateText: templateText,
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
              ],
            ),
            if (options.length > 1)
              ActionChip(
                avatar: const Icon(Icons.autorenew_rounded, size: 17),
                label: const Text('Outro jeito de falar'),
                onPressed: () => _stepOption(
                  options.length,
                  1,
                  currentSafeIndex: safeIndex,
                  templateText: templateText,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: bubbleBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: bubbleBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WhatsAppIcon(
                          size: 17,
                          color: dark
                              ? const Color(0xFF7AD88B)
                              : const Color(0xFF1F7A36),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _editing
                                ? 'Editando mensagem'
                                : hasEdited
                                ? 'Prévia (texto ajustado por você)'
                                : 'Prévia no WhatsApp',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: dark
                                  ? const Color(0xFF9EE4AA)
                                  : const Color(0xFF1F6E32),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (current.isCustom) const Tag('Meu modelo'),
                  ],
                ),
                const SizedBox(height: 12),
                if (_editing)
                  TextField(
                    controller: _textController,
                    focusNode: _focusNode,
                    minLines: 5,
                    maxLines: 14,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      fillColor: scheme.surfaceContainerLow,
                      helperText: 'Use *palavra* para negrito e _palavra_ para itálico.',
                    ),
                    onChanged: (_) => setState(() {}),
                  )
                else
                  Semantics(
                    button: true,
                    label: 'Toque para editar o texto da mensagem',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _startEditing(activeText),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: RichText(
                          text: buildWhatsAppTextSpan(
                            activeText,
                            theme.textTheme.bodyLarge?.copyWith(height: 1.42),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_editing)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(44, 38),
                        ),
                        onPressed: () => _finishEditing(templateText),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Ver prévia'),
                      )
                    else
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(44, 38),
                        ),
                        onPressed: () => _startEditing(activeText),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Editar texto'),
                      ),
                    TextButton.icon(
                      onPressed: () => _copyText(activeText),
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('Copiar'),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _saveCurrentAsCustom(activeTopic, activeText),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text('Salvar modelo'),
                    ),
                    if (hasEdited)
                      TextButton.icon(
                        onPressed: () => _restoreTemplate(templateText),
                        icon: const Icon(Icons.restart_alt_rounded, size: 18),
                        label: const Text('Restaurar original'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final client = clients.clients.firstWhereOrNull(
      (c) => c.id == widget.clientId,
    );
    if (client == null) return const Scaffold();

    final ctx = _wpp.buildContext(
      client,
      preferredPackageId: widget.preferredPackageId,
    );
    final voice = _wpp.voice.value;
    final customTemplates = _wpp.templates.toList();
    final recommended = ctx.recommendedTopic;
    final activeTopic = _topic ?? widget.initialTopic ?? recommended;
    final options = WhatsAppCopyBank.optionsForTopic(
      activeTopic,
      ctx,
      voice,
      customTemplates: customTemplates,
    );
    final safeIndex = options.isEmpty
        ? 0
        : _optionIndex.clamp(0, options.length - 1);
    final templateText = options.isEmpty ? '' : options[safeIndex].body;
    final activeText = options.isEmpty
        ? ''
        : (_customEditedText ?? templateText);

    return UnsavedGuard(
      changed: () => _hasUnsentEdits(templateText),
      saving: _sending,
      child: Scaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Mensagem'),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => openPage(context, const WhatsAppTemplatesPage()),
              icon: const Icon(Icons.bookmarks_outlined, size: 20),
              label: const Text('Modelos'),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: Content(
          width: 600,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _clientHeader(context, client, ctx),
                const SizedBox(height: 16),
                _voiceSelector(
                  context,
                  voice,
                  ctx.cleanBrandName,
                  templateText,
                ),
                const SizedBox(height: 18),
                _topicSelector(
                  context,
                  activeTopic,
                  recommended,
                  customTemplates.length,
                  templateText,
                ),
                const SizedBox(height: 18),
                _messageBubbleSection(
                  context,
                  activeTopic: activeTopic,
                  options: options,
                  safeIndex: safeIndex,
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: options.isEmpty
            ? null
            : BottomAction(
                child: FilledButton.icon(
                  onPressed: _sending ? null : () => _send(client, activeText),
                  icon: WhatsAppIcon(
                    size: 20,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                  label: Text(
                    _sending ? 'Abrindo WhatsApp…' : 'Abrir no WhatsApp',
                  ),
                ),
              ),
      ),
    );
  });
}
