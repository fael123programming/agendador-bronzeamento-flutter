import 'dart:async';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/marketing/weekly_gallery_page.dart';
import 'package:agendador_bronzeamento/views/settings/screens/about/about.dart';
import 'package:agendador_bronzeamento/views/settings/screens/alarm_sound/alarm_sound.dart';
import 'package:agendador_bronzeamento/views/settings/screens/database/database.dart';
import 'package:agendador_bronzeamento/views/settings/screens/default_values/default_values.dart';
import 'package:agendador_bronzeamento/views/settings/screens/turn_presets/turn_presets.dart';
import 'package:agendador_bronzeamento/views/update_sheet.dart';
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
  Worker? _tabWorker;

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_isAndroid) return;
    WidgetsBinding.instance.addObserver(this);
    NotificationService.addPreviewEndedListener(_handlePreviewEnded);
    if (Get.isRegistered<HomeController>()) {
      final home = Get.find<HomeController>();
      _tabWorker = ever<int>(home.index, (tab) {
        if (tab == 4) {
          _loadSound();
        } else if (previewing) {
          setState(() => previewing = false);
          unawaited(NotificationService.stopAlarmPreview());
        }
      });
    }
    _loadSound();
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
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
      final onSettings =
          !Get.isRegistered<HomeController>() ||
          Get.find<HomeController>().index.value == 4;
      if (!mounted || openingPicker || !onSettings) {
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

  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    Widget option(
      IconData icon,
      String title,
      String detail,
      VoidCallback onTap, {
      Widget? trailing,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
          title: Text(title),
          subtitle: Text(detail),
          trailing: trailing ?? const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Content(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Obx(() {
              final config = Get.find<ConfigController>().current.value!;
              final summary = config.uniformDuration
                  ? '${config.turnArounds} × ${durationText(config.seconds)}'
                  : '${config.turnArounds} viradas (${durationText(config.totalPlannedSeconds)})';
              return option(
                Icons.tune_rounded,
                'Valores padrão',
                '$summary  •  ${money(config.price)}',
                () => openPage(context, const DefaultValues()),
              );
            }),
            if (Get.isRegistered<TurnPresetController>())
              Obx(() {
                final controller = Get.find<TurnPresetController>();
                final maca = controller.forKind(TurnPresetKind.maca);
                final chair = controller.forKind(TurnPresetKind.cadeira);
                String formatList(List<TurnPreset> items) => items
                    .take(3)
                    .map((p) => formatCompactTurnDuration(p.seconds))
                    .join(', ');
                final parts = [
                  if (maca.isNotEmpty) 'Maca: ${formatList(maca)}',
                  if (chair.isNotEmpty) 'Cadeira: ${formatList(chair)}',
                ];
                final detail = parts.isEmpty
                    ? 'Nenhuma opção cadastrada'
                    : parts.join('  •  ');
                return option(
                  Icons.timer_outlined,
                  'Opções de virada',
                  detail,
                  () => openPage(context, const TurnPresetsPage()),
                );
              }),
            if (isAndroid)
              option(
                Icons.alarm_outlined,
                'Toque do alarme',
                sound.label,
                _openAlarmSoundPicker,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: previewing ? 'Parar prévia' : 'Testar toque',
                      onPressed: openingPicker ? null : _togglePreview,
                      icon: Icon(
                        previewing
                            ? Icons.stop_rounded
                            : Icons.volume_up_outlined,
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            option(
              Icons.campaign_outlined,
              'Galeria de anúncios',
              'Artes semanais para Instagram, WhatsApp e Facebook',
              () => openPage(context, const WeeklyGalleryPage()),
            ),
            option(
              Icons.notifications_active_outlined,
              'Alertas das macas',
              'Verificar permissões e reagendar viradas em andamento',
              () async {
                await timers.reconcile(request: true, rearm: true);
                if (context.mounted) {
                  message(
                    context,
                    timers.warning.value ??
                        'Alertas habilitados. Confira também o volume do celular.',
                  );
                }
              },
            ),
            option(
              Icons.storage_outlined,
              'Base de dados',
              'Importar, exportar e limpar histórico',
              () => openPage(context, const Database()),
            ),
            if (isAndroid && Get.isRegistered<UpdateController>())
              Obx(() {
                final updater = Get.find<UpdateController>();
                final release = updater.available.value;
                final current = updater.installed.value;
                final checking = updater.checking.value;
                final detail = checking
                    ? 'Verificando no GitHub…'
                    : release != null
                    ? 'Nova versão ${release.version} disponível'
                    : current != null && current.version.isNotEmpty
                    ? 'Versão ${current.version}  •  Verificar no GitHub'
                    : 'Verificar se há nova versão no GitHub';
                return option(
                  Icons.system_update_outlined,
                  'Atualizações do app',
                  detail,
                  () async {
                    if (checking) return;
                    final result = await updater.check();
                    if (!context.mounted) return;
                    switch (result) {
                      case UpdateCheckResult.available:
                        await showUpdateDialog(context);
                      case UpdateCheckResult.upToDate:
                        message(context, 'Você já está na versão mais recente.');
                      case UpdateCheckResult.nonePublished:
                        message(
                          context,
                          'Nenhuma atualização publicada ainda.',
                        );
                      case UpdateCheckResult.failed:
                        message(
                          context,
                          'Não foi possível verificar atualizações. Confira a internet.',
                        );
                      case UpdateCheckResult.unsupported:
                        message(
                          context,
                          'Atualização direta disponível apenas no Android.',
                        );
                    }
                  },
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
              }),
            option(
              Icons.info_outline_rounded,
              'Sobre',
              'Políticas e contato',
              () => openPage(context, const About()),
            ),
          ],
        ),
      ),
    );
  }
}
