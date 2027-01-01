import 'dart:async';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/settings/screens/about/about.dart';
import 'package:agendador_bronzeamento/views/settings/screens/alarm_sound/alarm_sound.dart';
import 'package:agendador_bronzeamento/views/settings/screens/database/database.dart';
import 'package:agendador_bronzeamento/views/settings/screens/default_values/default_values.dart';
import 'package:agendador_bronzeamento/views/update_sheet.dart';
import 'package:agendador_bronzeamento/views/whatsapp/whatsapp_templates_page.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> with WidgetsBindingObserver {
  AlarmSound sound = const AlarmSound(custom: false);
  bool previewing = false;
  bool togglingPreview = false;
  bool openingPicker = false;

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_isAndroid) return;
    WidgetsBinding.instance.addObserver(this);
    NotificationService.addPreviewEndedListener(_handlePreviewEnded);
    _loadSound();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Outra tela por cima, inclusive as macas abertas pelo aviso do alarme.
    if (previewing && !(ModalRoute.of(context)?.isCurrent ?? true)) {
      previewing = false;
      unawaited(NotificationService.stopAlarmPreview());
    }
  }

  @override
  void dispose() {
    if (_isAndroid) {
      WidgetsBinding.instance.removeObserver(this);
      NotificationService.removePreviewEndedListener(_handlePreviewEnded);
      if (previewing) unawaited(NotificationService.stopAlarmPreview());
    }
    super.dispose();
  }

  void _handlePreviewEnded() {
    if (mounted && previewing) setState(() => previewing = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadSound();
  }

  Future<void> _loadSound() async {
    try {
      final current = await NotificationService.alarmSound();
      if (mounted) setState(() => sound = current);
    } catch (_) {
      // Mantém o rótulo padrão caso o aparelho não forneça o título do toque.
    }
  }

  Future<void> _openAlarmSoundPicker() async {
    if (openingPicker) return;
    setState(() {
      openingPicker = true;
      previewing = false;
    });
    await NotificationService.stopAlarmPreview();
    if (!mounted) return;
    try {
      final chosen = await openPage<AlarmSound>(
        context,
        const AlarmSoundPage(),
      );
      if (!mounted) return;
      if (chosen != null) {
        setState(() => sound = chosen);
      } else {
        unawaited(_loadSound());
      }
    } finally {
      if (mounted) setState(() => openingPicker = false);
    }
  }

  Future<void> _togglePreview() async {
    if (togglingPreview || openingPicker) return;
    if (previewing) {
      setState(() => previewing = false);
      await NotificationService.stopAlarmPreview();
      return;
    }
    togglingPreview = true;
    try {
      final started = await NotificationService.previewAlarmSound();
      if (!mounted ||
          openingPicker ||
          !(ModalRoute.of(context)?.isCurrent ?? true)) {
        if (started) unawaited(NotificationService.stopAlarmPreview());
        return;
      }
      if (started) {
        setState(() => previewing = true);
      } else {
        message(context, 'Não foi possível reproduzir o toque.');
      }
    } catch (_) {
      if (mounted) message(context, 'Não foi possível reproduzir o toque.');
    } finally {
      togglingPreview = false;
    }
  }

  Future<void> _checkAlerts() async {
    final timers = Get.find<TimerController>();
    await timers.reconcile(request: true, rearm: true);
    if (!mounted) return;
    message(
      context,
      timers.warning.value ??
          'Alertas habilitados. Confira também o volume do celular.',
    );
  }

  Future<void> _checkUpdate(UpdateController updater) async {
    if (updater.checking.value) return;
    final result = await updater.check();
    if (!mounted) return;
    switch (result) {
      case UpdateCheckResult.available:
        await showUpdateDialog(context);
      case UpdateCheckResult.upToDate:
        message(context, 'Você já está na versão mais recente.');
      case UpdateCheckResult.nonePublished:
        message(context, 'Nenhuma atualização publicada ainda.');
      case UpdateCheckResult.failed:
        message(
          context,
          'Não foi possível verificar atualizações. Confira a internet.',
        );
      case UpdateCheckResult.unsupported:
        message(context, 'Atualização direta disponível apenas no Android.');
    }
  }

  Widget _updates(UpdateController updater) => Obx(() {
    final release = updater.available.value;
    final current = updater.installed.value;
    final checking = updater.checking.value;
    return _Option(
      Icons.system_update_outlined,
      'Atualizações do app',
      checking
          ? 'Verificando no GitHub…'
          : release != null
          ? 'Nova versão ${release.version} disponível'
          : current != null && current.version.isNotEmpty
          ? 'Versão ${current.version}  •  Verificar no GitHub'
          : 'Verificar se há nova versão no GitHub',
      () => _checkUpdate(updater),
      trailing: checking
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : release != null
          ? const Badge(child: Icon(Icons.chevron_right))
          : null,
    );
  });

  @override
  Widget build(BuildContext context) {
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Content(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            _Group('Atendimento', [
              Obx(() {
                final config = Get.find<ConfigController>().current.value;
                return _Option(
                  Icons.tune_rounded,
                  'Tempos e preço',
                  config == null
                      ? 'Definir os valores usados em cada maca'
                      : '${sessionSummary(config)}  •  ${money(config.price)}',
                  () => openPage(context, const DefaultValues()),
                );
              }),
              if (isAndroid)
                _Option(
                  Icons.alarm_outlined,
                  'Toque do alarme',
                  sound.label,
                  _openAlarmSoundPicker,
                  trailing: IconButton(
                    tooltip: previewing ? 'Parar prévia' : 'Testar toque',
                    onPressed: openingPicker ? null : _togglePreview,
                    icon: Icon(
                      previewing
                          ? Icons.stop_rounded
                          : Icons.volume_up_outlined,
                    ),
                  ),
                ),
              _Option(
                Icons.notifications_active_outlined,
                'Alertas das macas',
                'Conferir as permissões e reagendar os alertas',
                _checkAlerts,
                trailing: TextButton(
                  onPressed: _checkAlerts,
                  child: const Text('Verificar'),
                ),
              ),
              Obx(() {
                final wpp = ensureWhatsAppController();
                final count = wpp.templates.length;
                final modelsLabel = count == 0
                    ? '80 modelos prontos'
                    : count == 1
                    ? '1 modelo seu + 80 prontos'
                    : '$count modelos seus + 80 prontos';
                return _Option(
                  Icons.chat_outlined,
                  'Mensagens do WhatsApp',
                  '${wpp.voice.value.label}  •  $modelsLabel',
                  () => openPage(context, const WhatsAppTemplatesPage()),
                );
              }),
            ]),
            _Group('Dados', [
              _Option(
                Icons.storage_outlined,
                'Backup',
                'Exportar, importar e limpar histórico',
                () => openPage(context, const Database()),
              ),
            ]),
            _Group('Aplicativo', [
              if (isAndroid && Get.isRegistered<UpdateController>())
                _updates(Get.find<UpdateController>()),
              _Option(
                Icons.info_outline_rounded,
                'Sobre',
                'Políticas e contato',
                () => openPage(context, const About()),
              ),
            ]),
          ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.options);
  final String title;
  final List<Widget> options;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, option) in options.indexed) ...[
              if (i > 0) const Divider(),
              option,
            ],
          ],
        ),
      ),
    ],
  );
}

class _Option extends StatelessWidget {
  const _Option(
    this.icon,
    this.title,
    this.detail,
    this.onTap, {
    this.trailing,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title),
    subtitle: Text(detail),
    trailing: trailing ?? const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

/// Entrada dos ajustes, igual em todas as abas. O selo avisa de nova versão.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.rail = false});
  final bool rail;

  @override
  Widget build(BuildContext context) {
    // Na tela larga, os ajustes ficam na barra lateral. Nas macas abertas pelo
    // aviso do alarme, por cima de outra tela, a única saída é voltar.
    if (!rail &&
        (usesRail(context) || !(ModalRoute.of(context)?.isFirst ?? true))) {
      return const SizedBox.shrink();
    }
    void open() => openPage(context, const Settings());
    Widget icon = const Icon(Icons.settings_outlined);
    if (Get.isRegistered<UpdateController>()) {
      final updater = Get.find<UpdateController>();
      icon = Obx(
        () => Badge(
          isLabelVisible: updater.available.value != null,
          child: const Icon(Icons.settings_outlined),
        ),
      );
    }
    if (!rail) {
      return IconButton(tooltip: 'Ajustes', onPressed: open, icon: icon);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              icon,
              const SizedBox(height: 4),
              Text('Ajustes', style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}
