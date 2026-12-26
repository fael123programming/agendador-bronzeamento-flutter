import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/utils/app_updater.dart';
import 'package:agendador_bronzeamento/views/beds/beds.dart';
import 'package:agendador_bronzeamento/views/bronzes/bronzes.dart';
import 'package:agendador_bronzeamento/views/clients/clients.dart';
import 'package:agendador_bronzeamento/views/dashboard/dashboard.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  static const _bedsRoute = 'macas';
  final index = 0.obs;
  final navigator = GlobalKey<NavigatorState>();

  /// Mostra as macas a partir do aviso do alarme. Com outra tela aberta, abre
  /// as macas por cima dela, para não descartar o que estava sendo digitado.
  void showBeds() {
    final nav = navigator.currentState;
    if (nav == null || !nav.canPop()) {
      index.value = 0;
      return;
    }
    Route<dynamic>? top;
    nav.popUntil((route) {
      top = route;
      return true;
    });
    if (top?.settings.name == _bedsRoute) return;
    nav.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: _bedsRoute),
        builder: (_) => const Beds(),
      ),
    );
  }
}

class Home extends StatelessWidget {
  const Home({super.key});
  static const tabs = [
    ('Macas', Icons.bed_outlined, Icons.bed, Beds()),
    ('Bronzes', Icons.wb_sunny_outlined, Icons.wb_sunny, Bronzes()),
    ('Resumo', Icons.bar_chart_outlined, Icons.bar_chart_rounded, Dashboard()),
    ('Clientes', Icons.people_alt_outlined, Icons.people_alt, Clients()),
    ('Ajustes', Icons.settings_outlined, Icons.settings, Settings()),
  ];

  @override
  Widget build(BuildContext context) {
    final home = Get.find<HomeController>();
    final timers = Get.find<TimerController>();
    final wide = MediaQuery.sizeOf(context).width >= 760;
    Widget icon(IconData data, int index) {
      if (index == 0) {
        return Obx(() {
          final count = timers.sessions
              .where((s) => s.remaining(timers.now.value) == 0)
              .length;
          return Badge.count(
            count: count,
            isLabelVisible: count > 0,
            child: Icon(data),
          );
        });
      }
      if (index == 4 && Get.isRegistered<UpdateController>()) {
        final updater = Get.find<UpdateController>();
        return Obx(
          () => Badge(
            isLabelVisible: updater.available.value != null,
            child: Icon(data),
          ),
        );
      }
      return Icon(data);
    }
    void select(int value) => home.index.value = value;
    return Obx(() {
      final current = home.index.value;
      final pages = IndexedStack(
        index: current,
        children: [
          for (final (i, tab) in tabs.indexed)
            TickerMode(enabled: current == i, child: tab.$4),
        ],
      );
      return PopScope(
        canPop: current == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) select(0);
        },
        child: Scaffold(
          body: !wide
              ? pages
              : Row(
                  children: [
                    NavigationRail(
                      scrollable: true,
                      selectedIndex: current,
                      onDestinationSelected: select,
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final (i, tab) in tabs.indexed)
                          NavigationRailDestination(
                            icon: icon(tab.$2, i),
                            selectedIcon: icon(tab.$3, i),
                            label: Text(tab.$1),
                          ),
                      ],
                    ),
                    Expanded(child: pages),
                  ],
                ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: current,
                  onDestinationSelected: select,
                  labelBehavior: MediaQuery.sizeOf(context).width < 350
                      ? NavigationDestinationLabelBehavior.onlyShowSelected
                      : NavigationDestinationLabelBehavior.alwaysShow,
                  destinations: [
                    for (final (i, tab) in tabs.indexed)
                      NavigationDestination(
                        icon: icon(tab.$2, i),
                        selectedIcon: icon(tab.$3, i),
                        label: tab.$1,
                      ),
                  ],
                ),
        ),
      );
    });
  }
}
