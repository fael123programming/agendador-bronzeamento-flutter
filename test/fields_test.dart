import 'package:agendador_bronzeamento/utils/sender.dart';
import 'package:agendador_bronzeamento/utils/validator.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/clients/widgets/phone_number_input/br_phone_number_formatter.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aceita vírgula e ponto e rejeita valores inválidos', () {
    expect(parsePrice('0'), Decimal.zero);
    expect(parsePrice('80,90'), Decimal.parse('80.9'));
    expect(parsePrice('39.99'), Decimal.parse('39.99'));
    for (final value in [
      '',
      '-1',
      '22,984',
      '20e2',
      '9.,0',
      '0.',
      '100000000',
    ]) {
      expect(parsePrice(value), isNull);
    }
    expect(money(Decimal.parse('89.9')), r'R$ 89,90');
    expect(durationText(90061), '25:01:01');
  });
  test('formata telefones brasileiros fixos e móveis ao colar', () {
    final formatter = BrPhoneNumberFormatter();
    for (final pair in {
      '11999999999': '(11) 99999-9999',
      '+55 11 3456 7890': '(11) 3456-7890',
    }.entries) {
      final result = formatter.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(
          text: pair.key,
          selection: TextSelection.collapsed(offset: pair.key.length),
        ),
      );
      expect(result.text, pair.value);
      expect(result.selection.extentOffset, pair.value.length);
      expect(Validator.validatePhoneNumber(result.text), isNull);
    }
    expect(Validator.validatePhoneNumber('(11) 1234'), isNotNull);
  });
  test('link do WhatsApp inclui o país e codifica o nome', () {
    final url = whatsappUri('Débora & Ana', '(21) 90000-1234', 16);
    expect(url.path, '/5521900001234');
    expect(url.queryParameters['text'], 'Olá, Débora & Ana! Boa tarde!');
  });
}
