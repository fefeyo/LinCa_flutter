import 'package:flutter/material.dart';
import '../../highlight/view/live_ticket.dart';

class LincaVerticalBack extends StatelessWidget {
  const LincaVerticalBack({
    super.key,
    this.animationTag = '',
    required this.onClickFlip,
    required this.onClickClose,
  });

  final String animationTag;
  final VoidCallback onClickFlip;
  final VoidCallback onClickClose;

  @override
  Widget build(BuildContext context) => Hero(
        tag: animationTag,
        child: Card(
          color: const Color(0xff31203f),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: <Widget>[
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  CloseButton(color: Colors.white, onPressed: onClickClose),
                  IconButton(
                      icon: const Icon(Icons.sync, color: Colors.white),
                      onPressed: onClickFlip),
                ]),
            const Expanded(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(10, 0, 10, 12),
                    child: LiveTicket(scrollInside: true))),
          ]),
        ),
      );
}
