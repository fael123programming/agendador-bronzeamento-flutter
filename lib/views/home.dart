import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/beds.dart';
import 'package:agendador_bronzeamento/views/clients/clients.dart';
import 'package:agendador_bronzeamento/views/marketing/ads_page.dart';
import 'package:agendador_bronzeamento/views/settings/settings.dart';
import 'package:agendador_bronzeamento/views/summary/summary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  static const _bedsRoute = 'macas';

  /// Folha com os detalhes de uma maca.
  static const bedSheetRoute = 'maca';
  final index = 0.obs;
  final navigator = GlobalKey<NavigatorState>();

  /// Abas já visitadas: cada uma só é montada quando aberta.
  final opened = <int>{0};

  /// Mostra as macas a partir do aviso do alarme. Com outra tela aberta, abre
  /// as macas por cima dela, para não descartar o que estava sendo digitado.
  /// Só a folha de uma maca, que não tem nada digitado, é fechada.
  void showBeds() {
    final nav = navigator.currentState;
    Route<dynamic>? top;
    nav?.popUntil((route) {
      top = route;
      return route.settings.name != bedSheetRoute;
    });
    if (nav == null || !nav.canPop()) {
      index.value = 0;
      return;
    }
    if (top?.settings.name == _bedsRoute) return;
    nav.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: _bedsRoute),
        builder: (_) => const Beds(),
      ),
    );
  }

  /// Fecha as páginas abertas e volta para as macas, parando antes de um
  /// formulário que esteja por baixo da tela aberta pelo aviso do alarme.
  void returnToBeds() {
    var overPage = false;
    navigator.currentState?.popUntil((route) {
      overPage = route.settings.name == _bedsRoute;
      return overPage || route.isFirst;
    });
    if (!overPage) index.value = 0;
  }
}

/// Em telas largas, as abas e os ajustes ficam numa barra lateral.
bool usesRail(BuildContext context) => MediaQuery.sizeOf(context).width >= 760;

class Home extends StatelessWidget {
  const Home({super.key});
  static const tabs = [
    ('Macas', Icons.bed_outlined, Icons.bed, Beds()),
    ('Clientes', Icons.people_alt_outlined, Icons.people_alt, Clients()),
    ('Anúncios', Icons.campaign_outlined, Icons.campaign, AdsPage()),
    ('Resumo', Icons.bar_chart_outlined, Icons.bar_chart_rounded, Summary()),
  ];

  @override
  Widget build(BuildContext context) {
    final home = Get.find<HomeController>();
    final timers = Get.find<TimerController>();
    final wide = usesRail(context);
    Widget icon(IconData data, int index) {
      if (index != 0) return Icon(data);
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

    void select(int value) => home.index.value = value;
    return Obx(() {
      final current = home.index.value;
      home.opened.add(current);
      final pages = IndexedStack(
        index: current,
        children: [
          for (final (i, tab) in tabs.indexed)
            TickerMode(
              enabled: current == i,
              child: home.opened.contains(i) ? tab.$4 : const SizedBox.shrink(),
            ),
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
                      trailing: const SettingsButton(rail: true),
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
