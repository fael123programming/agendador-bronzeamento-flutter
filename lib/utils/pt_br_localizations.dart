import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';

/// Localização enxuta apenas para pt-BR, evitando embutir no binário
/// os mais de 100 idiomas de `flutter_localizations` e `intl`.
class PtBrMaterialLocalizations extends DefaultMaterialLocalizations {
  const PtBrMaterialLocalizations();

  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _PtBrMaterialLocalizationsDelegate();

  @override
  String get openAppDrawerTooltip => 'Abrir menu de navegação';

  @override
  String get backButtonTooltip => 'Voltar';

  @override
  String get clearButtonTooltip => 'Limpar texto';

  @override
  String get closeButtonTooltip => 'Fechar';

  @override
  String get deleteButtonTooltip => 'Excluir';

  @override
  String get moreButtonTooltip => 'Mais';

  @override
  String get showMenuTooltip => 'Mostrar menu';

  @override
  String get drawerLabel => 'Menu de navegação';

  @override
  String get popupMenuLabel => 'Menu pop-up';

  @override
  String get menuBarMenuLabel => 'Menu da barra de menus';

  @override
  String get dialogLabel => 'Caixa de diálogo';

  @override
  String get alertDialogLabel => 'Alerta';

  @override
  String get bottomSheetLabel => 'Página inferior';

  @override
  String get searchFieldLabel => 'Pesquisar';

  @override
  String get modalBarrierDismissLabel => 'Dispensar';

  @override
  String get menuDismissLabel => 'Dispensar menu';

  @override
  String get scrimLabel => 'Fechar';

  @override
  String scrimOnTapHint(String modalRouteContentName) =>
      'Fechar $modalRouteContentName';

  @override
  String get closeButtonLabel => 'FECHAR';

  @override
  String get cancelButtonLabel => 'CANCELAR';

  @override
  String get continueButtonLabel => 'CONTINUAR';

  @override
  String get okButtonLabel => 'OK';

  @override
  String get copyButtonLabel => 'Copiar';

  @override
  String get cutButtonLabel => 'Recortar';

  @override
  String get pasteButtonLabel => 'Colar';

  @override
  String get selectAllButtonLabel => 'Selecionar tudo';

  @override
  String get lookUpButtonLabel => 'Consultar';

  @override
  String get searchWebButtonLabel => 'Pesquisar na Web';

  @override
  String get shareButtonLabel => 'Compartilhar';

  @override
  String get scanTextButtonLabel => 'Digitalizar texto';

  @override
  String get expandedIconTapHint => 'Recolher';

  @override
  String get collapsedIconTapHint => 'Expandir';

  @override
  String get collapsedHint => 'Expandido';

  @override
  String get expandedHint => 'Recolhido';

  @override
  String get expansionTileExpandedHint => 'toque duas vezes para recolher';

  @override
  String get expansionTileCollapsedHint => 'toque duas vezes para expandir';

  @override
  String get expansionTileExpandedTapHint => 'Recolher';

  @override
  String get expansionTileCollapsedTapHint => 'Expandir';

  @override
  String tabLabel({required int tabIndex, required int tabCount}) {
    assert(tabIndex >= 1);
    assert(tabCount >= 1);
    return 'Guia $tabIndex de $tabCount';
  }

  @override
  String remainingTextFieldCharacterCount(int remaining) => switch (remaining) {
    0 => 'Nenhum caractere restante',
    1 => '1 caractere restante',
    _ => '$remaining caracteres restantes',
  };

  @override
  String formatDecimal(int number) {
    if (number > -1000 && number < 1000) return number.toString();
    final digits = number.abs().toString();
    final buffer = StringBuffer(number < 0 ? '-' : '');
    final last = digits.length - 1;
    for (var i = 0; i <= last; i++) {
      buffer.write(digits[i]);
      if (i < last && (last - i) % 3 == 0) buffer.write('.');
    }
    return buffer.toString();
  }

  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) =>
      TimeOfDayFormat.HH_colon_mm;

  @override
  String formatHour(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) => timeOfDay.hour.toString().padLeft(2, '0');

  @override
  String formatTimeOfDay(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) => '${formatHour(timeOfDay)}:${formatMinute(timeOfDay)}';
}

class _PtBrMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _PtBrMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'pt';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const PtBrMaterialLocalizations(),
      );

  @override
  bool shouldReload(_PtBrMaterialLocalizationsDelegate old) => false;
}

class PtBrCupertinoLocalizations extends DefaultCupertinoLocalizations {
  const PtBrCupertinoLocalizations();

  static const LocalizationsDelegate<CupertinoLocalizations> delegate =
      _PtBrCupertinoLocalizationsDelegate();

  @override
  String get copyButtonLabel => 'Copiar';

  @override
  String get cutButtonLabel => 'Recortar';

  @override
  String get pasteButtonLabel => 'Colar';

  @override
  String get selectAllButtonLabel => 'Selecionar tudo';

  @override
  String get lookUpButtonLabel => 'Consultar';

  @override
  String get searchWebButtonLabel => 'Pesquisar na Web';

  @override
  String get shareButtonLabel => 'Compartilhar';

  @override
  String get clearButtonLabel => 'Limpar';

  @override
  String get backButtonLabel => 'Voltar';

  @override
  String get cancelButtonLabel => 'Cancelar';

  @override
  String get alertDialogLabel => 'Alerta';

  @override
  String get modalBarrierDismissLabel => 'Dispensar';

  @override
  String get searchTextFieldPlaceholderLabel => 'Pesquisar';
}

class _PtBrCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _PtBrCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'pt';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(
        const PtBrCupertinoLocalizations(),
      );

  @override
  bool shouldReload(_PtBrCupertinoLocalizationsDelegate old) => false;
}
