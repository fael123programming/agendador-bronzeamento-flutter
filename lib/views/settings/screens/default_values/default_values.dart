import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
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
  late final Config? initial = controller.current.value;
  late Config? draft = initial;
  bool saving = false;

  bool get _changed =>
      !widget.first && draft?.toMap().toString() != initial?.toMap().toString();

  Future<void> save() async {
    if (saving || !validateForm(form) || draft == null) return;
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
        closePage<void>(context);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      message(context, 'Não foi possível salvar os valores.');
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    changed: () => _changed,
    saving: saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Tempos e preço')),
      body: Content(
        width: 540,
        child: Form(
          key: form,
          // Mantém os campos validados mesmo fora da área visível.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Estes valores já vêm preenchidos ao iniciar uma maca. Você pode ajustá-los a cada atendimento.',
                ),
                const SizedBox(height: 24),
                SessionFields(
                  initial: initial,
                  onChanged: (config) => setState(() => draft = config),
                ),
                if (!widget.first &&
                    Get.isRegistered<TurnPresetController>()) ...[
                  const SizedBox(height: 16),
                  const _PresetsCard(),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomAction(
        child: FilledButton.icon(
          onPressed: saving ? null : save,
          icon: const Icon(Icons.check_rounded),
          label: Text(widget.first ? 'Começar' : 'Salvar valores'),
        ),
      ),
    ),
  );
}

class _PresetsCard extends StatelessWidget {
  const _PresetsCard();

  @override
  Widget build(BuildContext context) => Obx(() {
    final presets = Get.find<TurnPresetController>();
    String list(TurnPresetKind kind) {
      final items = presets.forKind(kind);
      return items.isEmpty
          ? 'nenhuma'
          : items.map((p) => formatCompactTurnDuration(p.seconds)).join(', ');
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(
          Icons.timer_outlined,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: const Text('Opções de tempo'),
        subtitle: Text(
          'Maca: ${list(TurnPresetKind.maca)}\nCadeira: ${list(TurnPresetKind.cadeira)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openPage(context, const TurnPresetsPage()),
      ),
    );
  });
}
