import 'package:flutter_test/flutter_test.dart';
import 'package:linca_otaku_support/core/constants/participation_type.dart';
import 'package:linca_otaku_support/features/highlight/data/year_recap.dart';

void main() {
  RecapShow show(String id, int month, String group, {int year = 2026}) =>
      (id: id, title: id, group: group, date: DateTime(year, month, 5));

  test('all-time recap spans years and excludes future and duplicate shows',
      () {
    final YearRecap recap = YearRecap(<RecapShow>[
      show('old', 2, 'A', year: 2024),
      show('old', 2, 'A', year: 2024),
      show('today', 5, 'B'),
      show('future', 6, 'A'),
    ], null, DateTime(2026, 5, 5));
    expect(recap.attended.map((RecapShow s) => s.id), <String>['old', 'today']);
    final Map<ParticipationType, ({int count, double? fraction})> mix =
        recap.participationMix(<String, ParticipationType>{
      'old': ParticipationType.streaming,
      'today': ParticipationType.onSite,
      'future': ParticipationType.onSite,
    });
    expect(mix[ParticipationType.onSite]?.fraction, .5);
    expect(mix[ParticipationType.streaming]?.count, 1);
  });

  test(
      'chronology, ties and finale use unique shows in the selected year',
      () {
    final YearRecap recap = YearRecap(<RecapShow>[
      show('upcoming', 12, 'C'),
      show('second', 5, 'B'),
      show('first', 1, 'A'),
      show('second', 5, 'B'),
      show('previous', 10, 'A', year: 2025)
    ], '2026', DateTime(2026, 5, 5));
    expect(
        recap.attended.map((RecapShow e) => e.id), <String>['first', 'second']);
    expect(recap.upcoming.single.id, 'upcoming');
    expect(recap.topGroups, <String>['A', 'B']);
    expect(recap.peakMonths, <int>[1, 5]);
    expect(recap.monthCounts[1], 1);
  });
  test('upcoming only has no invented attendance or rankings', () {
    final YearRecap recap =
        YearRecap(<RecapShow>[show('plan', 12, 'A')], '2026', DateTime(2026, 1));
    expect(recap.attended, isEmpty);
    expect(recap.peakMonths, isEmpty);
    expect(recap.topGroups, isEmpty);
    expect(recap.peakWeek, isNull);
    expect(
        recap.participationMix(<String, ParticipationType?>{}).values.every(
            (({int count, double? fraction}) p) =>
                p.count == 0 && p.fraction == null),
        isTrue);
  });

  test('mix counts distinct attended shows and includes zero-count modes', () {
    final YearRecap recap = YearRecap(<RecapShow>[
      show('a', 1, 'A'),
      show('a', 1, 'A'),
      show('b', 2, 'B'),
      show('c', 3, 'C'),
      show('future', 12, 'A')
    ], '2026', DateTime(2026, 6));
    final Map<ParticipationType, ({int count, double? fraction})> mix =
        recap.participationMix(<String, ParticipationType?>{
      'a': ParticipationType.onSite,
      'b': ParticipationType.onSite,
      'c': ParticipationType.streaming,
      'future': ParticipationType.liveViewing,
    });
    expect(mix[ParticipationType.onSite], (count: 2, fraction: 2 / 3));
    expect(mix[ParticipationType.streaming], (count: 1, fraction: 1 / 3));
    expect(mix[ParticipationType.liveViewing], (count: 0, fraction: 0.0));
    expect(mix.containsKey(ParticipationType.absent), isFalse);
  });

  test('seven inclusive days cross months, count doubles, exclude day eight',
      () {
    RecapShow dated(String id, int m, int d, String g) =>
        (id: id, title: id, date: DateTime(2026, m, d), group: g);
    final YearRecap recap = YearRecap(<RecapShow>[
      dated('1', 1, 29, 'A'),
      dated('2', 1, 29, 'A'),
      dated('3', 2, 4, 'B'),
      dated('4', 2, 5, ''),
      dated('future', 12, 2, 'B'),
    ], '2026', DateTime(2026, 3));
    expect(recap.peakWeek, (
      start: DateTime.utc(2026, 1, 29),
      end: DateTime.utc(2026, 2, 4),
      count: 3
    ));
    expect(Map<String, int>.fromEntries(recap.groups),
        <String, int>{'A': 2, 'B': 1, '': 1});
    expect(recap.topGroups, <String>['A']);
  });
}
