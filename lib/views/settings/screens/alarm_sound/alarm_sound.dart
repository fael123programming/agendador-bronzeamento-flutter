import 'dart:async';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';

class AlarmSoundPage extends StatefulWidget {
  const AlarmSoundPage({super.key});

  @override
  State<AlarmSoundPage> createState() => _AlarmSoundPageState();
}

class _AlarmSoundPageState extends State<AlarmSoundPage> {
  static const _defaultKey = '_default';

  bool loading = true;
  bool saving = false;
  String? loadError;
  AlarmSoundCatalog catalog = const AlarmSoundCatalog(items: []);
  String? selectedUri;
  String category = 'alarm';
  String search = '';
  String? playingKey;
  int _previewGeneration = 0;

  @override
  void initState() {
    super.initState();
    NotificationService.addPreviewEndedListener(_handlePreviewEnded);
    _load();
  }

  @override
  void dispose() {
    NotificationService.removePreviewEndedListener(_handlePreviewEnded);
    if (playingKey != null || _previewGeneration > 0) {
      unawaited(NotificationService.stopAlarmPreview());
    }
    super.dispose();
  }

  void _handlePreviewEnded() {
    if (mounted && playingKey != null) {
      setState(() => playingKey = null);
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final loaded = await NotificationService.listAlarmSounds();
      if (!mounted) return;
      final hasAlarms = loaded.items.any((i) => i.category == 'alarm');
      final hasNotifications = loaded.items.any(
        (i) => i.category == 'notification',
      );
      String initialCategory = 'alarm';
      if (loaded.selectedUri != null) {
        final match = loaded.items
            .where((i) => i.uri == loaded.selectedUri)
            .firstOrNull;
        if (match != null) {
          initialCategory = match.category;
        }
      } else if (!hasAlarms && hasNotifications) {
        initialCategory = 'notification';
      }
      setState(() {
        catalog = loaded;
        selectedUri = loaded.selectedUri;
        category = initialCategory;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        loadError = 'Não foi possível carregar os toques disponíveis.';
      });
    }
  }

  Future<void> _stopSample() async {
    _previewGeneration++;
    if (playingKey != null) {
      setState(() => playingKey = null);
    }
    await NotificationService.stopAlarmPreview();
  }

  Future<void> _playSample(String? uri, {bool toggleIfSame = true}) async {
    final key = uri ?? _defaultKey;
    if (toggleIfSame && playingKey == key) {
      await _stopSample();
      return;
    }
    final generation = ++_previewGeneration;
    try {
      final started = await NotificationService.previewAlarmSound(
        uri: uri,
        useSaved: false,
      );
      if (!mounted || generation != _previewGeneration) {
        if (started && !mounted) {
          unawaited(NotificationService.stopAlarmPreview());
        }
        return;
      }
      if (started) {
        setState(() => playingKey = key);
      } else {
        setState(() => playingKey = null);
        message(context, 'Não foi possível reproduzir esta amostra.');
      }
    } catch (_) {
      if (mounted && generation == _previewGeneration) {
        setState(() => playingKey = null);
        message(context, 'Não foi possível reproduzir esta amostra.');
      }
    }
  }

  Future<void> _selectAndPreview(String? uri) async {
    if (saving) return;
    final key = uri ?? _defaultKey;
    final alreadySelectedAndPlaying =
        selectedUri == uri && playingKey == key;
    setState(() => selectedUri = uri);
    await _playSample(uri, toggleIfSame: alreadySelectedAndPlaying);
  }

  Future<void> _save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await _stopSample();
      final updated = await NotificationService.setAlarmSound(selectedUri);
      if (!mounted) return;
      message(context, 'Toque do alarme atualizado.');
      Navigator.pop(context, updated);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      message(context, 'Não foi possível salvar o toque do alarme.');
    }
  }

  String get _selectedTitle {
    if (selectedUri == null) {
      final name = catalog.defaultTitle;
      return name == null
          ? 'Padrão do alarme do celular'
          : 'Padrão do alarme ($name)';
    }
    for (final item in catalog.items) {
      if (item.uri == selectedUri) return item.title;
    }
    return 'Toque personalizado';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasAlarms = catalog.items.any((i) => i.category == 'alarm');
    final hasNotifications = catalog.items.any(
      (i) => i.category == 'notification',
    );
    final showCategories = hasAlarms && hasNotifications;
    final query = search.trim().toLowerCase();
    final filtered = catalog.items.where((item) {
      if (query.isEmpty) {
        return !showCategories || item.category == category;
      }
      return item.title.toLowerCase().contains(query);
    }).toList();
    final showDefault =
        query.isEmpty ||
        'padrão do alarme do celular'.contains(query) ||
        (catalog.defaultTitle?.toLowerCase().contains(query) ?? false);

    Widget soundTile({
      required String? uri,
      required String title,
      String? subtitle,
    }) {
      final key = uri ?? _defaultKey;
      final selected = selectedUri == uri;
      final playing = playingKey == key;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          clipBehavior: Clip.antiAlias,
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.55)
              : null,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
            leading: Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            title: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: selected ? scheme.onPrimaryContainer : null,
              ),
            ),
            subtitle: playing
                ? Text(
                    'Reproduzindo amostra…',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : subtitle != null
                ? Text(subtitle)
                : null,
            trailing: playing
                ? IconButton.filledTonal(
                    tooltip: 'Parar amostra',
                    onPressed: saving ? null : _stopSample,
                    icon: const Icon(Icons.stop_rounded),
                  )
                : IconButton(
                    tooltip: 'Ouvir amostra',
                    onPressed: saving
                        ? null
                        : () => _playSample(uri, toggleIfSame: false),
                    icon: const Icon(Icons.volume_up_outlined),
                  ),
            onTap: () => _selectAndPreview(uri),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !saving,
      child: Scaffold(
      appBar: AppBar(title: const Text('Toque do alarme')),
      body: Content(
        width: 540,
        child: loading
            ? const LinearProgressIndicator()
            : loadError != null
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  EmptyView(
                    Icons.alarm_off_outlined,
                    'Não foi possível listar os toques',
                    loadError!,
                    action: FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Escolha o toque dentro do app e toque em qualquer opção para ouvir a amostra no volume de alarme.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (showCategories) ...[
                          const SizedBox(height: 14),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            expandedInsets: EdgeInsets.zero,
                            segments: const [
                              ButtonSegment(
                                value: 'alarm',
                                label: Text('Alarmes'),
                                icon: Icon(Icons.alarm_outlined, size: 18),
                              ),
                              ButtonSegment(
                                value: 'notification',
                                label: Text('Notificações'),
                                icon: Icon(
                                  Icons.notifications_none_rounded,
                                  size: 18,
                                ),
                              ),
                            ],
                            selected: {category},
                            onSelectionChanged: (choice) =>
                                setState(() => category = choice.single),
                          ),
                        ],
                        if (catalog.items.length > 6) ...[
                          const SizedBox(height: 12),
                          TextField(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search_rounded),
                              hintText: 'Buscar toque',
                              isDense: true,
                            ),
                            onChanged: (text) => setState(() => search = text),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                      children: [
                        if (showDefault)
                          soundTile(
                            uri: null,
                            title: 'Padrão do alarme do celular',
                            subtitle: catalog.defaultTitle != null
                                ? 'Atual: ${catalog.defaultTitle}'
                                : 'Usa o toque padrão configurado no Android',
                          ),
                        for (final item in filtered)
                          soundTile(
                            uri: item.uri,
                            title: item.title,
                            subtitle: query.isNotEmpty && showCategories
                                ? (item.category == 'notification'
                                      ? 'Notificação'
                                      : 'Alarme')
                                : null,
                          ),
                        if (!showDefault && filtered.isEmpty)
                          const EmptyView(
                            Icons.search_off_rounded,
                            'Nenhum toque encontrado',
                            'Tente outro termo na busca.',
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: loading || loadError != null
          ? null
          : Material(
              color: scheme.surfaceContainerLow,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Divider(),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Selecionado: $_selectedTitle',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: saving ? null : _save,
                                icon: const Icon(Icons.check_rounded),
                                label: Text(
                                  saving ? 'Salvando…' : 'Salvar toque',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}
