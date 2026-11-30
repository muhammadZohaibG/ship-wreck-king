import 'package:flutter/material.dart';

import 'game_text.dart';

/// Short Urdu notification at the top of the screen.
void showToast(
  BuildContext context,
  String message, {
  bool good = true,
  Duration duration = const Duration(milliseconds: 1800),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  // Float near the top so it never covers the main buttons at the bottom.
  final mq = MediaQuery.of(context);
  final top = mq.padding.top + 112;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.up,
        margin: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          (mq.size.height - top - 64).clamp(16.0, double.infinity),
        ),
        backgroundColor: good
            ? const Color(0xF20A3A33)
            : const Color(0xF2451520),
        duration: duration,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: good ? const Color(0xFF19D98B) : const Color(0xFFFF4D57),
            width: 1.2,
          ),
        ),
        content: GameText(message, size: 16, align: TextAlign.center),
      ),
    );
}
