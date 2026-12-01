import 'package:flutter/material.dart';

class KelanaTransitionTokens {
  static const Duration pageForward = Duration(milliseconds: 280);
  static const Duration pageBackward = Duration(milliseconds: 220);
  static const Duration tab = Duration(milliseconds: 180);
  static const Duration sheetForward = Duration(milliseconds: 260);
  static const Duration sheetBackward = Duration(milliseconds: 200);
  static const Duration navigationCooldown = Duration(milliseconds: 350);

  static const Curve pageForwardCurve = Curves.easeOutCubic;
  static const Curve pageBackwardCurve = Curves.easeInCubic;
  static const Curve tabCurve = Curves.easeOut;
  static const Curve sheetForwardCurve = Curves.easeOutCubic;
  static const Curve sheetBackwardCurve = Curves.easeInCubic;
}
