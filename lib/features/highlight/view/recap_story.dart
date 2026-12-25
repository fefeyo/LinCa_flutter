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
import '../../../core/network/model/event_base.dart';
import '../../../core/network/model/tag.dart';
import '../../../core/network/providers.dart';
import '../../../core/utils/context_extension.dart';
import '../../../core/utils/event_base_extension.dart';
import '../../../core/utils/linca_event_extension.dart';
import '../../../core/utils/tag_extension.dart';
import '../../../l10n/app_localizations.dart';
import '../data/highlight_state.dart';
import '../data/year_recap.dart';
import '../view_model/highlight_view_model.dart';
import 'highlight_effect.dart';
import 'live_ticket.dart';

class RecapStory extends ConsumerStatefulWidget {
  const RecapStory({
    super.key,
    required this.chapter,
    required this.active,
    this.opening = false,
  });
  final bool active;
  final bool opening;
  static const int chapterCount = 6;
  final int chapter;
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
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (!mounted || data == null) return;
      await SharePlus.instance.share(
        ShareParams(
          text: context.l10n.common_hashtag,
          files: <XFile>[
            XFile.fromData(data.buffer.asUint8List(), mimeType: 'image/png'),
          ],
          fileNameOverrides: const <String>['LinCa-year-in-live.png'],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('画像を共有できませんでした。もう一度お試しください。')),
        );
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
    final bool animate =
        widget.active && !MediaQuery.disableAnimationsOf(context);
    final bool ticket = page == RecapStory.chapterCount - 1;
    final YearRecap recap = YearRecap(
      state.filteredMyEvents
          .where((LincaEvent e) => e.event.date != null && !e.event.isCanceled)
          .map(
            (LincaEvent e) => (
              id: e.event.id,
              title: e.event.title,
              group: e.group.name.trim().isEmpty
                  ? e.organizerName
                  : e.group.name,
              date: e.event.date!.toLocal(),
            ),
          ),
      year,
      DateTime.now(),
    );
    final List<RecapShow> live = recap.attended;
    final String locale = Localizations.localeOf(context).toString();
    String date(DateTime d) => DateFormat.MMMd(locale).format(d);
    String month(int m) => DateFormat.MMMM(locale).format(DateTime(2000, m));
    final AppLocalizations l = context.l10n;
    String count(int n) => l.common_stage_count(n);
    final List<int> months = recap.peakMonths;
    final Map<String, LincaEvent> events = <String, LincaEvent>{
      for (final LincaEvent e in state.filteredMyEvents) e.event.id: e,
    };
    final Map<String, int> counts = live
        .map((RecapShow s) => events[s.id]!)
        .toList()
        .seriesParticipationCounts;
    final List<Tag> ranked =
        (ref.watch(tagControllerProvider).value ?? <Tag>[]).seriesTags
            .where((Tag t) => (counts[t.slug] ?? 0) > 0)
            .toList()
          ..sort((Tag a, Tag b) {
            final int order = counts[b.slug]!.compareTo(counts[a.slug]!);
            return order == 0 ? a.order.compareTo(b.order) : order;
          });
    final RecapShow? last = recap.upcoming.lastOrNull ?? live.lastOrNull;
    final List<String> titles = <String>[
      l.highlight_1_title(year),
      l.highlight_2_title(year),
      l.highlight_3_title,
      l.highlight_4_title,
      l.highlight_5_title(year),
      l.highlight_6_title(year),
    ];
    final List<(String, String)> details = <(String, String)>[];
    String hero = 'まだ参加した公演はありません';
    String? cover;
    switch (page) {
      case 0:
        hero = count(live.length);
      case 1:
        if (live.isNotEmpty) {
          hero = live.first.title;
          cover = events[live.first.id]?.event.displayImageUrl;
          details.add((date(live.first.date), l.highlight_2_subtitle));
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
          details.add((count(n), l.highlight_3_subtitle));
          if (months.length > 1) {
            details.add((
              months.skip(1).map(month).join(' · '),
              l.highlight_4_same_rate,
            ));
          }
        }
      case 3:
        if (ranked.isNotEmpty) {
          final int best = counts[ranked.first.slug]!;
          hero = ranked.first.name;
          final List<String> covers = <String>{
            for (final RecapShow show in live)
              if (events[show.id]!.group.seriesTag == ranked.first.slug)
                events[show.id]!.event.displayImageUrl.trim(),
          }.where((String url) => url.isNotEmpty).toList();
          if (covers.isNotEmpty) {
            cover = covers[Random(_coverSeed).nextInt(covers.length)];
          }
          details.add((count(best), l.highlight_4_subtitle));
          final String tied = ranked
              .skip(1)
              .where((Tag t) => counts[t.slug] == best)
              .map((Tag t) => t.name)
              .join(' · ');
          if (tied.isNotEmpty) details.add((tied, l.highlight_4_same_rate));
        } else if (live.isNotEmpty) {
          hero = '記録なし';
        }
      case 4:
        if (last != null) {
          hero = last.title;
          cover = events[last.id]?.event.displayImageUrl;
          details.add((date(last.date), l.highlight_5_subtitle));
        }
    }
    const List<ui.Color> colors = <Color>[
      Color(0xff672e68),
      Color(0xff9a385a),
      Color(0xff973854),
      Color(0xff225f73),
      Color(0xff563780),
      Color(0xff782652),
    ];
    final LinearGradient gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[colors[page], const Color(0xff23152f)],
    );
    const TextStyle white = TextStyle(color: Colors.white);
    final Widget headline = Text(
      hero,
      style: const TextStyle(
        color: Color(0xffffdfa9),
        fontSize: 44,
        height: 1.1,
        fontWeight: FontWeight.w900,
      ),
    );
    final Widget content = ticket
        ? Stack(
            children: <Widget>[
              RepaintBoundary(
                key: _ticket,
                child: LiveTicket(year: year),
              ),
              if (animate)
                const Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                    child: HighlightEffect(
                      'ticket_shine',
                      loop: true,
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
            ],
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  titles[page],
                  style: white.copyWith(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (page == 2 && animate && months.isNotEmpty)
                  HighlightMonth(month: hero, fallback: headline)
                else
                  headline,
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
                        leading: Icon(
                          official ? Icons.verified : Icons.favorite,
                          color: official
                              ? const Color(0xffffdfa9)
                              : const Color(0xffffa8cf),
                        ),
                        title: Text(
                          official
                              ? l.common_official_event
                              : l.common_original_event,
                          style: white,
                        ),
                        trailing: Text(
                          count(
                            live
                                .where(
                                  (RecapShow s) =>
                                      (events[s.id]!.event is OfficialEvent) ==
                                      official,
                                )
                                .length,
                          ),
                          style: white.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
                for (final (String value, String label) in details) ...<Widget>[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: Colors.white30),
                  ),
                  if (label.isNotEmpty)
                    Text(
                      label,
                      style: const TextStyle(color: Color(0xffffd7ee)),
                    ),
                  Text(
                    value,
                    style: white.copyWith(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          );
    const EdgeInsets insets = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
    const double headerHeight = 11 + kToolbarHeight;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        image: cover == null || cover.isEmpty
            ? null
            : DecorationImage(
                image: NetworkImage(cover),
                fit: BoxFit.cover,
                opacity: 0.26,
                onError: (Object error, StackTrace? stack) {},
              ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (animate && !ticket)
            const HighlightEffect('light_particles', loop: true),
          if (animate && (page == 1 || page == 3 || page == 4))
            const HighlightEffect('spotlight', loop: true),
          SafeArea(
            minimum: insets,
            child: Column(
              children: <Widget>[
                const SizedBox(height: headerHeight),
                Expanded(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) =>
                            SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: content,
                                ),
                              ),
                            ),
                  ),
                ),
                if (ticket)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: FilledButton.icon(
                      onPressed: _sharing ? null : _share,
                      icon: const Icon(Icons.ios_share),
                      label: Text(l.highlight_share),
                    ),
                  ),
                if (page == 0)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l.highlight_swipe,
                      textAlign: TextAlign.center,
                      style: white,
                    ),
                  ),
              ],
            ),
          ),
          // Foreground effects fill the viewport, independent of system insets.
          if (animate && page == 0 && widget.opening)
            const HighlightEffect('highlight_opening'),
          if (animate && page == 1 && live.isNotEmpty)
            const HighlightEffect('sparkle', fit: BoxFit.fill),
          if (animate && page == 3 && ranked.isNotEmpty)
            const HighlightEffect('curtain', fit: BoxFit.fill),
          if (animate && page == 4 && last != null)
            const HighlightEffect('confetti'),
          SafeArea(
            minimum: insets,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: headerHeight,
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < RecapStory.chapterCount; i++)
                            Expanded(
                              child: Container(
                                height: 3,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                color: i <= page
                                    ? Colors.white
                                    : Colors.white30,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          CloseButton(
                            color: Colors.white,
                            onPressed: () => context.router.pop(),
                          ),
                          Expanded(
                            child: Text(
                              '${page + 1} / ${RecapStory.chapterCount}    ',
                              textAlign: TextAlign.end,
                              style: white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
