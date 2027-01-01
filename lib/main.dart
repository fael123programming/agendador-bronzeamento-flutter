import 'dart:async';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:agendador_bronzeamento/utils/notification_service.dart';
import 'package:agendador_bronzeamento/utils/pt_br_localizations.dart';
import 'package:agendador_bronzeamento/utils/theme.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:agendador_bronzeamento/views/initialization/screens/welcome.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  final config = Get.put(ConfigController());
  final presets = Get.put(TurnPresetController());
  final clients = Get.put(ClientController());
  final packages = Get.put(PackageController());
  final ads = Get.put(AdController());
  final whatsapp = Get.put(WhatsAppController());
  final history = Get.put(BronzeController());
  final alerts = NotificationService();
  final timers = Get.put(TimerController(alerts, history));
  final home = Get.put(HomeController());
  final updater = Get.put(UpdateController());
  final restored = Completer<void>();
  Future<void> onTap(NotificationResponse response) async {
    await restored.future;
    home.showBeds();
    await timers.respond(response.id, response.payload, response.actionId);
  }

  await config.fetch();
  await presets.fetch();
  await clients.fetch();
  await packages.fetch();
  await ads.init();
  await whatsapp.init();
  await history.fetch();
  NotificationResponse? launch;
  try {
    launch = await alerts.init(onTap);
  } catch (error) {
    timers.warning.value = TimerController.describe(error);
  }
  await timers.restore();
  restored.complete();
  if (launch != null) await onTap(launch);
  runApp(const FabiBronze());
  unawaited(updater.startup());
}

class FabiBronze extends StatelessWidget {
  const FabiBronze({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fabi Bronze',
    navigatorKey: Get.find<HomeController>().navigator,
    debugShowCheckedModeBanner: false,
    theme: bronzeTheme(Brightness.light),
    darkTheme: bronzeTheme(Brightness.dark),
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: const [
      PtBrMaterialLocalizations.delegate,
      PtBrCupertinoLocalizations.delegate,
      DefaultWidgetsLocalizations.delegate,
    ],
    home: Get.find<ConfigController>().current.value == null
        ? const Welcome()
        : const Home(),
  );
}
