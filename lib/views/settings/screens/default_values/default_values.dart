import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/settings/screens/turn_presets/turn_presets.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DefaultValues extends StatefulWidget {
  const DefaultValues({super.key, this.first = false});
  final bool first;
  @override
  State<DefaultValues> createState() => _DefaultValuesState();
}

class _DefaultValuesState extends State<DefaultValues> {
  final form = GlobalKey<FormState>();
  final controller = Get.find<ConfigController>();
  late Config? draft = controller.current.value;
  bool saving = false;

  Future<void> save() async {
    if (saving || !form.currentState!.validate() || draft == null) return;
    setState(() => saving = true);
    try {
      await controller.save(draft!);
      if (!mounted) return;
      if (widget.first) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const Home()),
          (_) => false,
        );
      } else {
        Navigator.pop(context);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      message(context, 'Não foi possível salvar os valores.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Valores padrão')),
    body: Content(
      width: 540,
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Estes valores aparecem ao iniciar uma maca. Você pode ajustá-los a cada atendimento.',
            ),
            const SizedBox(height: 28),
            SessionFields(
              initial: controller.current.value,
              onChanged: (config) => draft = config,
              onManagePresets: widget.first
                  ? null
                  : () => openPage(context, const TurnPresetsPage()),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: saving ? null : save,
              icon: const Icon(Icons.check_rounded),
              label: Text(widget.first ? 'Começar' : 'Salvar valores'),
            ),
          ],
        ),
      ),
    ),
  );
}
