import '../../../core/constants/participation_type.dart';

/// Only display fields belong here: no participation memos, seats or photos.
typedef RecapShow = ({String id, String title, DateTime date, String group});

class YearRecap {
  YearRecap(Iterable<RecapShow> shows, String? year, DateTime now) {
    final DateTime today = DateTime(now.year, now.month, now.day);
    final Set<String> seen = <String>{};
    final int? selectedYear = int.tryParse(year ?? '');
    for (final RecapShow show in shows) {
      if ((selectedYear != null && show.date.year != selectedYear) ||
          !seen.add(show.id)) {
        continue;
      }
      final DateTime day =
          DateTime(show.date.year, show.date.month, show.date.day);
      (day.isAfter(today) ? upcoming : attended).add(show);
    }
    int order(RecapShow a, RecapShow b) {
      final int date = a.date.compareTo(b.date);
      return date != 0 ? date : a.id.compareTo(b.id);
    }

    attended.sort(order);
    upcoming.sort(order);
  }

  final List<RecapShow> attended = <RecapShow>[];
  final List<RecapShow> upcoming = <RecapShow>[];

  Map<ParticipationType, ({int count, double? fraction})> participationMix(
      Map<String, ParticipationType?> modeByEvent) {
    final Map<ParticipationType, int> counts = <ParticipationType, int>{
      ParticipationType.onSite: 0,
      ParticipationType.streaming: 0,
      ParticipationType.liveViewing: 0,
    };
    for (final RecapShow show in attended) {
      final ParticipationType? mode = modeByEvent[show.id];
      if (mode != null && counts.containsKey(mode)) {
        counts[mode] = counts[mode]! + 1;
      }
    }
    return counts.map((ParticipationType mode, int n) =>
        MapEntry<ParticipationType, ({int count, double? fraction})>(mode, (
          count: n,
          fraction: attended.isEmpty ? null : n / attended.length
        )));
  }

  Map<T, int> _counts<T>(Iterable<T> keys) {
    final Map<T, int> counts = <T, int>{};
    for (final T key in keys) {
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  late final Map<int, int> monthCounts =
      _counts(attended.map((RecapShow s) => s.date.month));
  late final List<MapEntry<String, int>> groups =
      _counts(attended.map((RecapShow s) => s.group.trim())).entries.toList()
        ..sort((MapEntry<String, int> a, MapEntry<String, int> b) =>
            a.value == b.value
                ? a.key.compareTo(b.key)
                : b.value.compareTo(a.value));

  /// Calendar dates (not elapsed local hours). A tied window uses the first
  /// show chronologically; the window never extends beyond the selected year.
  ({DateTime start, DateTime end, int count})? get peakWeek {
    if (attended.isEmpty) return null;
    DateTime day(RecapShow s) =>
        DateTime.utc(s.date.year, s.date.month, s.date.day);
    final DateTime latestStart = DateTime.utc(attended.first.date.year, 12, 25);
    int right = 0, best = 0;
    DateTime start = day(attended.first);
    for (int left = 0; left < attended.length; left++) {
      final DateTime d = day(attended[left]);
      final DateTime from = d.isAfter(latestStart) ? latestStart : d;
      final DateTime stop = from.add(const Duration(days: 7));
      while (right < attended.length && day(attended[right]).isBefore(stop)) {
        right++;
      }
      if (right - left > best) {
        best = right - left;
        start = from;
      }
    }
    return (start: start, end: start.add(const Duration(days: 6)), count: best);
  }

  List<int> get peakMonths =>
      _leaders(attended.map((RecapShow e) => e.date.month))..sort();
  List<String> get topGroups => _leaders(attended
      .map((RecapShow e) => e.group.trim())
      .where((String g) => g.isNotEmpty))
    ..sort();

  List<T> _leaders<T>(Iterable<T> values) {
    final Map<T, int> counts = <T, int>{};
    int max = 0;
    for (final T v in values) {
      final int n = counts[v] = (counts[v] ?? 0) + 1;
      if (n > max) max = n;
    }
    return counts.keys.where((T k) => counts[k] == max).toList();
  }
}
