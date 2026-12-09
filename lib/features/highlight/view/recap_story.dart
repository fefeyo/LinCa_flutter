import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/linca_event.dart';
import '../../../core/network/model/group.dart';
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
  static const int chapterCount = 7;
  final int chapter;
  final VoidCallback onBack, onNext;
  @override
  ConsumerState<RecapStory> createState() => _RecapStoryState();
}

class _RecapStoryState extends ConsumerState<RecapStory> {
  final GlobalKey _ticket = GlobalKey();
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
    final YearRecap recap = YearRecap(
        state.filteredMyEvents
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
    final int page = widget.chapter;
    final bool ticket = page == RecapStory.chapterCount - 1;
    final String locale = Localizations.localeOf(context).toString();
    String date(DateTime d) => DateFormat.MMMd(locale).format(d);
    String month(int m) => DateFormat.MMMM(locale).format(DateTime(2000, m));
    final AppLocalizations l = context.l10n;
    String count(int n) => l.encore_events(n);
    final List<int> months = recap.peakMonths;
    final List<String> groups = recap.topGroups;
    final ({int count, DateTime end, DateTime start})? week = recap.peakWeek;
    final RecapShow? last = recap.upcoming.lastOrNull ?? live.lastOrNull;
    final List<String> titles = <String>[
      l.encore_open,
      l.encore_month,
      l.encore_week,
      l.encore_group,
      l.encore_groups,
      last != null && recap.upcoming.isNotEmpty ? l.encore_plan : l.encore_end,
      l.encore_ticket
    ];
    final List<(String, String)> details = <(String, String)>[];
    String hero = l.encore_none;
    switch (page) {
      case 0:
        if (live.isNotEmpty) {
          hero = live.first.title;
          details.add((date(live.first.date), 'OPENING NIGHT'));
        }
      case 1:
        if (months.isNotEmpty) {
          final int n = recap.monthCounts[months.first]!;
          hero = month(months.first);
          details.add((count(n), l.encore_month));
          if (months.length > 1) {
            details.add((months.skip(1).map(month).join(' · '), l.encore_tied));
          }
        }
      case 2:
        if (week != null) {
          hero = count(week.count);
          details
              .add(('${date(week.start)} — ${date(week.end)}', l.encore_week));
        }
      case 3:
        if (groups.isNotEmpty) {
          hero = groups.first;
          details.add((
            count(recap.groups
                .firstWhere((MapEntry<String, int> e) => e.key == hero)
                .value),
            l.encore_group_basis
          ));
          if (groups.length > 1) {
            details.add((groups.skip(1).join(' · '), l.encore_tied));
          }
        } else if (live.isNotEmpty) {
          hero = l.encore_unknown;
        }
      case 4:
        hero = count(live.length);
        for (final MapEntry<String, int> entry in recap.groups) {
          details.add((
            entry.key.isEmpty ? l.encore_unknown_group : entry.key,
            count(entry.value)
          ));
        }
        final Set<String> counted =
            recap.groups.map((MapEntry<String, int> e) => e.key).toSet();
        final List<String> unseen = (ref.watch(groupControllerProvider).value ??
                <Group>[])
            .map((Group g) => g.name.trim())
            .where((String name) => name.isNotEmpty && !counted.contains(name))
            .toSet()
            .toList()
          ..sort();
        for (final String name in unseen) {
          details.add((name, count(0)));
        }
      case 5:
        if (last != null) {
          hero = last.title;
          details.add((
            date(last.date),
            recap.upcoming.isEmpty ? 'FINALE' : 'UPCOMING'
          ));
        }
      case 6:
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
      Color(0xff51419a),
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
                Text('ADMIT ONE   /   YEAR IN LIVE   $year', style: white)
              ],
            ]));
    return DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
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
                                                  gradient: gradient),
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
