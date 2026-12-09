import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:linca_otaku_support/core/constants/analytics_event.dart';
import 'package:linca_otaku_support/core/constants/analytics_screen.dart';
import 'package:linca_otaku_support/core/utils/context_extension.dart';
import 'package:linca_otaku_support/core/utils/event_analytics_manager.dart';
import 'package:linca_otaku_support/core/utils/linca_event_extension.dart';
import 'package:linca_otaku_support/core/utils/participation_extension.dart';
import 'package:linca_otaku_support/core/utils/screen_analytics_manager.dart';
import 'package:linca_otaku_support/features/highlight/data/highlight_state.dart';
import 'package:linca_otaku_support/features/highlight/view_model/highlight_view_model.dart';

import '../../../core/models/linca_event.dart';
import '../../../core/constants/participation_type.dart';

class YearSelectPage extends HookConsumerWidget
    with ScreenAnalyticsManager, EventAnalyticsManager {
  const YearSelectPage({
    super.key,
    required this.onNext,
  });

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    logScreen(AnalyticsScreen.highlightYearSelect);

    final HighlightState state = ref.watch(highlightViewModelProvider);
    final HighlightViewModel viewModel =
        ref.read(highlightViewModelProvider.notifier);
    final List<LincaEvent> participatedEvents = state.allEvents.where(
      (LincaEvent event) {
        final ParticipationType? type = state.participations
            .getByEventId(event.event.id)
            ?.participationType;
        return type != null && type != ParticipationType.absent;
      },
    ).toList();

    useEffect(() {
      Future<void>.microtask(() async {
        if (!context.mounted) return;
        if (state.selectedYear.isEmpty &&
            participatedEvents.selectableYears.isNotEmpty) {
          viewModel.setSelectedYear(participatedEvents.selectableYears.first);
        }
      });
      return null;
    }, <Object?>[
      viewModel,
      state.selectedYear,
      participatedEvents.selectableYears.firstOrNull
    ]);

    final List<String> years = participatedEvents.selectableYears;
    const Color foil = Color(0xffffdfa9);
    return DecoratedBox(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xff672e68), Color(0xff23152f)],
      )),
      child: SafeArea(
          child: Column(children: <Widget>[
        Row(children: <Widget>[
          CloseButton(
              color: Colors.white, onPressed: () => context.router.pop()),
          const Spacer(),
          const Padding(
              padding: EdgeInsets.only(right: 20),
              child: Text('YEAR IN LIVE    /    LINCA!',
                  style: TextStyle(color: Colors.white70, letterSpacing: 2))),
        ]),
        Expanded(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text('✦   BACKSTAGE PASS',
                        style: TextStyle(color: foil, letterSpacing: 3)),
                    const SizedBox(height: 12),
                    Text(context.l10n.highlight_title,
                        style: context.textTheme.displaySmall?.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text(context.l10n.highlight_choose_year_description,
                        style: const TextStyle(color: Colors.white)),
                    const SizedBox(height: 28),
                    Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                            color: const Color(0xff55334f),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xffe7b698))),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const Row(children: <Widget>[
                                Icon(Icons.confirmation_number_outlined,
                                    color: foil),
                                SizedBox(width: 10),
                                Expanded(
                                    child: Text('ADMIT ONE',
                                        style: TextStyle(
                                            color: foil, letterSpacing: 3)))
                              ]),
                              const Divider(height: 32, color: Colors.white30),
                              Text(context.l10n.highlight_choose_year_target,
                                  style:
                                      const TextStyle(color: Colors.white70)),
                              DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                value: years.contains(state.selectedYear)
                                    ? state.selectedYear
                                    : null,
                                isExpanded: true,
                                dropdownColor: const Color(0xff44243e),
                                icon:
                                    const Icon(Icons.expand_more, color: foil),
                                style: context.textTheme.headlineMedium
                                    ?.copyWith(
                                        color: foil,
                                        fontWeight: FontWeight.w900),
                                items: years
                                    .map((String year) =>
                                        DropdownMenuItem<String>(
                                            value: year,
                                            child: Text(context.l10n
                                                .common_year(year))))
                                    .toList(),
                                onChanged: (String? year) {
                                  if (year == null) return;
                                  logEvent(
                                      event:
                                          AnalyticsEvent.yearSelectSelectYear,
                                      params: <String, Object>{
                                        'selectedYear': year
                                      });
                                  viewModel.setSelectedYear(year);
                                },
                              )),
                              Text(context.l10n.highlight_choose_year_message,
                                  style:
                                      const TextStyle(color: Colors.white70)),
                            ])),
                  ])),
        ))),
        Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: foil,
                      foregroundColor: const Color(0xff42203c),
                      disabledForegroundColor: Colors.white60,
                      disabledBackgroundColor: Colors.white12,
                      minimumSize: const Size(48, 52)),
                  onPressed: years.contains(state.selectedYear) ? onNext : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(context.l10n.common_start),
                ))),
      ])),
    );
  }
}
