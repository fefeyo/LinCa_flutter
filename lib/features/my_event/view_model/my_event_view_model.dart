import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:linca_otaku_support/core/models/filter_settings.dart';
import 'package:linca_otaku_support/core/models/linca_event.dart';
import 'package:linca_otaku_support/core/utils/linca_event_extension.dart';
import '../../../core/utils/event_filter.dart';
import '../../../core/network/model/participation_info.dart';
import '../../../core/network/providers.dart';
import '../data/my_event_state.dart';

final StateNotifierProvider<MyEventViewModel, MyEventState>
    myEventViewModelProvider =
    StateNotifierProvider<MyEventViewModel, MyEventState>((Ref ref) {
  final List<LincaEvent> officialEvents =
      ref.read(eventControllerProvider).value ?? <LincaEvent>[];
  final List<LincaEvent> originalEvents =
      ref.read(userEventControllerProvider).value ?? <LincaEvent>[];
  final List<ParticipationInfo> participations =
      ref.read(participationControllerProvider).value ?? <ParticipationInfo>[];

  final MyEventViewModel viewModel = MyEventViewModel(
    <LincaEvent>[...officialEvents, ...originalEvents],
    participations,
  );

  ref.listen(combinedEventProvider, (_, List<LincaEvent> next) {
    viewModel.updateAllEvents(next);
  });

  ref.listen(participationControllerProvider,
      (_, AsyncValue<List<ParticipationInfo>> next) {
    final List<ParticipationInfo> newParticipations =
        next.value ?? <ParticipationInfo>[];
    viewModel.updateParticipations(newParticipations);
  });

  return viewModel;
});

class MyEventViewModel extends StateNotifier<MyEventState> {
  MyEventViewModel(
      List<LincaEvent> allEvents, List<ParticipationInfo> participations)
      : super(
          MyEventState(
            allEvents: allEvents,
            sortedEvents: allEvents.sortWithDisplayOrder(),
            participations: participations,
          ),
        );

  void setFilterSettings(FilterSettings filterSettings) {
    state = state.copyWith(
      filterSettings: filterSettings,
      sortedEvents: sortEvents(filterSettings: filterSettings),
    );
  }

  void setKeyword(String keyword) {
    setFilterSettings(state.filterSettings.copyWith(keyword: keyword));
  }

  List<LincaEvent> sortEvents({
    required FilterSettings filterSettings,
    List<LincaEvent> targetList = const <LincaEvent>[],
  }) {
    final List<LincaEvent> baseEvents = targetList.isNotEmpty
        ? List<LincaEvent>.of(targetList)
        : List<LincaEvent>.of(state.allEvents);
    return baseEvents
        .filterWithEventVisibility(filterSettings)
        .applyFilterSettings(filterSettings);
  }

  void updateAllEvents(List<LincaEvent> newAllEvents) {
    final List<LincaEvent> allEvents = List<LincaEvent>.of(newAllEvents);

    state = state.copyWith(
      allEvents: allEvents,
      sortedEvents: sortEvents(
        filterSettings: state.filterSettings,
        targetList: newAllEvents,
      ),
    );
  }

  void updateParticipations(List<ParticipationInfo> newParticipations) {
    final List<ParticipationInfo> parcitipations =
        List<ParticipationInfo>.of(newParticipations);

    state = state.copyWith(
      participations: parcitipations,
      sortedEvents: sortEvents(filterSettings: state.filterSettings),
    );
  }
}
