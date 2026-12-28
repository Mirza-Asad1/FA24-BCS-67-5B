import 'package:flutter/services.dart';

/// Pakistani mobile numbers. `firebase/firestore.rules` (validPhone) repeats
/// these checks, so change both together.
final _mobile = RegExp(r'^\+923[0-57]\d{8}$');

/// Seven equal digits or a straight run at the end: nobody's real number.
final _madeUp = RegExp(
  r'(\d)\1{6}$|(0123456|1234567|2345678|3456789|9876543|8765432|7654321|6543210)$',
);

const phoneTaken = 'This phone number is already used by another account.';

/// Converts the usual ways of writing a Pakistani mobile number to `+923…`.
/// Returns null when it is not a complete mobile number.
String? toE164Phone(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0092')) {
    digits = digits.substring(4);
  } else if (digits.startsWith('92')) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  final number = '+92$digits';
  return _mobile.hasMatch(number) ? number : null;
}

/// `+923214567890` as people write it: `03214567890`.
String localPhone(String phone) {
  final number = toE164Phone(phone);
  return number == null ? phone : '0${number.substring(3)}';
}

/// What is wrong with a typed number, or null when it can be used.
String? phoneProblem(String? input) {
  final digits = (input ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 'Enter your mobile number.';
  final number = toE164Phone(input!);
  if (number == null) {
    return digits.startsWith('03') && digits.length < 11
        ? 'The number is incomplete: ${digits.length} of 11 digits.'
        : 'Enter a Pakistani mobile number: 11 digits, starting with 03.';
  }
  if (_madeUp.hasMatch(number)) {
    return 'This does not look like a real number. Enter your own number.';
  }
  return null;
}

/// Allows digits only, at most 11, and turns +92, 0092 or 92 into 0.
class PkPhoneFormatter extends TextInputFormatter {
  const PkPhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (text.startsWith('0092')) {
      text = '0${text.substring(4)}';
    } else if (text.startsWith('92')) {
      text = '0${text.substring(2)}';
    } else if (text.startsWith('3')) {
      text = '0$text';
    } else if (newValue.text.startsWith('+') && text.length < 2) {
      text = '+$text'; // The start of +92.
    }
    if (text.length > 11) text = text.substring(0, 11);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
