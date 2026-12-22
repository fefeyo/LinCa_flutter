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
    final ColorScheme colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => context.router.pop()),
        title: Text(context.l10n.highlight_title),
      ),
      body: SafeArea(
          top: false,
          child: Center(
              child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child:
                    Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  CircleAvatar(
                      radius: 38,
                      backgroundColor: colors.primaryContainer,
                      child: Icon(Icons.auto_awesome_rounded,
                          size: 36, color: colors.onPrimaryContainer)),
                  const SizedBox(height: 24),
                  Text(context.l10n.highlight_choose_year_description,
                      textAlign: TextAlign.center,
                      style: context.textTheme.titleLarge),
                  const SizedBox(height: 24),
                  InputDecorator(
                      decoration: InputDecoration(
                          labelText: context.l10n.highlight_choose_year_target,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18)),
                          prefixIcon: Icon(Icons.calendar_month_rounded,
                              color: colors.primary)),
                      child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                        isExpanded: true,
                        value: years.contains(state.selectedYear)
                            ? state.selectedYear
                            : null,
                        style: context.textTheme.headlineSmall?.copyWith(
                            color: colors.primary, fontWeight: FontWeight.bold),
                        items: years
                            .map((String year) => DropdownMenuItem<String>(
                                value: year,
                                child: Text(context.l10n.common_year(year))))
                            .toList(),
                        onChanged: (String? year) {
                          if (year == null) return;
                          logEvent(
                              event: AnalyticsEvent.yearSelectSelectYear,
                              params: <String, Object>{'selectedYear': year});
                          viewModel.setSelectedYear(year);
                        },
                      ))),
                  const SizedBox(height: 16),
                  Text(
                      years.isEmpty
                          ? context.l10n.encore_none
                          : context.l10n.highlight_choose_year_message,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodyMedium
                          ?.copyWith(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 32),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 52)),
                          onPressed: years.contains(state.selectedYear)
                              ? onNext
                              : null,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(context.l10n.common_start))),
                ])),
          ))),
    );
  }
}
