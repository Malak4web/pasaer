import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_colors.dart';
import 'app_theme.dart';

enum BasaerThemeMode { light, dark, sepia }

class ThemeController extends StateNotifier<BasaerThemeMode> {
  static const _prefKey = 'basaer_theme_mode';

  ThemeController() : super(BasaerThemeMode.light) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw == 'dark') {
      state = BasaerThemeMode.dark;
    } else if (raw == 'sepia') {
      state = BasaerThemeMode.sepia;
    } else {
      state = BasaerThemeMode.light;
    }
  }

  Future<void> setMode(BasaerThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, mode.name);
  }

  Future<void> cycle() async {
    final next = switch (state) {
      BasaerThemeMode.light => BasaerThemeMode.sepia,
      BasaerThemeMode.sepia => BasaerThemeMode.dark,
      BasaerThemeMode.dark => BasaerThemeMode.light,
    };
    await setMode(next);
  }
}

final themeControllerProvider =
    StateNotifierProvider<ThemeController, BasaerThemeMode>((ref) {
  return ThemeController();
});

final currentThemeDataProvider = Provider<ThemeData>((ref) {
  final mode = ref.watch(themeControllerProvider);
  return switch (mode) {
    BasaerThemeMode.light => AppTheme.build(BasaerColors.light, Brightness.light),
    BasaerThemeMode.sepia => AppTheme.build(BasaerColors.sepia, Brightness.light),
    BasaerThemeMode.dark => AppTheme.build(BasaerColors.dark, Brightness.dark),
  };
});
