String formatPhoneNumber(String value) {
  var raw = value.trim();
  // Remove any character that is not a digit or plus sign
  raw = raw.replaceAll(RegExp(r'[^0-9+]'), '');

  // Handle wrong prefix with double zeros like +2001...
  if (raw.startsWith('+2001')) {
    raw = '+201${raw.substring(5)}';
  } else if (raw.startsWith('2001')) {
    raw = '+201${raw.substring(4)}';
  }

  if (raw.startsWith('+2')) {
    return raw;
  }
  if (raw.startsWith('2')) {
    return '+$raw';
  }
  if (raw.startsWith('01')) {
    return '+2$raw';
  }
  if (raw.startsWith('1')) {
    return '+20$raw';
  }
  return raw;
}

bool isValidPhoneNumber(String value) {
  final formatted = formatPhoneNumber(value);
  final regex = RegExp(r'^\+201[0-9]{9}$');
  return regex.hasMatch(formatted);
}
