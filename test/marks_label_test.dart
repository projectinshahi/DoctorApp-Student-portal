import 'package:flutter_test/flutter_test.dart';

import 'package:dr_app/core/utils/marks_label.dart';

void main() {
  test('singular only for exactly one mark', () {
    expect(marksLabel(1), '1 mark');
    expect(marksLabel(1, plus: true), '+1 mark');
    expect(marksLabel(-1), '-1 mark');
    expect(marksLabel(2.0, plus: true), '+2 marks');
    expect(marksLabel(-0.5), '-0.5 marks');
    expect(marksLabel(0, plus: true), '0 marks');
    expect(marksLabel(0.25, plus: true), '+0.25 marks');
  });
}
