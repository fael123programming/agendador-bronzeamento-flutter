import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/settings/screens/about/about.dart';
import 'package:agendador_bronzeamento/views/settings/screens/database/database.dart';
import 'package:agendador_bronzeamento/views/settings/screens/default_values/default_values.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Settings extends StatelessWidget {
  const Settings({super.key});
  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    Widget option(
      IconData icon,
      String title,
      String detail,
      VoidCallback onTap,
    ) => Padding(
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
          trailing: const Icon(Icons.chevron_right),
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
              return option(
                Icons.tune_rounded,
                'Valores padrão',
                '${config.turnArounds} × ${durationText(config.seconds)}  •  ${money(config.price)}',
                () => openPage(context, const DefaultValues()),
              );
            }),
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
