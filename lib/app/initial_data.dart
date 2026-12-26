import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../core/local/controller/calendar_event_controller.dart';
import '../core/network/providers.dart';

/// Preserve the dependency order: reference data, user, events, calendar.
Future<void> loadInitialData(ProviderContainer container) async {
  await Future.wait(<Future<List<Object>>>[
    container.read(badgeControllerProvider.future),
    container.read(groupControllerProvider.future),
    container.read(tagControllerProvider.future),
    container.read(venueControllerProvider.future),
  ]);
  final userSubscription =
      container.listen(userControllerProvider, (_, __) {});
  try {
    await container.read(userControllerProvider.future);
    final Future<List<Object>> events =
        container.read(eventControllerProvider.future);
    final userEventSubscription =
        container.listen(userEventControllerProvider, (_, __) {});
    try {
      await Future.wait(<Future<List<Object>>>[
        events,
        container.read(userEventControllerProvider.future),
        container.read(participationControllerProvider.future),
      ]);
    } finally {
      userEventSubscription.close();
    }
  } finally {
    userSubscription.close();
  }
  await container.read(calendarEventsProvider.future);
}
