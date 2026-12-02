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
        child: Material(
          color: AppColors.htmlSurface.withValues(alpha: 0.98),
          elevation: 8,
          shadowColor: Colors.black26,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(
              color: AppColors.htmlBorder.withValues(alpha: 0.55),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: kelanaFloatingNavBarHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _items.map((item) {
                final active = item.$1 == currentPath;
                final color = active
                    ? AppColors.htmlPrimaryContainer
                    : AppColors.htmlTextTertiary;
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
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOutCubic,
                                  width: 44,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? AppColors.htmlPrimaryContainer
                                            .withValues(alpha: 0.14)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: item.$1 == '/profile'
                                      ? SizedBox(
                                          width: 32,
                                          height: 32,
                                          child: Stack(
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppColors.htmlBorder,
                                                  ),
                                                  color: AppColors.htmlSurface,
                                                ),
                                                child: Center(
                                                  child: Container(
                                                    margin:
                                                        const EdgeInsets.all(3),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: Color(0xFFFAF7F2),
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
                                              Positioned(
                                                right: 1,
                                                bottom: 1,
                                                child: Container(
                                                  width: 9,
                                                  height: 9,
                                                  decoration: BoxDecoration(
                                                    color: AppColors.success,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Colors.white,
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      : Icon(item.$3, size: 21, color: color),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.$2,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: color,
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
    );
  }
}
