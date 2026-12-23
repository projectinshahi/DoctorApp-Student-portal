import 'package:flutter/material.dart';

class AppColor {
  static const Color Screenbackground = Color(0xFFEFF4E2);
  static const Color buttoncolor = Color(0xFF87986B);
  static const Color Textcolor = Color(0xFF000000);
  static const Color Buttontextcolor = Colors.white;

  // ── Answer feedback ──────────────────────────────────────────────
  // A revealed RIGHT answer: option border, letter circle, check icon,
  // "Correct" label and positive marks. Deliberately NOT the brand olive
  // above — students read olive as "selected", not "correct". Use these only
  // once the answer key is revealed; a pick that is still pending (or a mock
  // test mid-attempt) stays in the brand colour.
  //
  // Contrast (WCAG 2.x): white on [correct] 5.13:1, [correct] on
  // [correctBg] 4.56:1, [correct] on white 5.13:1 — all AA for normal text.
  static const Color correct = Color(0xFF2E7D32);

  /// Light tint behind a revealed right answer.
  static const Color correctBg = Color(0xFFE8F5E9);
}
