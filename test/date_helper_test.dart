import 'package:ecormmerce_ma/helpers/date_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dates read as a shopper would write them', () {
    expect(DateHelper.format(DateTime(2026, 12, 30)), 'Dec 30, 2026');
    expect(DateHelper.format(null), '');
    expect(
      DateHelper.formatWithTime(DateTime(2026, 1, 5, 9, 4)),
      'Jan 5, 2026, 09:04',
    );
  });

  test('a ship date from the backend, or its own text if unreadable', () {
    expect(DateHelper.formatIso('2026-12-29'), 'Dec 29, 2026');
    expect(DateHelper.formatIso('soon'), 'soon');
    expect(DateHelper.formatIso(null), '');
  });
}
