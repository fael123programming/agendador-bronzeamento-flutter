import 'dart:async';
import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:agendador_bronzeamento/database/models/bronze.dart';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/config.dart';
import 'package:agendador_bronzeamento/marketing/ad_controller.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';
import 'package:get/get.dart';

WhatsAppController ensureWhatsAppController() {
  if (Get.isRegistered<WhatsAppController>()) {
    return Get.find<WhatsAppController>();
  }
  final created = Get.put(WhatsAppController());
  unawaited(created.init());
  return created;
}

class WhatsAppController extends GetxController {
  WhatsAppController({DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  final DateTime Function() clock;
  final _db = DatabaseHelper();

  final voice = WhatsAppVoice.personal.obs;
  final templates = <CustomWhatsAppTemplate>[].obs;

  Future<void> init() async {
    voice.value = await _db.selectWhatsAppVoice();
    templates.assignAll(await _db.selectWhatsAppTemplates());
  }

  Future<void> setVoice(WhatsAppVoice updated) async {
    final previous = voice.value;
    if (previous == updated) return;
    voice.value = updated;
    try {
      await _db.saveWhatsAppVoice(updated);
    } catch (_) {
      voice.value = previous;
      rethrow;
    }
  }

  List<CustomWhatsAppTemplate> templatesForTopic(WhatsAppTopic topic) {
    if (topic == WhatsAppTopic.custom) return templates.toList();
    return templates.where((t) => t.topic == topic).toList();
  }

  Future<CustomWhatsAppTemplate> saveTemplate(
    CustomWhatsAppTemplate item,
  ) async {
    final saved = await _db.saveWhatsAppTemplate(item);
    final idx = templates.indexWhere((t) => t.id == saved.id);
    if (idx >= 0) {
      templates[idx] = saved;
    } else {
      templates.insert(0, saved);
    }
    return saved;
  }

  Future<void> deleteTemplate(CustomWhatsAppTemplate item) async {
    await _db.deleteWhatsAppTemplate(item.id);
    templates.removeWhere((t) => t.id == item.id);
  }

  /// Constrói o retrato contextual atualizado para [client] no instante atual.
  ClientMessageContext buildContext(
    Client client, {
    int? preferredPackageId,
  }) {
    final ads = Get.isRegistered<AdController>()
        ? Get.find<AdController>()
        : null;
    final now = ads?.clock() ?? clock();
    final brand = ads?.brand.value ?? BrandProfile.defaults;

    final packageCtrl = Get.isRegistered<PackageController>()
        ? Get.find<PackageController>()
        : null;
    final activeList = packageCtrl?.activeForClient(client.id) ?? const [];
    final allClientPackages = packageCtrl?.forClient(client.id) ?? const [];
    final preferred = preferredPackageId == null
        ? null
        : activeList.firstWhereOrNull((p) => p.id == preferredPackageId);
    final activePackage = preferred ?? activeList.firstOrNull;
    final totalRemaining = packageCtrl?.remainingForClient(client.id) ?? 0;
    final completedPackages =
        allClientPackages.where((p) => !p.isActive).length;

    final bronzeCtrl = Get.isRegistered<BronzeController>()
        ? Get.find<BronzeController>()
        : null;
    DateTime? lastBronze;
    var count = client.bronzes.value;
    if (bronzeCtrl != null) {
      final items = bronzeCtrl.bronzes
          .where((b) => b.clientId == client.id)
          .toList();
      if (items.isNotEmpty) {
        count = items.length;
        for (final item in items) {
          if (lastBronze == null || item.timestamp.isAfter(lastBronze)) {
            lastBronze = item.timestamp;
          }
        }
      }
    }

    final config = Get.isRegistered<ConfigController>()
        ? Get.find<ConfigController>().current.value
        : null;

    final todayOnly = DateTime(now.year, now.month, now.day);
    final tomorrowOnly = DateTime(now.year, now.month, now.day + 1);

    return ClientMessageContext(
      client: client,
      now: now,
      brandName: brand.brandName,
      rawCity: brand.city,
      showExtraServices: brand.showExtraServices,
      extraServices: brand.serviceList,
      activePackage: activePackage,
      totalRemainingBronzes: totalRemaining,
      completedPackagesCount: completedPackages,
      totalBronzesDone: count,
      lastBronzeDate: lastBronze,
      singlePriceFormatted: config == null ? null : money(config.price),
      todayWeather: ads?.weatherForDate(todayOnly),
      tomorrowWeather: ads?.weatherForDate(tomorrowOnly),
    );
  }
}
