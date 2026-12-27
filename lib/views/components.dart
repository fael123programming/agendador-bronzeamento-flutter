import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

String durationText(int seconds) => [
  seconds ~/ 3600,
  seconds ~/ 60 % 60,
  seconds % 60,
].map((part) => part.toString().padLeft(2, '0')).join(':');

/// Contagem regressiva curta: a hora só aparece quando existe.
String countdownText(int seconds) =>
    seconds < 3600 ? durationText(seconds).substring(3) : durationText(seconds);

String countText(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String money(Decimal price) =>
    'R\$ ${price.toStringAsFixed(2).replaceFirst('.', ',')}';

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Fecha a página de [context], mesmo que o aviso do alarme tenha aberto as
/// macas por cima dela enquanto os dados eram salvos. Se ela já foi fechada,
/// não faz nada.
void closePage<T extends Object?>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route == null || route.isCurrent) {
    Navigator.pop(context, result);
  } else if (route.isActive) {
    Navigator.removeRoute<Object?>(context, route, result);
  }
}

/// Valida e leva até o primeiro campo com erro. O botão do rodapé pode ser
/// tocado com esse campo fora da vista.
bool validateForm(GlobalKey<FormState> form) {
  final invalid = form.currentState!.validateGranularly();
  if (invalid.isEmpty) return true;
  Scrollable.ensureVisible(
    invalid.first.context,
    alignment: 0.2,
    duration: const Duration(milliseconds: 250),
  );
  return false;
}

void message(BuildContext context, String text) =>
    showMessage(ScaffoldMessenger.of(context), text);

void showMessage(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action, {
  bool destructive = false,
  String cancel = 'Voltar',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Pergunta antes de sair de um formulário com mudanças não salvas. Quem usa
/// reconstrói a tela a cada mudança: sem nenhuma, sair segue o gesto normal.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({
    super.key,
    required this.changed,
    required this.child,
    this.saving = false,
  });
  final bool Function() changed;
  final bool saving;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving && !changed(),
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || saving) return;
      final discard = await confirm(
        context,
        'Descartar alterações?',
        'O que você mudou nesta tela ainda não foi salvo.',
        'Descartar',
        destructive: true,
        cancel: 'Continuar editando',
      );
      if (discard && context.mounted) closePage<void>(context);
    },
    child: child,
  );
}

class Content extends StatelessWidget {
  const Content({super.key, required this.child, this.width = 720});
  final Widget child;
  final double width;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    ),
  );
}

/// Botão principal da tela, sempre à vista no rodapé e acima do teclado.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child, this.error});
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // Com o celular deitado, o botão não deixaria espaço para o campo.
    final fits = MediaQuery.sizeOf(context).height - keyboard >= 320;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                12 + (fits ? keyboard : 0),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        error!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Formulário em tela cheia: campos na largura toda, com espaço entre eles, e
/// o botão principal sempre à vista. Avisa antes de descartar o que mudou, por
/// isso quem usa reconstrói a tela em [onChanged].
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.form,
    required this.title,
    required this.changed,
    required this.onChanged,
    required this.action,
    required this.onAction,
    required this.children,
    this.saving = false,
    this.error,
  });
  final GlobalKey<FormState> form;
  final String title, action;
  final bool Function() changed;
  final VoidCallback onChanged, onAction;
  final bool saving;
  final String? error;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    changed: changed,
    saving: saving,
    child: Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
      ),
      body: Content(
        width: 540,
        child: Form(
          key: form,
          onChanged: onChanged,
          // Mantém os campos validados mesmo fora da área visível.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: children,
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomAction(
        error: error,
        child: FilledButton.icon(
          onPressed: saving ? null : onAction,
          icon: const Icon(Icons.check_rounded),
          label: Text(saving ? 'Salvando…' : action),
        ),
      ),
    ),
  );
}

class ClientAvatar extends StatelessWidget {
  const ClientAvatar(this.client, {super.key, this.radius});
  final Client client;
  final double? radius;
  @override
  Widget build(BuildContext context) {
    final parts = client.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final initials = parts
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      foregroundColor: scheme.onSecondaryContainer,
      foregroundImage: client.picture == null
          ? null
          : MemoryImage(client.picture!),
      onForegroundImageError: client.picture == null ? null : (_, __) {},
      child: Text(initials),
    );
  }
}

/// Etiqueta curta, como o saldo de um pacote.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.icon, this.title, this.detail, {super.key, this.action});
  final IconData icon;
  final String title, detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              icon,
              size: 34,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 24), action!],
        ],
      ),
    );
  }
}

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 48, this.radius = 16});
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xfffcf3ea),
        borderRadius: border,
        border: Border.all(
          color: const Color(0xffdfa852).withValues(alpha: 0.55),
          width: size >= 80 ? 1.4 : 1,
        ),
        boxShadow: size >= 80
            ? [
                BoxShadow(
                  color: const Color(0xff411809).withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: border,
        child: Image.asset(
          'assets/logo.jpg',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Logo Fabi Bronze',
        ),
      ),
    );
  }
}

/// A ilustração acompanha a largura do cartão e não contém texto.
class SunPanel extends StatelessWidget {
  const SunPanel({
    super.key,
    required this.label,
    required this.title,
    this.subtitle,
  });
  final String label, title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [Color(0xff3b1507), Color(0xff7c4113), Color(0xffc98b2e)],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: CustomPaint(
          painter: const _Sunset(),
          child: LayoutBuilder(
            builder: (context, size) => Padding(
              padding: EdgeInsets.fromLTRB(22, 22, size.maxWidth * .27, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.labelLarge?.copyWith(
                      color: const Color(0xfff6d89c),
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: text.headlineMedium?.copyWith(color: Colors.white),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitle!,
                      style: text.bodyMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sunset extends CustomPainter {
  const _Sunset();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final center = Offset(.87 * w, .44 * h);
    final r = (w * .095).clamp(20.0, h * .28);
    final brush = Paint()..color = const Color(0xfff3cb79);
    canvas.drawCircle(center, r, brush);
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x59f6d89c);
    for (int i = 1; i <= 3; i++) {
      canvas.drawCircle(center, r + 8 * i, brush);
    }
    brush.style = PaintingStyle.fill;
    for (int i = 0; i < 3; i++) {
      final y = h * (.53 + .16 * i);
      final path = Path()
        ..moveTo(.42 * w, h)
        ..cubicTo(.7 * w, h, .82 * w, y, w, y - 8)
        ..lineTo(w, h)
        ..close();
      brush.color = const [
        Color(0xffcf9336),
        Color(0xff9a571b),
        Color(0xff5d280c),
      ][i];
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(_Sunset oldDelegate) => false;
}

class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({super.key, this.color, this.size = 24});
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _WhatsAppPainter(tint)),
    );
  }
}

class _WhatsAppPainter extends CustomPainter {
  const _WhatsAppPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    const center = Offset(12.0, 11.9);
    const startAngle = 2.618; // ~150°
    const sweepAngle = 5.585; // ~320°

    final bubble = Path()
      ..fillType = PathFillType.evenOdd
      ..addArc(
        Rect.fromCircle(center: center, radius: 9.9),
        startAngle,
        sweepAngle,
      )
      ..lineTo(2.1, 21.9)
      ..close()
      ..addArc(
        Rect.fromCircle(center: center, radius: 8.2),
        startAngle,
        sweepAngle,
      )
      ..lineTo(4.35, 19.65)
      ..close();
    canvas.drawPath(bubble, paint);

    final phone = Path()
      ..moveTo(9.1, 7.4)
      ..lineTo(8.6, 7.4)
      ..quadraticBezierTo(7.5, 7.5, 7.5, 8.7)
      ..lineTo(7.5, 9.6)
      ..cubicTo(7.5, 13.0, 11.0, 16.5, 14.4, 16.5)
      ..lineTo(15.3, 16.5)
      ..quadraticBezierTo(16.5, 16.5, 16.6, 15.4)
      ..lineTo(16.6, 14.9)
      ..quadraticBezierTo(16.6, 14.5, 16.2, 14.3)
      ..lineTo(14.5, 13.5)
      ..quadraticBezierTo(14.0, 13.3, 13.6, 13.7)
      ..lineTo(13.1, 14.3)
      ..cubicTo(11.8, 13.7, 10.3, 12.2, 9.7, 10.9)
      ..lineTo(10.3, 10.4)
      ..quadraticBezierTo(10.7, 10.0, 10.5, 9.5)
      ..lineTo(9.7, 7.8)
      ..quadraticBezierTo(9.5, 7.4, 9.1, 7.4)
      ..close();
    canvas.drawPath(phone, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_WhatsAppPainter oldDelegate) =>
      oldDelegate.color != color;
}
