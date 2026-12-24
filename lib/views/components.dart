import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

String durationText(int seconds) => [
  seconds ~/ 3600,
  seconds ~/ 60 % 60,
  seconds % 60,
].map((part) => part.toString().padLeft(2, '0')).join(':');

String money(Decimal price) =>
    'R\$ ${price.toStringAsFixed(2).replaceFirst('.', ',')}';

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action, {
  bool destructive = false,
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
            child: const Text('Voltar'),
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

class ClientAvatar extends StatelessWidget {
  const ClientAvatar(this.client, {super.key});
  final Client client;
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
          colors: [Color(0xff56172f), Color(0xff96314a), Color(0xffd45b4c)],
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
                      color: const Color(0xffffe2cc),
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
    final brush = Paint()..color = const Color(0xffffd28d);
    canvas.drawCircle(center, r, brush);
    brush
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x66ffdbab);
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
        Color(0xffda624f),
        Color(0xffb74249),
        Color(0xff8f2942),
      ][i];
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(_Sunset oldDelegate) => false;
}
