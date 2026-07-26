import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/firebase_service.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, bool>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<bool> {
  // false = light mode, true = dark mode
  ThemeNotifier() : super(false) {
    init();
  }

  Future<void> init() async {
    try {
      final savedTheme = await FirebaseService.instance.getThemeMode();
      if (savedTheme != null) {
        state = savedTheme;
      }
    } catch (e) {
      // Fail silently
    }
  }

  Future<void> setTheme(bool isDark) async {
    state = isDark;
    try {
      await FirebaseService.instance.saveThemeMode(isDark);
    } catch (e) {
      // Fail silently
    }
  }
}
