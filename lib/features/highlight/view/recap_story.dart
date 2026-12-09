import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/linca_event.dart';
import '../../../core/constants/participation_type.dart';
import '../../../core/network/model/participation_info.dart';
import '../../../core/utils/context_extension.dart';
import '../../../core/utils/event_base_extension.dart';
import '../data/highlight_state.dart';
import '../data/year_recap.dart';
import '../view_model/highlight_view_model.dart';

class RecapStory extends ConsumerStatefulWidget {
  const RecapStory(
      {super.key,
      required this.chapter,
      required this.onBack,
      required this.onNext});
  final int chapter;
  final VoidCallback onBack, onNext;
  @override
  ConsumerState<RecapStory> createState() => _RecapStoryState();
}

class _RecapStoryState extends ConsumerState<RecapStory> {
  final GlobalKey _ticket = GlobalKey();
  String? _selected;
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
                  group: e.group.name,
                  date: e.event.date!.toLocal(),
                )),
        int.tryParse(year) ?? 0,
        DateTime.now());
    final List<RecapShow> live = recap.attended;
    final Set<String> attendedIds = live.map((RecapShow e) => e.id).toSet();
    int countBy(ParticipationType mode) => state.participations
        .where((ParticipationInfo p) =>
            p.participationType == mode && attendedIds.contains(p.eventId))
        .map((ParticipationInfo p) => p.eventId)
        .toSet()
        .length;
    final RecapShow? pick =
        live.where((RecapShow e) => e.id == _selected).firstOrNull;
    final RecapShow? last = recap.upcoming.lastOrNull ?? live.lastOrNull;
    final String locale = Localizations.localeOf(context).toString();
    String showText(RecapShow e) =>
        '${DateFormat.MMMd(locale).format(e.date)}\n${e.title}';
    final int chapter = widget.chapter;
    String mix(String label, ParticipationType mode) =>
        '$label  ${countBy(mode)}';
    final bool finalPage = chapter == 2;
    final String headline = <String>[
      context.l10n.encore_open,
      context.l10n.encore_rank,
      context.l10n.encore_ticket
    ][chapter];
    final List<(String, String)> rows = switch (chapter) {
      0 => <(String, String)>[
          (
            context.l10n.encore_open,
            live.isEmpty ? context.l10n.encore_none : showText(live.first)
          ),
          if (last != null && (live.length != 1 || recap.upcoming.isNotEmpty))
            (
              recap.upcoming.isEmpty
                  ? context.l10n.encore_end
                  : context.l10n.encore_plan,
              showText(last)
            ),
        ],
      1 => <(String, String)>[
          (
            context.l10n.encore_group,
            recap.topGroups.isEmpty
                ? context.l10n.encore_unknown
                : recap.topGroups.join(' · ')
          ),
          (
            context.l10n.encore_month,
            recap.peakMonths.isEmpty
                ? context.l10n.encore_unknown
                : recap.peakMonths
                    .map((int m) =>
                        DateFormat.MMMM(locale).format(DateTime(2000, m)))
                    .join(' · ')
          ),
        ],
      _ => <(String, String)>[
          (context.l10n.encore_count, '${live.length}'),
          (
            'LIVE MIX',
            <String>[
              mix(context.l10n.participation_on_site, ParticipationType.onSite),
              mix(context.l10n.participation_streaming,
                  ParticipationType.streaming),
              if (countBy(ParticipationType.liveViewing) > 0)
                mix(context.l10n.participation_live_viewing,
                    ParticipationType.liveViewing),
            ].join('  /  ')
          ),
          if (pick != null) ('MY ENCORE', showText(pick)),
        ],
    };
    return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: <Widget>[
          Row(children: <Widget>[
            BackButton(onPressed: widget.onBack),
            const Spacer(),
            Text('YEAR IN LIVE   •   0${chapter + 1} / 03')
          ]),
          const SizedBox(height: 20),
          RepaintBoundary(
              key: _ticket,
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            const Color(0xff372649),
                            <Color>[
                              const Color(0xff812959),
                              const Color(0xff43407e),
                              const Color(0xff843451)
                            ][chapter]
                          ])),
                  child: Padding(
                      padding: const EdgeInsets.all(26),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(children: <Widget>[
                              const Expanded(
                                  child: Text('LinCa!   /   LIVE ARCHIVE',
                                      style: TextStyle(
                                          color: Color(0xffffd1df),
                                          letterSpacing: 1.4))),
                              Icon(
                                  <IconData>[
                                    Icons.auto_awesome,
                                    Icons.favorite_rounded,
                                    Icons.confirmation_number_rounded
                                  ][chapter],
                                  color: const Color(0xffffcbee))
                            ]),
                            const SizedBox(height: 22),
                            Text(year,
                                style: const TextStyle(
                                    fontSize: 52,
                                    height: 1,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xffffe2aa))),
                            Text(headline,
                                style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                            for (final (String label, String value)
                                in rows) ...<Widget>[
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Divider(color: Colors.white30)),
                              Text(label,
                                  style: const TextStyle(
                                      color: Color(0xffffcbee))),
                              const SizedBox(height: 4),
                              Text(value,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold)),
                            ],
                            const SizedBox(height: 20),
                            const SizedBox(
                                height: 14,
                                width: double.infinity,
                                child: CustomPaint(painter: _Perforation())),
                            Text(
                                '✦   ADMIT ONE     /     No. $year-0${chapter + 1}',
                                style: const TextStyle(
                                    color: Colors.white70, letterSpacing: 1)),
                          ])))),
          const SizedBox(height: 20),
          if (finalPage) ...<Widget>[
            if (live.isNotEmpty) ...<Widget>[
              Text(context.l10n.encore_pick),
              DropdownButton<String>(
                  isExpanded: true,
                  value: pick?.id,
                  hint: Text(context.l10n.encore_skip),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                        child: Text(context.l10n.encore_skip)),
                    for (final RecapShow e in live)
                      DropdownMenuItem<String>(
                          value: e.id,
                          child: Text(showText(e).replaceAll('\n', '  '),
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: _sharing
                      ? null
                      : (String? id) => setState(() => _selected = id)),
            ],
            Text(context.l10n.encore_foot),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: _sharing ? null : _share,
                icon: const Icon(Icons.ios_share),
                label: Text(context.l10n.encore_share)),
            TextButton(
                onPressed: () => context.router.pop(),
                child: Text(context.l10n.highlight_end)),
          ] else
            FilledButton(
                onPressed: widget.onNext,
                child: Text(context.l10n.common_next)),
        ]);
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
