import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

// TODO: Bundle the eight highlight JSON files in assets/lottie/.
// Never block reading or swiping when an optional effect is unavailable.
class HighlightEffect extends StatelessWidget {
  const HighlightEffect(this.name,
      {super.key, this.loop = false, this.fit = BoxFit.cover});

  final String name;
  final bool loop;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
        child: ExcludeSemantics(
            child: Lottie.asset(
      'assets/lottie/$name.json',
      key: ValueKey<String>(name),
      repeat: loop,
      fit: fit,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          const SizedBox.shrink(),
    )));
  }
}

class HighlightMonth extends StatelessWidget {
  const HighlightMonth(
      {super.key, required this.month, required this.fallback});
  final String month;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => Lottie.asset(
        'assets/lottie/live_ticket_calendar.json',
        repeat: false,
        fit: BoxFit.contain,
        frameBuilder: (BuildContext context, Widget child,
            LottieComposition? composition) {
          if (composition == null) return fallback;
          return Center(
              child: SizedBox.square(
                  dimension: 220,
                  child: Stack(fit: StackFit.expand, children: <Widget>[
                    child,
                    Align(
                        alignment: const Alignment(0, .18),
                        child: SizedBox(
                            width: 124,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(month,
                                    style: const TextStyle(
                                        color: Color(0xff782652),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 40))))),
                  ])));
        },
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            fallback,
      );
}
