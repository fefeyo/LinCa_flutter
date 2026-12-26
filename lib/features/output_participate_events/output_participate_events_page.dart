import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:linca_otaku_support/core/utils/context_extension.dart';
import 'package:linca_otaku_support/core/utils/list_extension.dart';
import 'package:linca_otaku_support/core/utils/participation_extension.dart';
import 'package:linca_otaku_support/features/output_participate_events/data/output_participate_events_state.dart';
import 'package:linca_otaku_support/features/output_participate_events/view/output_participate_event_page.dart';
import 'package:linca_otaku_support/features/output_participate_events/view_model/output_participate_events_view_model.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../core/models/filter_settings.dart';
import '../../core/models/linca_event.dart';
import '../../core/router/app_router.gr.dart';

@RoutePage()
class OutputParticipateEventsPage extends HookConsumerWidget {
  const OutputParticipateEventsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OutputParticipateEventsState state =
        ref.watch(outputParticipateEventsViewModelProvider);
    final OutputParticipateEventsViewModel viewModel =
        ref.read(outputParticipateEventsViewModelProvider.notifier);
    final ValueNotifier<bool> isSearching = useState(false);
    final TextEditingController searchController = useTextEditingController();
    final List<LincaEvent> participatedEvents = state.sortedEvents
        .where(
          (LincaEvent event) => state.participations.hasEventId(event.event.id),
        )
        .toList();
    final List<List<LincaEvent>> pages = participatedEvents.chunk(10);
    final PageController pageController = usePageController();
    final List<GlobalKey> pageKeys = List<GlobalKey>.generate(
      pages.length,
      (_) => GlobalKey(),
    );

    return Scaffold(
      appBar: AppBar(
        title: isSearching.value
            ? TextField(
                controller: searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: context.l10n.hint_choose_official_event_keyword,
                  border: InputBorder.none,
                ),
                style: context.textTheme.bodyMedium,
                onChanged: (String value) {
                  viewModel.setKeyword(value);
                },
              )
            : Text(
                context.l10n.event_output_title,
                style: context.textTheme.titleMedium,
              ),
        actions: <Widget>[
          IconButton(
            onPressed: () async {
              final FilterSettings? result = await context.router.push(
                EventSortFilterRoute(
                  initialSettings: state.filterSettings,
                  needInputArea: true,
                  needHiddenOriginalEventArea: true,
                  needDisplayOrderArea: true,
                  needParticipationArea: true,
                  needEventTypeArea: true,
                  needTagsArea: true,
                ),
              );
              if (result != null) {
                viewModel.setFilterSettings(result);
              }
            },
            icon: const Icon(Icons.sort),
          ),
          IconButton(
            icon: Icon(isSearching.value ? Icons.close : Icons.search),
            onPressed: () {
              isSearching.value = !isSearching.value;
              if (!isSearching.value) {
                searchController.clear();
                viewModel.setKeyword('');
              }
            },
          ),
        ],
      ),
      body: state.sortedEvents.isEmpty
          ? Center(
              child: Text(
                context.l10n.event_list_empty_title,
                style: context.textTheme.titleMedium,
              ),
            )
          : SafeArea(
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: PageView(
                      controller: pageController,
                      children: pages
                          .mapIndexed((int pageIndex, List<LincaEvent> page) {
                        final GlobalKey pageKey = pageKeys[pageIndex];
                        return RepaintBoundary(
                          key: pageKey,
                          child: OutputParticipateEventPage(events: page),
                        );
                      }).toList(),
                    ),
                  ),
                  SmoothPageIndicator(
                    controller: pageController,
                    count: pages.length,
                    effect: WormEffect(
                      dotHeight: 8,
                      dotWidth: 8,
                      spacing: 12,
                      activeDotColor: context.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final GlobalKey key = pageKeys[pageController.page!.round()];
          final Uint8List png = await _capture(key);

          if (!context.mounted) return;
          _saveImageToGallery(context, png);
        },
        child: const Icon(Icons.camera_alt),
      ),
    );
  }

  Future<Uint8List> _capture(GlobalKey key) async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData byteData =
        (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return byteData.buffer.asUint8List();
  }

  Future<void> _saveImageToGallery(
    BuildContext context,
    Uint8List pngBytes,
  ) async {
    // Android 10+ saves app-generated images through MediaStore.
    if (Theme.of(context).platform == TargetPlatform.android) {
      const MethodChannel gallery = MethodChannel('com.fefeyo.linca/gallery');
      final bool? legacy =
          await gallery.invokeMethod<bool>('requiresLegacyWrite');
      if (legacy == true && !(await Permission.storage.request()).isGranted) {
        if (!context.mounted) return;
        context.showErrorSnackBar(
            message: context.l10n.picture_save_permission_disabled);
        return;
      }
    }

    final Map<Object?, Object?> result = await ImageGallerySaverPlus.saveImage(
      pngBytes,
      quality: 100,
      name: 'linca_events_${DateTime.now().millisecondsSinceEpoch}',
    );

    if (!context.mounted) return;

    if (result['isSuccess'] == true) {
      context.showSuccessSnackBar(
        message: context.l10n.picture_saved,
        duration: const Duration(milliseconds: 1500),
      );
    } else {
      context.showErrorSnackBar(
        message: context.l10n.picture_save_failed,
        duration: const Duration(milliseconds: 1500),
      );
    }
  }
}
