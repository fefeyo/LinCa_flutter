import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:linca_otaku_support/core/constants/analytics_event.dart';

import 'package:linca_otaku_support/core/utils/event_analytics_manager.dart';

import 'view/year_select_page.dart';
import 'view/recap_story.dart';

@RoutePage()
class HighlightPage extends HookConsumerWidget with EventAnalyticsManager {
  const HighlightPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PageController pageController = usePageController();
    final ValueNotifier<int> currentPage = useState(0);

    final ValueNotifier<bool> starting = useState(false);
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final AnimationController opening = useAnimationController(
      duration: const Duration(milliseconds: 1350),
      initialValue: 1,
    );

    void start() {
      if (!pageController.hasClients || opening.isAnimating) return;
      if (reduced) {
        pageController.jumpToPage(1);
      } else {
        starting.value = true;
        opening.forward(from: 0);
        pageController.animateToPage(1,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic);
      }
    }

    return Scaffold(
      body: PageView(
        controller: pageController,
        physics: currentPage.value == 0
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        onPageChanged: (int page) {
          logEvent(
              event: page > currentPage.value
                  ? AnalyticsEvent.highlightNextClick
                  : AnalyticsEvent.highlightBackClick);
          if (page != 1) starting.value = false;
          currentPage.value = page;
        },
        children: <Widget>[
          YearSelectPage(onNext: start),
          AnimatedBuilder(
              animation: opening,
              child: RecapStory(
                  chapter: 0,
                  active: currentPage.value == 1,
                  opening: starting.value),
              builder: (BuildContext context, Widget? child) {
                final double t = reduced ? 1 : opening.value;

                return ClipRect(
                    child: Stack(fit: StackFit.expand, children: <Widget>[
                  child!,
                  if (t < 1)
                    IgnorePointer(
                        child: CustomPaint(painter: _OpeningLights(t))),
                ]));
              }),
          for (int chapter = 1; chapter < RecapStory.chapterCount; chapter++)
            RecapStory(
                chapter: chapter, active: currentPage.value == chapter + 1),
        ],
      ),
    );
  }
}

class _OpeningLights extends CustomPainter {
  const _OpeningLights(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final double t = ((progress - .15) / .85).clamp(0.0, 1.0);
    final Offset center = size.center(Offset.zero);
    final double radius = size.longestSide * .65;
    final Paint paint = Paint()
      ..shader = RadialGradient(colors: <Color>[
        const Color(0xffffa5ce).withValues(alpha: .35 * math.sin(t * math.pi)),
        Colors.transparent,
      ]).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawRect(Offset.zero & size, paint);
    paint.shader = null;
    for (int i = 0; i < 44; i++) {
      final double travel = Curves.easeOutCubic.transform(t);
      final Offset position = center +
          Offset.fromDirection(
              i * 2.4, radius * (.12 + travel * (.35 + (i % 7) * .11)));
      final double r = (3 + i % 6) * math.sin(t * math.pi);
      paint.color =
          i.isEven ? const Color(0xffffdfa9) : const Color(0xffffbcde);
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(t * math.pi + i);
      canvas.drawPath(
          Path()
            ..moveTo(0, -r)
            ..lineTo(r * .25, -r * .25)
            ..lineTo(r, 0)
            ..lineTo(r * .25, r * .25)
            ..lineTo(0, r)
            ..lineTo(-r * .25, r * .25)
            ..lineTo(-r, 0)
            ..lineTo(-r * .25, -r * .25)
            ..close(),
          paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_OpeningLights oldDelegate) =>
      progress != oldDelegate.progress;
}
