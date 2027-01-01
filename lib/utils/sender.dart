import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:url_launcher/url_launcher.dart';

typedef ExternalUriLauncher = Future<bool> Function(Uri uri);

/// Permite interceptar lançamentos externos durante testes automatizados.
ExternalUriLauncher? debugExternalLauncher;

Future<bool> _launchExternal(Uri uri) async {
  final customLauncher = debugExternalLauncher;
  if (customLauncher != null) return customLauncher(uri);
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Extrai os 10 ou 11 dígitos nacionais (DDD + número). Remove o DDI 55 apenas
/// quando já vier prefixado (12 ou 13 dígitos), preservando o DDD 55 (RS).
String _cleanBrazilPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if ((digits.length == 12 || digits.length == 13) && digits.startsWith('55')) {
    return digits.substring(2);
  }
  return digits;
}

Uri whatsappUri(String name, String phone, int hour) {
  final greeting = hour < 12
      ? 'Bom dia'
      : hour < 18
      ? 'Boa tarde'
      : 'Boa noite';
  return whatsappCustomUri(phone, 'Olá, $name! $greeting!');
}

/// Link universal `https://wa.me/55...` com texto pré-formatado.
Uri whatsappCustomUri(String phone, String text) {
  final localPhone = _cleanBrazilPhone(phone);
  return Uri.https('wa.me', '/55$localPhone', {'text': text});
}

/// Esquema nativo `whatsapp://send` para abrir o app direto no celular sem
/// passar pelo navegador, preservando quebras de linha (`%0A`) e emojis UTF-8.
Uri whatsappNativeUri(String phone, String text) {
  final localPhone = _cleanBrazilPhone(phone);
  final encodedText = Uri.encodeComponent(text);
  return Uri.parse('whatsapp://send?phone=55$localPhone&text=$encodedText');
}

Future<bool> sendWppMessage(String clientName, String phoneNumber) =>
    _launchExternal(whatsappUri(clientName, phoneNumber, DateTime.now().hour));

Future<bool> sendCustomWppMessage(String phoneNumber, String text) async {
  final cleanPhone = _cleanBrazilPhone(phoneNumber);
  if (cleanPhone.isEmpty) return false;
  final isMobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (isMobile) {
    final launchedNative = await _launchExternal(
      whatsappNativeUri(phoneNumber, text),
    );
    if (launchedNative) return true;
  }
  return _launchExternal(whatsappCustomUri(phoneNumber, text));
}

const supportEmail = 'rafaelfonseca1020@gmail.com';
Future<bool> sendMail() => _launchExternal(
  Uri(
    scheme: 'mailto',
    path: supportEmail,
    query: 'subject=${Uri.encodeComponent("Suporte para Fabi Bronze")}',
  ),
);
