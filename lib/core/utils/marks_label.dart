// lib/core/utils/marks_label.dart
//
// "1 mark", "+1 mark", "-0.5 marks", "2 marks" — one place builds the label
// so no screen prints "1 marks" or a raw double like "+1.0".

/// The number with trailing zeros dropped: 1.0 → "1", 0.50 → "0.5".
String trimMarks(num value) {
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// [value] with "mark" or "marks". Singular only for exactly ±1.
/// [plus] prefixes a positive value with "+"; a negative already carries
/// its "-" and is printed as sent, never absolute.
String marksLabel(num value, {bool plus = false}) {
  final number = trimMarks(value);
  final sign = plus && value > 0 ? '+' : '';
  final unit = value.abs() == 1 ? 'mark' : 'marks';
  return '$sign$number $unit';
}
