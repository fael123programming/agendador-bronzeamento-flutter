import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class Database extends StatefulWidget {
  const Database({super.key});
  @override
  State<Database> createState() => _DatabaseState();
}

class _DatabaseState extends State<Database> {
  final history = Get.find<BronzeController>();
  bool working = false;

  Future<void> run(Future<void> Function() task) async {
    if (working) return;
    setState(() => working = true);
    try {
      await task();
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Não foi possível concluir a operação. Confira o arquivo e tente de novo.',
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> restore() async {
    if (Get.find<TimerController>().sessions.isNotEmpty) {
      message(context, 'Salve ou cancele as macas em uso antes de importar um backup.');
      return;
    }
    final result = await FilePicker.platform.pickFiles();
    final file = result?.files.single;
    if (file?.path == null || !mounted) return;
    if (!await confirm(
      context,
      'Substituir os dados?',
      'O arquivo ${file!.name} substituirá todas as clientes, bronzes e configurações. Esta ação é permanente.',
      'Importar',
      destructive: true,
    )) {
      return;
    }
    await DatabaseHelper().importFrom(file.path!);
    await Get.find<ConfigController>().fetch();
    if (Get.isRegistered<TurnPresetController>()) {
      await Get.find<TurnPresetController>().fetch();
    }
    if (Get.isRegistered<PackageController>()) {
      await Get.find<PackageController>().fetch();
    }
    if (Get.isRegistered<AdController>()) {
      await Get.find<AdController>().init();
    }
    if (Get.isRegistered<WhatsAppController>()) {
      await Get.find<WhatsAppController>().init();
    }
    await Get.find<ClientController>().fetch();
    await history.fetch();
    if (mounted) message(context, 'Backup importado.');
  }

  Future<void> export() async {
    if (!await confirm(
      context,
      'Exportar backup?',
      'O arquivo contém dados pessoais, fotos, observações e bronzes salvos. Guarde-o em um local seguro. As macas em andamento ficam neste aparelho.',
      'Exportar',
    )) {
      return;
    }
    final dir = await (await getTemporaryDirectory()).createTemp('bronze_');
    try {
      final file = path.join(dir.path, 'base_de_dados.db');
      await DatabaseHelper().exportTo(file);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox;
      await Share.shareXFiles([
        XFile(file),
      ], sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size);
    } finally {
      await dir.delete(recursive: true);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !working,
    child: Scaffold(
      appBar: AppBar(title: const Text('Backup')),
      body: Content(
        child: Obx(() {
          final years =
              history.bronzes.map((b) => b.timestamp.year).toSet().toList()
                ..sort();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (working) const LinearProgressIndicator(),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.file_upload_outlined),
                      title: const Text('Exportar backup'),
                      subtitle: const Text(
                        'Salvar uma cópia dos dados deste aparelho',
                      ),
                      onTap: working ? null : () => run(export),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.file_download_outlined),
                      title: const Text('Importar backup'),
                      subtitle: const Text(
                        'Substituir os dados por um arquivo .db',
                      ),
                      onTap: working ? null : () => run(restore),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (years.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text('Limpar bronzes de ${years.first}'),
                    subtitle: const Text(
                      'Apagar o ano mais antigo do histórico',
                    ),
                    onTap: working
                        ? null
                        : () => run(() async {
                            final year = years.first;
                            if (await confirm(
                              context,
                              'Apagar bronzes de $year?',
                              'Esta ação é permanente e também apaga os pacotes iniciados e concluídos em $year, com a receita deles. Os cadastros das clientes serão mantidos.',
                              'Apagar',
                              destructive: true,
                            )) {
                              await history.deleteBronzesOfYear(year);
                              if (context.mounted) {
                                message(context, 'Histórico de $year apagado.');
                              }
                            }
                          }),
                  ),
                ),
            ],
          );
        }),
      ),
    ),
  );
}
