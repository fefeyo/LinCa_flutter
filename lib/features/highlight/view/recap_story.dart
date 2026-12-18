import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/linca_event.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/network/model/tag.dart';
import '../../../core/network/model/event_base.dart';
import '../../../core/utils/tag_extension.dart';
import '../../../core/network/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/constants/participation_type.dart';
import '../../../core/network/model/participation_info.dart';
import '../../../core/utils/context_extension.dart';
import '../../../core/utils/event_base_extension.dart';
import '../../../core/utils/linca_event_extension.dart';
import '../data/highlight_state.dart';
import '../data/year_recap.dart';
import '../view_model/highlight_view_model.dart';

class RecapStory extends ConsumerStatefulWidget {
  const RecapStory(
      {super.key,
      required this.chapter,
      required this.onBack,
      required this.onNext});
  static const int chapterCount = 6;
  final int chapter;
  final VoidCallback onBack, onNext;
  @override
  ConsumerState<RecapStory> createState() => _RecapStoryState();
}

class _RecapStoryState extends ConsumerState<RecapStory> {
  final GlobalKey _ticket = GlobalKey();
  late final int _coverSeed = Random().nextInt(1 << 30);
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    ui.Image? image;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final RenderRepaintBoundary box =
          _ticket.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final Rect origin = box.localToGlobal(Offset.zero) & box.size;
      image = await box.toImage(pixelRatio: 3);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted || data == null) return;
      await SharePlus.instance.share(ShareParams(
        files: <XFile>[
          XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png')
        ],
        fileNameOverrides: const <String>['LinCa-year-in-live.png'],
        sharePositionOrigin: origin,
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.encore_error)));
      }
    } finally {
      image?.dispose();
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final HighlightState state = ref.watch(highlightViewModelProvider);
    final String year = state.selectedYear;
    final int page = widget.chapter;
    final bool ticket = page == RecapStory.chapterCount - 1;
    final YearRecap recap = YearRecap(
        state.filteredMyEvents
            .where((LincaEvent e) => !ticket || e.event is OfficialEvent)
            .where(
                (LincaEvent e) => e.event.date != null && !e.event.isCanceled)
            .map((LincaEvent e) => (
                  id: e.event.id,
                  title: e.event.title,
                  group: e.group.name.trim().isEmpty
                      ? e.organizerName
                      : e.group.name,
                  date: e.event.date!.toLocal(),
                )),
        int.tryParse(year) ?? 0,
        DateTime.now());
    final List<RecapShow> live = recap.attended;
    final String locale = Localizations.localeOf(context).toString();
    String date(DateTime d) => DateFormat.MMMd(locale).format(d);
    String month(int m) => DateFormat.MMMM(locale).format(DateTime(2000, m));
    final AppLocalizations l = context.l10n;
    String count(int n) => l.encore_events(n);
    final List<int> months = recap.peakMonths;
    final Map<String, LincaEvent> events = <String, LincaEvent>{
      for (final LincaEvent e in state.filteredMyEvents) e.event.id: e,
    };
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
    final RecapShow? last = recap.upcoming.lastOrNull ?? live.lastOrNull;
    final List<String> titles = <String>[
      l.highlight_total_title(year),
      l.encore_open,
      l.encore_month,
      l.encore_group,
      last != null && recap.upcoming.isNotEmpty ? l.encore_plan : l.encore_end,
      l.encore_ticket
    ];
    final List<(String, String)> details = <(String, String)>[];
    String hero = l.encore_none;
    String? cover;
    switch (page) {
      case 0:
        hero = count(live.length);
      case 1:
        if (live.isNotEmpty) {
          hero = live.first.title;
          cover = events[live.first.id]?.event.displayImageUrl;
          details.add((date(live.first.date), 'OPENING NIGHT'));
        }
      case 2:
        if (months.isNotEmpty) {
          final int n = recap.monthCounts[months.first]!;
          hero = month(months.first);
          final List<String> covers = <String>[
            for (final RecapShow s in live)
              if (s.date.month == months.first)
                events[s.id]!.event.displayImageUrl,
          ]..removeWhere((String url) => url.trim().isEmpty);
          if (covers.isNotEmpty) {
            cover = covers[Random(_coverSeed).nextInt(covers.length)];
          }
          details.add((count(n), l.encore_month));
          if (months.length > 1) {
            details.add((months.skip(1).map(month).join(' · '), l.encore_tied));
          }
        }
      case 3:
        if (ranked.isNotEmpty) {
          final int best = counts[ranked.first.slug]!;
          hero = ranked.first.name;
          final RecapShow latest = live.lastWhere(
            (RecapShow s) => events[s.id]!.group.seriesTag == ranked.first.slug,
          );
          cover = events[latest.id]!.event.displayImageUrl;
          details.add((count(best), l.encore_group_basis));
          final String tied = ranked
              .skip(1)
              .where((Tag t) => counts[t.slug] == best)
              .map((Tag t) => t.name)
              .join(' · ');
          if (tied.isNotEmpty) details.add((tied, l.encore_tied));
        } else if (live.isNotEmpty) {
          hero = l.encore_unknown;
        }
      case 4:
        if (last != null) {
          hero = last.title;
          cover = events[last.id]?.event.displayImageUrl;
          details.add((
            date(last.date),
            recap.upcoming.isEmpty ? 'FINALE' : 'UPCOMING'
          ));
        }
      case 5:
        hero = count(live.length);
        final NumberFormat percent = NumberFormat.percentPattern(locale)
          ..maximumFractionDigits = 1;
        final Map<String, ParticipationType?> byId =
            <String, ParticipationType?>{};
        for (final ParticipationInfo p in state.participations) {
          byId.putIfAbsent(p.eventId, () => p.participationType);
        }
        recap.participationMix(byId).forEach(
            (ParticipationType mode, ({int count, double? fraction}) part) {
          if (part.count == 0 && mode != ParticipationType.onSite) return;
          final String label = switch (mode) {
            ParticipationType.onSite => l.participation_on_site,
            ParticipationType.streaming => l.participation_streaming,
            ParticipationType.liveViewing => l.participation_live_viewing,
            ParticipationType.absent =>
              throw StateError('Not an attendance mode'),
          };
          final String share =
              part.fraction == null ? '—' : percent.format(part.fraction);
          details.add(('${count(part.count)}  ·  $share', label));
        });
    }
    const List<ui.Color> colors = <Color>[
      Color(0xff672e68),
      Color(0xff9a385a),
      Color(0xff973854),
      Color(0xff225f73),
      Color(0xff563780),
      Color(0xff782652)
    ];
    final LinearGradient gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[colors[page], const Color(0xff23152f)]);
    const TextStyle white = TextStyle(color: Colors.white);
    const LinearGradient foil = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xff7b345e), Color(0xff31203f), Color(0xff553962)],
    );
    final Widget content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('✦   LinCa!    /    $year',
                  style: white.copyWith(letterSpacing: 2)),
              const SizedBox(height: 32),
              Text(titles[page],
                  style: white.copyWith(
                      fontSize: 23, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(hero,
                  style: const TextStyle(
                      color: Color(0xffffdfa9),
                      fontSize: 44,
                      height: 1.1,
                      fontWeight: FontWeight.w900)),
              if (page == 0) ...<Widget>[
                const SizedBox(height: 24),
                for (final bool official in <bool>[true, false])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        side: const BorderSide(color: Colors.white30),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      tileColor: Colors.white12,
                      leading: Icon(official ? Icons.verified : Icons.favorite,
                          color: official
                              ? const Color(0xffffdfa9)
                              : const Color(0xffffa8cf)),
                      title: Text(
                          official
                              ? l.common_official_event
                              : l.common_original_event,
                          style: white),
                      subtitle: Text(official ? 'OFFICIAL' : 'ORIGINAL',
                          style: const TextStyle(
                              color: Colors.white70, letterSpacing: 2)),
                      trailing: Text(
                          count(live
                              .where((RecapShow s) =>
                                  (events[s.id]!.event is OfficialEvent) ==
                                  official)
                              .length),
                          style: white.copyWith(fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
              if (ticket) Text(l.encore_official_only, style: white),
              if (ticket && ranked.isNotEmpty) ...<Widget>[
                const SizedBox(height: 20),
                Text(l.encore_groups, style: white),
                SizedBox(
                    height: 134,
                    child:
                        Stack(alignment: Alignment.center, children: <Widget>[
                      PieChart(
                          PieChartData(
                              centerSpaceRadius: 36,
                              sectionsSpace: 2,
                              sections: <PieChartSectionData>[
                                for (final Tag tag in ranked)
                                  PieChartSectionData(
                                      value: counts[tag.slug]!.toDouble(),
                                      color: tag.getSeriesColor(context),
                                      radius: 24,
                                      showTitle: false)
                              ]),
                          duration: Duration.zero),
                      const Icon(Icons.auto_awesome, color: Color(0xffffdfa9)),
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
              for (final (String value, String label) in details) ...<Widget>[
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: Colors.white30)),
                Text(label, style: const TextStyle(color: Color(0xffffd7ee))),
                Text(value,
                    style: white.copyWith(
                        fontSize: 23, fontWeight: FontWeight.bold)),
              ],
              if (ticket) ...<Widget>[
                const SizedBox(height: 18),
                const SizedBox(
                    height: 14, child: CustomPaint(painter: _Perforation())),
                const SizedBox(height: 8),
                const Row(children: <Widget>[
                  Icon(Icons.confirmation_number_outlined,
                      color: Color(0xffffdfa9)),
                  Spacer(),
                  Text('✦   BACKSTAGE PASS   ✦', style: white)
                ]),
                const SizedBox(height: 8),
                Text('ADMIT ONE   /   YEAR IN LIVE   $year', style: white)
              ],
            ]));
    return DecoratedBox(
        decoration: BoxDecoration(
            gradient: gradient,
            image: cover == null || cover.isEmpty
                ? null
                : DecorationImage(
                    image: NetworkImage(cover),
                    fit: BoxFit.cover,
                    opacity: 0.26,
                    onError: (_, __) {})),
        child: SafeArea(
            child: Column(children: <Widget>[
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: <Widget>[
                for (int i = 0; i < RecapStory.chapterCount; i++)
                  Expanded(
                      child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          color: i <= page ? Colors.white : Colors.white30)),
              ])),
          Row(children: <Widget>[
            BackButton(color: Colors.white, onPressed: widget.onBack),
            const Spacer(),
            Text('YEAR IN LIVE    ${page + 1} / ${RecapStory.chapterCount}    ',
                style: white)
          ]),
          Expanded(
              child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) =>
                      SingleChildScrollView(
                          child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight),
                              child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ticket
                                      ? RepaintBoundary(
                                          key: _ticket,
                                          child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                  color: colors[page],
                                                  borderRadius:
                                                      BorderRadius.circular(24),
                                                  border: Border.all(
                                                      color: const Color(
                                                          0xffe7b698),
                                                      width: 2),
                                                  gradient: foil),
                                              child: content))
                                      : content))))),
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (ticket) ...<Widget>[
                      FilledButton.icon(
                          onPressed: _sharing ? null : _share,
                          icon: const Icon(Icons.ios_share),
                          label: Text(l.encore_share)),
                      TextButton(
                          onPressed: () => context.router.pop(),
                          child: Text(l.highlight_end, style: white))
                    ] else
                      FilledButton(
                          onPressed: widget.onNext, child: Text(l.common_next)),
                  ]))
        ])));
  }
}

class _Perforation extends CustomPainter {
  const _Perforation();
  @override
  void paint(Canvas canvas, Size size) {
    final Paint ink = Paint()..color = const Color(0xffeab4cf);
    for (double x = 0; x + 4 < size.width; x += 9) {
      canvas.drawLine(Offset(x, 4), Offset(x + 4, 4), ink);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}
