import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import 'mini_audio_player.dart';

/// الهيكل الرئيسي للتطبيق: شريط تنقل سفلي زجاجي عائم + مشغّل صوتي مصغّر
class BasaerAppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const BasaerAppShell({super.key, required this.navigationShell});

  static const _tabs = [
    (label: 'الرئيسية', icon: Icons.home_rounded),
    (label: 'المصحف', icon: Icons.menu_book_rounded),
    (label: 'الصوتيات', icon: Icons.headphones_rounded),
    (label: 'المرئيات', icon: Icons.play_circle_filled_rounded),
    (label: 'استكشف', icon: Icons.grid_view_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: bottomPad > 0 ? bottomPad : 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniAudioPlayer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    height: 66,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.glassStrong,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: c.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: List.generate(_tabs.length, (index) {
                        final selected = navigationShell.currentIndex == index;
                        final tab = _tabs[index];
                        return Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              navigationShell.goBranch(
                                index,
                                initialLocation: index == navigationShell.currentIndex,
                              );
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  width: 40,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: selected ? c.primarySoft : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Icon(
                                    tab.icon,
                                    size: 21,
                                    color: selected ? c.primary : c.text3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tab.label,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight:
                                        selected ? FontWeight.w700 : FontWeight.w600,
                                    color: selected ? c.primary : c.text3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
