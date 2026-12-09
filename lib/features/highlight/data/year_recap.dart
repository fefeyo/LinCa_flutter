/// Only display fields belong here: no participation memos, seats or photos.
typedef RecapShow = ({String id, String title, DateTime date, String group});

class YearRecap {
  YearRecap(Iterable<RecapShow> shows, int year, DateTime now) {
    final DateTime today = DateTime(now.year, now.month, now.day);
    final Set<String> seen = <String>{};
    for (final RecapShow show in shows) {
      if (show.date.year != year || !seen.add(show.id)) continue;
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
