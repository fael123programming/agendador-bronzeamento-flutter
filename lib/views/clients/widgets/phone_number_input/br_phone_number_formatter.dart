import 'package:flutter/services.dart';

class BrPhoneNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final other = RegExp(r'\D');
    var digits = newValue.text.replaceAll(other, '');
    var cursor = newValue.text
        .substring(
          0,
          newValue.selection.extentOffset.clamp(0, newValue.text.length),
        )
        .replaceAll(other, '')
        .length;
    if (digits.length >= 12 && digits.startsWith('55')) {
      digits = digits.substring(2);
      cursor -= 2;
    }
    if (digits.length > 11) return oldValue;
    if (digits.isEmpty) return TextEditingValue.empty;
    final result = StringBuffer('(');
    var offset = 1;
    for (int i = 0; i < digits.length; i++) {
      if (i == 2) result.write(') ');
      if (i == (digits.length == 11 ? 7 : 6)) result.write('-');
      result.write(digits[i]);
      if (i < cursor) offset = result.length;
    }
    return TextEditingValue(
      text: result.toString(),
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
