import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/participation_type.dart';
import '../../../core/models/linca_event.dart';
import '../../../core/network/model/event_base.dart';
import '../../../core/network/model/participation_info.dart';
import '../../../core/network/model/tag.dart';
import '../../../core/network/providers.dart';
import '../../../core/utils/context_extension.dart';
import '../../../core/utils/event_base_extension.dart';
import '../../../core/utils/linca_event_extension.dart';
import '../../../core/utils/tag_extension.dart';
import '../../../l10n/app_localizations.dart';
import '../data/year_recap.dart';

/// A null year includes the entire history, never future performances.
class LiveTicket extends ConsumerWidget {
  const LiveTicket({super.key, this.year});
  final int? year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = context.l10n;
    final String locale = Localizations.localeOf(context).toString();
    String count(int n) => l.encore_events(n);
    final Map<String, ParticipationType?> byId = <String, ParticipationType?>{};
    for (final ParticipationInfo p
        in ref.watch(participationControllerProvider).value ??
            <ParticipationInfo>[]) {
      byId.putIfAbsent(p.eventId, () => p.participationType);
    }
    final Map<String, LincaEvent> events = <String, LincaEvent>{
      for (final LincaEvent e
          in ref.watch(eventControllerProvider).value ?? <LincaEvent>[])
        if (e.event is OfficialEvent &&
            !e.event.isCanceled &&
            e.event.date != null &&
            byId[e.event.id] != null &&
            byId[e.event.id] != ParticipationType.absent)
          e.event.id: e,
    };
    final YearRecap recap = YearRecap(
        events.values.map((LincaEvent e) => (
              id: e.event.id,
              title: e.event.title,
              group: e.group.name,
              date: e.event.date!.toLocal()
            )),
        year,
        DateTime.now());
    final List<RecapShow> live = recap.attended;
    final Map<String, int> counts = live
        .map((RecapShow s) => events[s.id]!)
        .toList()
        .seriesParticipationCounts;
    final List<Tag> ranked = (ref.watch(tagControllerProvider).value ?? <Tag>[])
        .seriesTags
        .where((Tag t) => (counts[t.slug] ?? 0) > 0)
        .toList()
      ..sort((Tag a, Tag b) {
        final int order = counts[b.slug]!.compareTo(counts[a.slug]!);
        return order == 0 ? a.order.compareTo(b.order) : order;
      });

    final List<(String, String)> details = <(String, String)>[];
    final NumberFormat percent = NumberFormat.percentPattern(locale)
      ..maximumFractionDigits = 1;
    recap.participationMix(byId).forEach(
        (ParticipationType mode, ({int count, double? fraction}) part) {
      if (part.count == 0 && mode != ParticipationType.onSite) return;
      final String label = switch (mode) {
        ParticipationType.onSite => l.participation_on_site,
        ParticipationType.streaming => l.participation_streaming,
        ParticipationType.liveViewing => l.participation_live_viewing,
        ParticipationType.absent => throw StateError('Not an attendance mode'),
      };
      final String share =
          part.fraction == null ? '—' : percent.format(part.fraction);
      details.add(('${count(part.count)}  ·  $share', label));
    });

    const TextStyle white = TextStyle(color: Colors.white);
    const LinearGradient foil = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xff7b345e), Color(0xff31203f), Color(0xff553962)],
    );

    return DecoratedBox(
        decoration: BoxDecoration(
            gradient: foil,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xffe7b698), width: 2)),
        child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(year == null ? '✦   LinCa!' : '✦   LinCa!    /    $year',
                      style: white.copyWith(letterSpacing: 2)),
                  const SizedBox(height: 16),
                  Text(year == null ? l.encore_lifetime : l.encore_ticket,
                      style: white.copyWith(
                          fontSize: 21, fontWeight: FontWeight.w700)),
                  Text(count(live.length),
                      style: const TextStyle(
                          color: Color(0xffffdfa9),
                          fontSize: 42,
                          fontWeight: FontWeight.w900)),
                  Text(l.encore_official_only,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (ranked.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 20),
                    Text(
                        year == null
                            ? l.encore_lifetime_groups
                            : l.encore_groups,
                        style: white),
                    SizedBox(
                        height: 134,
                        child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              PieChart(
                                  PieChartData(
                                      centerSpaceRadius: 36,
                                      sectionsSpace: 2,
                                      sections: <PieChartSectionData>[
                                        for (final Tag tag in ranked)
                                          PieChartSectionData(
                                              value:
                                                  counts[tag.slug]!.toDouble(),
                                              color:
                                                  tag.getSeriesColor(context),
                                              radius: 24,
                                              showTitle: false)
                                      ]),
                                  duration: Duration.zero),
                              const Icon(Icons.auto_awesome,
                                  color: Color(0xffffdfa9)),
                            ])),
                    for (final Tag tag in ranked)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: <Widget>[
                            Icon(Icons.circle,
                                size: 12, color: tag.getSeriesColor(context)),
                            const SizedBox(width: 10),
                            Expanded(child: Text(tag.name, style: white)),
                            Text(count(counts[tag.slug]!), style: white),
                          ])),
                  ],
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white30),
                  for (final (String value, String label) in details)
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: <Widget>[
                              Text(label,
                                  style: const TextStyle(
                                      color: Color(0xffffd7ee))),
                              Text(value,
                                  style: white.copyWith(
                                      fontWeight: FontWeight.bold)),
                            ])),
                ])));
  }
}
