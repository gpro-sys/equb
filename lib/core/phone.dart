/// Ethiopian phone number normalisation shared by contacts, members and SMS.
library;

final RegExp _digits = RegExp(r'[^0-9]');

/// Normalises common Ethiopian formats to E.164 (`+2519...`).
///
/// `0912 345 678`, `912345678` and `+251 912 345 678` all become
/// `+251912345678`. Non-Ethiopian numbers keep their leading `+`.
String normalizePhone(String raw) {
  final String trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final bool hadPlus = trimmed.startsWith('+');
  final String digits = trimmed.replaceAll(_digits, '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('251')) return '+$digits';
  if (digits.startsWith('0') && digits.length == 10) {
    return '+251${digits.substring(1)}';
  }
  if (digits.length == 9) return '+251$digits';
  return hadPlus ? '+$digits' : digits;
}

/// A loose 7-15 digit check after normalisation.
bool isValidPhone(String raw) {
  final String phone = normalizePhone(raw);
  return RegExp(r'^\+?\d{7,15}$').hasMatch(phone);
}

/// Friendly local display (`0912 345 678`) when it is an Ethiopian number.
String displayPhone(String raw) {
  final String phone = normalizePhone(raw);
  if (phone.startsWith('+251') && phone.length == 13) {
    final String local = '0${phone.substring(4)}';
    return '${local.substring(0, 4)} ${local.substring(4, 7)} ${local.substring(7)}';
  }
  return phone;
}
