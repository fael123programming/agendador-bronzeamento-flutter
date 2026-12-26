import 'dart:typed_data';
import 'package:agendador_bronzeamento/database/exceptions/unique_constraint_exception.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/clients/widgets/phone_number_input/br_phone_number_formatter.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

/// Cadastro e edição. Ao fechar, devolve a cliente salva.
class ClientDetails extends StatefulWidget {
  const ClientDetails({super.key, this.client, this.name = ''});
  final Client? client;

  /// Nome já digitado numa busca, para não escrever de novo.
  final String name;
  @override
  State<ClientDetails> createState() => _ClientDetailsState();
}

class _ClientDetailsState extends State<ClientDetails> {
  final clients = Get.find<ClientController>();
  final form = GlobalKey<FormState>();
  late String name = widget.client?.name ?? widget.name;
  late String phone = widget.client?.phoneNumber ?? '';
  late String notes = widget.client?.observations ?? '';
  late Uint8List? picture = widget.client?.picture;
  bool saving = false;

  bool get _changed {
    final old = widget.client;
    return name.trim() != (old?.name ?? widget.name).trim() ||
        phone != (old?.phoneNumber ?? '') ||
        notes.trim() != (old?.observations ?? '').trim() ||
        picture != old?.picture;
  }

  Future<void> photo() async {
    final option = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Galeria'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Câmera'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            if (picture != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remover foto'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || option == null) return;
    if (option == 'remove') {
      setState(() => picture = null);
      return;
    }
    try {
      final file = await ImagePicker().pickImage(
        source: option == 'gallery' ? ImageSource.gallery : ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 75,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => picture = bytes);
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Não foi possível carregar a foto. Confira as permissões.',
        );
      }
    }
  }

  Future<void> save({bool remove = false}) async {
    if (saving || (!remove && !validateForm(form))) return;
    final old = widget.client;
    Client? saved;
    setState(() => saving = true);
    try {
      if (remove) {
        if (Get.find<TimerController>().busy(old!.id)) {
          message(
            context,
            'Esta cliente está em atendimento. Salve ou cancele a maca antes de excluir o cadastro.',
          );
          return;
        }
        if (!await confirm(
          context,
          'Excluir cliente?',
          'O cadastro de ${old.name}, todos os seus bronzes e pacotes, e a receita deles, serão apagados para sempre.',
          'Excluir',
          destructive: true,
        )) {
          return;
        }
        await clients.delete(old);
      } else {
        final client = Client.toSave(
          name: name.trim(),
          phoneNumber: phone,
          observations: notes.trim(),
          picture: picture,
        );
        if (old != null) {
          client.id = old.id;
          client.since = old.since;
        }
        await clients.save(client);
        saved = client;
      }
      if (mounted) closePage(context, saved);
    } on UniqueConstraintException {
      if (mounted) message(context, 'Já existe uma cliente com esse nome.');
    } catch (_) {
      if (mounted) message(context, 'Não foi possível atualizar o cadastro.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    changed: () => _changed,
    saving: saving,
    child: _form(context),
  );

  Widget _form(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.client == null ? 'Nova cliente' : 'Editar cliente'),
      actions: [
        if (widget.client != null)
          IconButton(
            tooltip: 'Excluir cliente',
            onPressed: saving ? null : () => save(remove: true),
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
    body: Content(
      width: 540,
      child: Form(
        key: form,
        onChanged: () => setState(() {}),
        // Mantenha os validadores montados mesmo quando o teclado reduzir a área visível.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: InkWell(
                  onTap: photo,
                  customBorder: const CircleBorder(),
                  child: CircleAvatar(
                    radius: 48,
                    foregroundImage: picture == null
                        ? null
                        : MemoryImage(picture!),
                    onForegroundImageError: picture == null ? null : (_, __) {},
                    child: const Icon(Icons.add_a_photo_outlined, size: 32),
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: photo,
                  child: Text(
                    picture == null ? 'Adicionar foto' : 'Alterar foto',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: name,
                onChanged: (v) => name = v,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nome',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Informe o nome.' : null,
              ),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: phone,
                onChanged: (v) => phone = v,
                keyboardType: TextInputType.phone,
                inputFormatters: [BrPhoneNumberFormatter()],
                validator: Validator.validatePhoneNumber,
                decoration: const InputDecoration(
                  labelText: 'Telefone',
                  hintText: '(00) 00000-0000',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: notes,
                onChanged: (v) => notes = v,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Observações',
                  alignLabelWithHint: true,
                  helperText: 'Exibidas antes de iniciar uma maca.',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: BottomAction(
      child: FilledButton.icon(
        onPressed: saving ? null : save,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Salvar cliente'),
      ),
    ),
  );
}
