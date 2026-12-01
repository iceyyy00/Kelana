import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'transition_tokens.dart';

class KelanaNavigationGuard {
  static DateTime? _lastNavigationTime;

  static bool canNavigate(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final now = DateTime.now();
    if (_lastNavigationTime != null &&
        now.difference(_lastNavigationTime!) <
            KelanaTransitionTokens.navigationCooldown) {
      return false;
    }
    _lastNavigationTime = now;
    return true;
  }
}

CustomTransitionPage<void> kelanaPage({
  required LocalKey key,
  required Widget child,
  bool tab = false,
}) {
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration:
        tab ? KelanaTransitionTokens.tab : KelanaTransitionTokens.pageForward,
    reverseTransitionDuration:
        tab ? KelanaTransitionTokens.tab : KelanaTransitionTokens.pageBackward,
    child: child,
    transitionsBuilder: (
      context,
      animation,
      secondaryAnimation,
      child,
    ) {
      if (tab) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: KelanaTransitionTokens.tabCurve,
          ),
          child: child,
        );
      }

      final primarySlide = Tween<Offset>(
        begin: const Offset(1.0, 0),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: animation,
          curve: KelanaTransitionTokens.pageForwardCurve,
          reverseCurve: KelanaTransitionTokens.pageBackwardCurve,
        ),
      );

      final secondarySlide = Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.20, 0),
      ).animate(
        CurvedAnimation(
          parent: secondaryAnimation,
          curve: KelanaTransitionTokens.pageForwardCurve,
          reverseCurve: KelanaTransitionTokens.pageBackwardCurve,
        ),
      );

      final fade = Tween<double>(begin: 0.92, end: 1).animate(
        CurvedAnimation(
          parent: animation,
          curve: KelanaTransitionTokens.pageForwardCurve,
          reverseCurve: KelanaTransitionTokens.pageBackwardCurve,
        ),
      );

      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: secondarySlide,
          child: SlideTransition(
            position: primarySlide,
            child: child,
          ),
        ),
      );
    },
  );
}
