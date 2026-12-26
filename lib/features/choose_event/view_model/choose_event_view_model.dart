import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:linca_otaku_support/core/utils/linca_event_extension.dart';
import '../../../core/utils/event_filter.dart';
import '../../../core/constants/event_type.dart';
import '../../../core/models/filter_settings.dart';
import '../../../core/models/linca_event.dart';
import '../../../core/network/model/event_base.dart';
import '../../../core/network/model/participation_info.dart';
import '../../../core/network/providers.dart';
import '../data/choose_event_state.dart';

final StateNotifierProvider<ChooseEventViewModel, ChooseEventState>
    chooseEventViewModelProvider =
    StateNotifierProvider.autoDispose<ChooseEventViewModel, ChooseEventState>(
        (Ref ref) {
  final List<LincaEvent> events =
      ref.read(eventControllerProvider).value ?? <LincaEvent>[];
  final List<LincaEvent> userEvents = ref
          .read(userEventControllerProvider)
          .value
          ?.where((LincaEvent event) =>
              (event.event as UnOfficialEvent).visibility == true)
          .toList()
          .sortWithDisplayOrder() ??
      <LincaEvent>[];
  final List<ParticipationInfo> participations =
      ref.read(participationControllerProvider).value ?? <ParticipationInfo>[];

  final ChooseEventViewModel viewModel = ChooseEventViewModel(
    ref,
    <LincaEvent>[
      ...events,
      ...userEvents,
    ],
    participations,
  );

  ref.listen(participationControllerProvider,
      (_, AsyncValue<List<ParticipationInfo>> next) {
    final List<ParticipationInfo> newParticipations =
        next.value ?? <ParticipationInfo>[];
    viewModel.updateParticipations(newParticipations);
  });

  ref.listen(combinedEventProvider, (_, List<LincaEvent> next) {
    final List<LincaEvent> filtered = next.where((LincaEvent event) {
      if (event.event is UnOfficialEvent) {
        return (event.event as UnOfficialEvent).visibility == true;
      }
      return true; // OfficialEvent はそのまま通す
    }).toList();

    viewModel.updateEvents(filtered);
  });

  return viewModel;
});

class ChooseEventViewModel extends StateNotifier<ChooseEventState> {
  ChooseEventViewModel(
    this.ref,
    List<LincaEvent> initialEvents,
    List<ParticipationInfo> participations,
  ) : super(
          ChooseEventState(
            initialEvents: initialEvents,
            sortedEvents: initialEvents.sortWithDisplayOrder(),
            participations: participations,
          ),
        );

  final Ref ref;

  void setEventType(EventType eventType) {
    state = state.copyWith(
      sortedEvents: sortEvents(state.initialEvents, state.filterSettings,
          eventType: eventType),
      eventType: eventType,
    );
  }

  void setKeyword(String keyword) {
    setFilterSettings(state.filterSettings.copyWith(keyword: keyword));
  }

  void setFilterSettings(FilterSettings filterSettings) {
    state = state.copyWith(
      filterSettings: filterSettings,
      sortedEvents: sortEvents(state.initialEvents, filterSettings),
    );
  }

  List<LincaEvent> sortEvents(
      List<LincaEvent> initialEvents, FilterSettings filterSettings,
      {EventType? eventType, List<ParticipationInfo>? participations}) {
    final EventType? type = eventType ?? state.eventType;
    List<LincaEvent> sortedEvents = initialEvents.where((LincaEvent event) {
      if (type == EventType.official) {
        return event.event is OfficialEvent;
      }
      if (type == EventType.unofficial) {
        return event.event is UnOfficialEvent;
      }
      return true;
    }).toList();

    if (filterSettings.isHiddenParticipationEvent) {
      sortedEvents = sortedEvents
          .excludingAddedEvents(participations ?? state.participations);
    }

    return sortedEvents.applyFilterSettings(filterSettings);
  }

  void updateParticipations(List<ParticipationInfo> newParticipations) {
    state = state.copyWith(
      participations: newParticipations,
      sortedEvents: state.filterSettings.isHiddenParticipationEvent
          ? sortEvents(state.initialEvents, state.filterSettings,
              participations: newParticipations)
          : state.sortedEvents,
    );
  }

  void updateEvents(List<LincaEvent> events) {
    state = state.copyWith(
      initialEvents: events,
      sortedEvents: sortEvents(events, state.filterSettings),
    );
  }

  Future<void> refresh(EventType eventType) async {
    switch (eventType) {
      case EventType.official:
        await ref.read(eventControllerProvider.notifier).refreshInBackground();
      case EventType.unofficial:
        await ref
            .read(userEventControllerProvider.notifier)
            .refreshInBackground();
    }
  }
}
