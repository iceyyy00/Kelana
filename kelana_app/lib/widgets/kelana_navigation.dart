import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/kelana_transitions.dart';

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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.htmlSurface.withValues(alpha: 0.98),
        border: Border(
            top: BorderSide(
                color: AppColors.htmlBorder.withValues(alpha: 0.55))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _items.map((item) {
              final active = item.$1 == currentPath;
              final color = active
                  ? AppColors.htmlPrimaryContainer
                  : AppColors.htmlTextTertiary;
              return Expanded(
                child: InkWell(
                  onTap: () {
                    if (active) return;
                    if (!KelanaNavigationGuard.canNavigate(context)) return;
                    context.go(item.$1);
                  },
                  child: SizedBox(
                    height: 58,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (item.$1 == '/profile')
                              SizedBox(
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
                                          margin: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFFAF7F2),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.account_circle_outlined,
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
                            else
                              Icon(item.$3, size: 21, color: color),
                            const SizedBox(height: 2),
                            Text(
                              item.$2,
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: color),
                            ),
                          ],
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
    );
  }
}
