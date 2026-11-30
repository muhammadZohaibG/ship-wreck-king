import 'package:flutter/material.dart';

/// Fade-and-scale page transition used between all game screens.
class GameRoute<T> extends PageRouteBuilder<T> {
  GameRoute(Widget page)
    : super(
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(begin: 1.04, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );
}

extension GameNavigation on BuildContext {
  Future<T?> pushGame<T>(Widget page) =>
      Navigator.of(this).push<T>(GameRoute(page));

  Future<T?> replaceGame<T>(Widget page) =>
      Navigator.of(this).pushReplacement<T, Object?>(GameRoute(page));
}
