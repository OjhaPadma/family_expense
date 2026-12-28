import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The app bars and the Add button are orange in both themes, so what sits on
// them is always dark.
const _onOrangeBar = AppBarTheme(
  foregroundColor: Colors.black87,
  surfaceTintColor: Colors.transparent,
);
const _onOrangeButton = FloatingActionButtonThemeData(
  foregroundColor: Colors.black87,
);

/// The app's light theme. Screens keep their orange app bars; this sets the
/// rest of the colours.
final lightTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
  appBarTheme: _onOrangeBar,
  floatingActionButtonTheme: _onOrangeButton,
);

/// The dark theme. The PRD asks for #121212 surfaces rather than pure black.
final darkTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.deepPurple,
    brightness: Brightness.dark,
  ).copyWith(surface: const Color(0xFF121212)),
  scaffoldBackgroundColor: const Color(0xFF121212),
  appBarTheme: _onOrangeBar,
  floatingActionButtonTheme: _onOrangeButton,
);

/// The device's saved preferences. `main` overrides this with the real
/// instance; tests override it with a mock.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('Override sharedPreferencesProvider in main'),
);

const _themeKey = 'theme_mode';

/// Light, dark, or follow the phone. Saved on this device only (it is a
/// personal choice, not a family setting) and applied at once.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_themeKey);
    return ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_themeKey, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
