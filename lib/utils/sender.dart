import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> _launchExternal(Uri uri, String errorMessage) async {
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      Get.snackbar('Não foi possível abrir', errorMessage);
    }
  } catch (_) {
    Get.snackbar('Não foi possível abrir', errorMessage);
  }
}

Future<void> sendWppMessage(String clientName, String phoneNumber) async {
  int hour = DateTime.now().hour;
  String hourTxt;
  if (hour < 12) {
    hourTxt = 'Bom dia';
  } else if (hour < 18) {
    hourTxt = 'Boa tarde';
  } else {
    hourTxt = 'Boa noite';
  }
  final localPhone = phoneNumber.replaceAll(RegExp(r'[^\d]'), '');
  final message = 'Olá, $clientName! $hourTxt!';
  final url = Uri.parse(
    'https://wa.me/$localPhone/?text=${Uri.encodeComponent(message)}',
  );
  await _launchExternal(
    url,
    'Verifique se há um aplicativo compatível instalado.',
  );
}

Future<void> sendMail(String subject, String body) async {
  final url = Uri(
    scheme: 'mailto',
    path: 'rafaelfonseca1020@gmail.com',
    queryParameters: {
      'subject': subject,
      'body': body,
    },
  );
  await _launchExternal(
    url,
    'Verifique se há um aplicativo de e-mail configurado.',
  );
}
