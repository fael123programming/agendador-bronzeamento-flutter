import 'package:url_launcher/url_launcher.dart';

Future<bool> _launchExternal(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Uri whatsappUri(String name, String phone, int hour) {
  final greeting = hour < 12
      ? 'Bom dia'
      : hour < 18
      ? 'Boa tarde'
      : 'Boa noite';
  final localPhone = phone.replaceAll(RegExp(r'\D'), '');
  return Uri.https('wa.me', '/55$localPhone', {
    'text': 'Olá, $name! $greeting!',
  });
}

Future<bool> sendWppMessage(String clientName, String phoneNumber) =>
    _launchExternal(whatsappUri(clientName, phoneNumber, DateTime.now().hour));

const supportEmail = 'rafaelfonseca1020@gmail.com';
Future<bool> sendMail() => _launchExternal(
  Uri(
    scheme: 'mailto',
    path: supportEmail,
    query: 'subject=${Uri.encodeComponent("Suporte para Fabi Bronze")}',
  ),
);
