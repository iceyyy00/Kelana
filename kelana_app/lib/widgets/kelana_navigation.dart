import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/kelana_transitions.dart';

const kelanaFloatingNavBarHeight = 62.0;
const kelanaFloatingNavBarBottomMargin = 12.0;

double kelanaFloatingNavBarClearance(BuildContext context) =>
    kelanaFloatingNavBarHeight +
    kelanaFloatingNavBarBottomMargin +
    MediaQuery.of(context).padding.bottom;

class KelanaBottomNavigation extends StatelessWidget {
  final String currentPath;

  const KelanaBottomNavigation({super.key, required this.currentPath});

  static const _items = [
    ('/home', 'Home', Icons.explore_outlined),
    ('/chat', 'Plan', Icons.calendar_month_outlined),
    ('/trips', 'Trips', Icons.luggage_outlined),
    ('/saved', 'Saved', Icons.bookmark_border_rounded),
    ('/profile', 'Profile', Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          16,
          0,
          16,
          kelanaFloatingNavBarBottomMargin,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                height: kelanaFloatingNavBarHeight,
                decoration: BoxDecoration(
                  color: AppColors.navGlass,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: _items.map((item) {
                    final active = item.$1 == currentPath;
                    final color = active
                        ? AppColors.onPrimaryContainer
                        : AppColors.navIconInactive;
                    void handleTap() {
                      if (active) return;
                      if (!KelanaNavigationGuard.canNavigate(context)) return;
                      context.go(item.$1);
                    }

                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: active,
                        label: item.$2,
                        onTap: handleTap,
                        child: InkWell(
                          excludeFromSemantics: true,
                          customBorder: const StadiumBorder(),
                          onTap: handleTap,
                          child: SizedBox(
                            height: 58,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOutCubic,
                                      width: 44,
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? AppColors.primaryContainer
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: item.$1 == '/profile'
                                          ? SizedBox(
                                              width: 32,
                                              height: 32,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppColors.outline,
                                                  ),
                                                  color: AppColors.cardSurface,
                                                ),
                                                child: Center(
                                                  child: Container(
                                                    margin:
                                                        const EdgeInsets.all(3),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color:
                                                          AppColors.cardSurface,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .account_circle_outlined,
                                                      size: 20,
                                                      color: color,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Icon(item.$3,
                                              size: 21, color: color),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.$2,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: active
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: active
                                            ? AppColors.onPrimaryContainer
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
