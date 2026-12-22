import '../../core/models/linca_event.dart';
import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:linca_otaku_support/core/models/linca_user.dart';
import 'package:linca_otaku_support/features/linca_detail/data/linca_detail_state.dart';
import 'package:linca_otaku_support/features/linca_detail/view_model/linca_detail_view_model.dart';

import '../../core/widgets/common/flip_card.dart';
import '../../core/auth/providers.dart';
import '../my_page/view/linca_vertical.dart';
import '../my_page/view/linca_vertical_back.dart';

@RoutePage()
class LincaDetailPage extends HookConsumerWidget {
  const LincaDetailPage({
    super.key,
    required this.lincaUser,
    this.animationTag = '',
  });

  final LincaUser lincaUser;
  final String animationTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final bool ownCard = lincaUser.user.id.isNotEmpty &&
        lincaUser.user.id == ref.watch(uidProvider);
    final LincaDetailState state = ref.watch(lincaDetailViewModelProvider);
    final LincaDetailViewModel viewModel =
        ref.read(lincaDetailViewModelProvider.notifier);
    final ValueNotifier<bool> isFront = useState(true);

    useEffect(() {
      Future<void>.microtask(() {
        if (ownCard) viewModel.setUpcomingEvent(lincaUser.user.id);
      });

      return null;
    }, <Object?>[ownCard, viewModel]);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: <Widget>[
              FlipCard(
                front: LincaVertical(
                  lincaUser: lincaUser,
                  upcomingEvents:
                      ownCard ? state.upcomingEvents : const <LincaEvent>[],
                  isFullScreen: true,
                  animationTag: animationTag,
                  onClickFlip: ownCard ? () => isFront.value = false : null,
                  onClickClose: () {
                    SystemChrome.setEnabledSystemUIMode(
                        SystemUiMode.edgeToEdge);
                    context.router.pop();
                  },
                ),
                back: LincaVerticalBack(
                  animationTag: animationTag,
                  onClickFlip: () => isFront.value = !isFront.value,
                  onClickClose: () {
                    SystemChrome.setEnabledSystemUIMode(
                        SystemUiMode.edgeToEdge);
                    context.router.pop();
                  },
                ),
                isFront: !ownCard || isFront.value,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
