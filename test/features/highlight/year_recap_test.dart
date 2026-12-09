import 'package:flutter_test/flutter_test.dart';
import 'package:linca_otaku_support/features/highlight/data/year_recap.dart';

void main() {
  RecapShow show(String id, int month, String group, {int year = 2026}) =>
      (id: id, title: id, group: group, date: DateTime(year, month, 5));

  test(
      'chronology, tied leaders and future finale use unique shows in the selected year',
      () {
    final YearRecap recap = YearRecap(<RecapShow>[
      show('upcoming', 12, 'C'),
      show('second', 5, 'B'),
      show('first', 1, 'A'),
      show('second', 5, 'B'),
      show('previous', 10, 'A', year: 2025)
    ], 2026, DateTime(2026, 5, 5));
    expect(
        recap.attended.map((RecapShow e) => e.id), <String>['first', 'second']);
    expect(recap.upcoming.single.id, 'upcoming');
    expect(recap.topGroups, <String>['A', 'B']);
    expect(recap.peakMonths, <int>[1, 5]);
  });
  test('upcoming only has no invented attendance or rankings', () {
    final YearRecap recap =
        YearRecap(<RecapShow>[show('plan', 12, 'A')], 2026, DateTime(2026, 1));
    expect(recap.attended, isEmpty);
    expect(recap.peakMonths, isEmpty);
    expect(recap.topGroups, isEmpty);
  });
}
