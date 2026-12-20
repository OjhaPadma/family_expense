import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Semantic colours that are not part of Material's [ColorScheme]: money in,
/// money out and the budget warning. Read them with `context.money`.
@immutable
class MoneyColors extends ThemeExtension<MoneyColors> {
  const MoneyColors({
    required this.saved,
    required this.over,
    required this.warning,
  });

  final Color saved;
  final Color over;
  final Color warning;

  static const light = MoneyColors(
    saved: Color(0xFF2E7D5B),
    over: Color(0xFFC0392B),
    warning: Color(0xFFB7791F),
  );
  static const dark = MoneyColors(
    saved: Color(0xFF5FCB95),
    over: Color(0xFFF07167),
    warning: Color(0xFFE0A94A),
  );

  @override
  MoneyColors copyWith({Color? saved, Color? over, Color? warning}) =>
      MoneyColors(
        saved: saved ?? this.saved,
        over: over ?? this.over,
        warning: warning ?? this.warning,
      );

  @override
  MoneyColors lerp(MoneyColors? other, double t) => other == null
      ? this
      : MoneyColors(
          saved: Color.lerp(saved, other.saved, t)!,
          over: Color.lerp(over, other.over, t)!,
          warning: Color.lerp(warning, other.warning, t)!,
        );
}

extension MoneyColorsContext on BuildContext {
  MoneyColors get money =>
      Theme.of(this).extension<MoneyColors>() ?? MoneyColors.light;
}

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF121212) : const Color(0xFFF2F5FB);
  final card = dark ? const Color(0xFF1C1F26) : Colors.white;
  final text = dark ? const Color(0xFFE8ECF5) : const Color(0xFF0F1B3D);
  final accent = dark ? const Color(0xFF8FA8F5) : const Color(0xFF1E3FA8);

  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF1E3FA8),
        brightness: brightness,
      ).copyWith(
        primary: accent,
        onPrimary: dark ? const Color(0xFF0B1B4A) : Colors.white,
        surface: background,
        onSurface: text,
        onSurfaceVariant: text.withValues(alpha: 0.7),
        surfaceContainerLowest: card,
        surfaceContainerHighest: dark
            ? const Color(0xFF262B36)
            : const Color(0xFFE3E9F6),
        error: dark ? const Color(0xFFF07167) : const Color(0xFFC0392B),
      );

  // One family, four sizes (28, 18, 14, 12), two weights.
  final textTheme = Typography.material2021().black
      .apply(bodyColor: text, displayColor: text)
      .copyWith(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        bodyMedium: TextStyle(fontSize: 14, color: text),
        bodySmall: TextStyle(fontSize: 12, color: text.withValues(alpha: 0.7)),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    textTheme: textTheme,
    extensions: [dark ? MoneyColors.dark : MoneyColors.light],
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: text,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shadowColor: accent.withValues(alpha: 0.25),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: scheme.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withValues(alpha: 0.16),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// The app's light theme: royal blue on soft blue-white surfaces.
final lightTheme = _build(Brightness.light);

/// The dark theme. The PRD asks for #121212 surfaces rather than pure black.
final darkTheme = _build(Brightness.dark);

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
