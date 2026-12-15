import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:linca_otaku_support/core/constants/analytics_screen.dart';
import 'package:linca_otaku_support/core/network/model/linca_badge.dart';
import 'package:linca_otaku_support/core/network/providers.dart';
import 'package:linca_otaku_support/core/utils/context_extension.dart';
import 'package:linca_otaku_support/core/utils/screen_analytics_manager.dart';
import 'package:linca_otaku_support/core/widgets/common/linca_interaction.dart';

@RoutePage()
class AcquiredBadgePage extends HookConsumerWidget with ScreenAnalyticsManager {
  const AcquiredBadgePage({
    super.key,
    this.selectable = false,
  });

  final bool selectable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    logScreen(AnalyticsScreen.acquiredBadgeList);

    final AsyncValue<Set<String>> ids = ref.watch(acquiredBadgeIdsProvider);
    final List<LincaBadge> earned = (ref.watch(badgeControllerProvider).value ??
            <LincaBadge>[])
        .where((LincaBadge b) => ids.asData?.value.contains(b.slug) == true)
        .toList()
      ..sort((LincaBadge a, LincaBadge b) => a.order.compareTo(b.order));
    final List<LincaBadge?> acquiredBadges = <LincaBadge?>[
      if (selectable) null,
      ...earned,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          selectable
              ? context.l10n.aqcuired_badge_title_select
              : context.l10n.aqcuired_badge_title_select,
          style: context.textTheme.titleMedium,
        ),
      ),
      body: ids.isLoading || ids.hasError || acquiredBadges.isEmpty
          ? Center(
              child: ids.hasError
                  ? IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: MaterialLocalizations.of(context)
                          .refreshIndicatorSemanticLabel,
                      onPressed: () => ref.invalidate(acquiredBadgeIdsProvider))
                  : ids.isLoading
                      ? const CircularProgressIndicator()
                      : Text(context.l10n.badge_list_empty_title,
                          style: context.textTheme.titleMedium))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: GridView.builder(
                itemCount: acquiredBadges.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemBuilder: (BuildContext context, int index) {
                  final LincaBadge? item = acquiredBadges[index];

                  return LincaInteractive(
                    builder:
                        (BuildContext context, WidgetStatesController states) =>
                            InkWell(
                      statesController: states,
                      borderRadius: BorderRadius.circular(8),
                      onTap: selectable
                          ? item != null
                              ? () => context.router.pop(item)
                              : () => context.router.pop(LincaBadge.unselected)
                          : null,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.grey,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: item == null
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    const Icon(Icons.cancel, size: 40),
                                    const SizedBox(height: 8),
                                    Text(
                                      context.l10n.common_no_selected,
                                      style: context.textTheme.bodySmall,
                                    ),
                                  ],
                                )
                              : Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      SizedBox(
                                        width: 60,
                                        height: 60,
                                        child: item.iconUrl.isNotEmpty
                                            ? CachedNetworkImage(
                                                imageUrl: item.iconUrl)
                                            : const Icon(
                                                Icons.device_unknown,
                                                size: 40,
                                              ),
                                      ),
                                      const SizedBox(height: 4),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8),
                                        child: Text(
                                          item.name,
                                          style: context.textTheme.labelSmall
                                              ?.copyWith(fontSize: 9),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
