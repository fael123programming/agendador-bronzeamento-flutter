import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<UpdateController>()) return const SizedBox.shrink();
    final updater = Get.find<UpdateController>();
    final theme = Theme.of(context);
    return Obx(() {
      final release = updater.available.value;
      if (release == null || updater.dismissed.value) {
        return const SizedBox.shrink();
      }
      final firstLine = release.notes
          .split('\n')
          .map((line) => line.trim())
          .firstWhere((line) => line.isNotEmpty, orElse: () => '');
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Card(
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.system_update_outlined,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nova versão ${release.version} disponível',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            firstLine.isEmpty
                                ? 'Atualize sem apagar seus dados.'
                                : firstLine,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dispensar aviso',
                      visualDensity: VisualDensity.compact,
                      onPressed: updater.dismiss,
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => showUpdateDialog(context),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Atualizar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

Future<void> showUpdateDialog(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _UpdateDialog(),
);

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog();
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog>
    with WidgetsBindingObserver {
  final updater = Get.find<UpdateController>();
  bool? canInstall;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!updater.busy) updater.error.value = null;
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final allowed = await updater.canInstall();
    if (mounted) setState(() => canInstall = allowed);
  }

  Future<void> _startUpdate() async {
    final allowed = await updater.canInstall();
    if (!mounted) return;
    if (!allowed) {
      setState(() => canInstall = false);
      try {
        await updater.openInstallSettings();
      } catch (_) {
        updater.error.value =
            'Abra os ajustes do Android e permita “Instalar apps desconhecidos” para o Fabi Bronze.';
      }
      return;
    }
    setState(() => canInstall = true);
    final launched = await updater.downloadAndInstall();
    if (launched && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Obx(() {
      final hasActiveBeds =
          Get.isRegistered<TimerController>() &&
          Get.find<TimerController>().sessions.isNotEmpty;
      final release = updater.available.value;
      final installed = updater.installed.value;
      final asset = updater.matchingApk;
      final busy = updater.busy;
      final err = updater.error.value;
      final progress = updater.progress.value;

      if (release == null || asset == null) {
        return AlertDialog(
          title: const Text('Atualização'),
          content: const Text('Você já está na versão mais recente.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar'),
            ),
          ],
        );
      }

      return PopScope(
        canPop: !busy,
        child: AlertDialog(
          scrollable: true,
          title: Text('Atualizar para ${release.version}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                installed == null
                    ? 'Tamanho do download: ${formatMegabytes(asset.size)}'
                    : 'Versão atual: ${installed.version}  •  Download: ${formatMegabytes(asset.size)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (release.notes.isNotEmpty) ...[
                Text(release.notes, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
              ],
              Text(
                'Seus cadastros, fotos, histórico e toque do alarme são mantidos.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.tertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasActiveBeds) ...[
                const SizedBox(height: 10),
                Text(
                  'Há macas em andamento. O app será reiniciado ao instalar; se preferir, aguarde concluir primeiro.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              if (canInstall == false && !busy) ...[
                const SizedBox(height: 10),
                Text(
                  'Na primeira atualização, autorize o Fabi Bronze em “Instalar apps desconhecidos” e volte para continuar.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (busy) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: updater.verifying.value ? null : progress,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 8),
                Text(
                  updater.verifying.value
                      ? 'Verificando arquivo…'
                      : '${((progress ?? 0) * 100).round()}%  •  ${formatMegabytes(updater.downloadedBytes.value)} de ${formatMegabytes(updater.totalBytes.value)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (err != null && !busy) ...[
                const SizedBox(height: 12),
                Text(
                  err,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            if (busy)
              TextButton(
                onPressed: updater.downloading.value
                    ? updater.cancelDownload
                    : null,
                child: const Text('Cancelar'),
              )
            else ...[
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Depois'),
              ),
              FilledButton(
                onPressed: _startUpdate,
                child: Text(
                  canInstall == false
                      ? 'Permitir instalação'
                      : 'Baixar e atualizar',
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}
