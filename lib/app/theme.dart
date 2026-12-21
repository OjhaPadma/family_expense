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
    required this.savedContainer,
    required this.onSavedContainer,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.overContainer,
    required this.onOverContainer,
  });

  final Color saved;
  final Color over;
  final Color warning;
  final Color savedContainer;
  final Color onSavedContainer;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color overContainer;
  final Color onOverContainer;

  static const light = MoneyColors(
    saved: Color(0xFF2E7D32),
    over: Color(0xFFC62828),
    warning: Color(0xFF835400),
    savedContainer: Color(0xFFE8F5E9),
    onSavedContainer: Color(0xFF1B5E20),
    warningContainer: Color(0xFFFFF8E1),
    onWarningContainer: Color(0xFF462B00),
    overContainer: Color(0xFFFFEBEE),
    onOverContainer: Color(0xFF8E0000),
  );
  static const dark = MoneyColors(
    saved: Color(0xFF81C784),
    over: Color(0xFFEF9A9A),
    warning: Color(0xFFFFD54F),
    savedContainer: Color(0xFF1B3B1E),
    onSavedContainer: Color(0xFFC8E6C9),
    warningContainer: Color(0xFF3D2E0A),
    onWarningContainer: Color(0xFFFFE082),
    overContainer: Color(0xFF4A1818),
    onOverContainer: Color(0xFFFFCDD2),
  );

  @override
  MoneyColors copyWith({
    Color? saved,
    Color? over,
    Color? warning,
    Color? savedContainer,
    Color? onSavedContainer,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? overContainer,
    Color? onOverContainer,
  }) => MoneyColors(
    saved: saved ?? this.saved,
    over: over ?? this.over,
    warning: warning ?? this.warning,
    savedContainer: savedContainer ?? this.savedContainer,
    onSavedContainer: onSavedContainer ?? this.onSavedContainer,
    warningContainer: warningContainer ?? this.warningContainer,
    onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    overContainer: overContainer ?? this.overContainer,
    onOverContainer: onOverContainer ?? this.onOverContainer,
  );

  @override
  MoneyColors lerp(MoneyColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return MoneyColors(
      saved: l(saved, other.saved),
      over: l(over, other.over),
      warning: l(warning, other.warning),
      savedContainer: l(savedContainer, other.savedContainer),
      onSavedContainer: l(onSavedContainer, other.onSavedContainer),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
      overContainer: l(overContainer, other.overContainer),
      onOverContainer: l(onOverContainer, other.onOverContainer),
    );
  }
}

extension MoneyColorsContext on BuildContext {
  MoneyColors get money =>
      Theme.of(this).extension<MoneyColors>() ?? MoneyColors.light;
}

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  // Colours from the Stitch design: soft green-tinted surfaces and a green
  // accent (the same green for the Add button).
  final background = dark ? const Color(0xFF121912) : const Color(0xFFF4FAF4);
  final card = dark ? const Color(0xFF1E1E1E) : Colors.white;
  final text = dark ? const Color(0xFFF4EFEA) : const Color(0xFF241912);
  final accent = dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
  final outline = dark ? const Color(0xFF3D3834) : const Color(0xFFDEC1AF);
  const brandGreen = Color(0xFF2E7D32);

  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E7D32),
        brightness: brightness,
      ).copyWith(
        primary: accent,
        onPrimary: dark ? const Color(0xFF003909) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF1B3B1E)
            : const Color(0xFFE8F5E9),
        onPrimaryContainer: dark
            ? const Color(0xFFC8E6C9)
            : const Color(0xFF1B5E20),
        outlineVariant: outline,
        surface: background,
        onSurface: text,
        onSurfaceVariant: dark
            ? const Color(0xFFC9BFB7)
            : const Color(0xFF574235),
        surfaceContainerLowest: card,
        surfaceContainerHighest: dark
            ? const Color(0xFF283529)
            : const Color(0xFFEFF7F0),
        error: dark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828),
      );

  // One family, four sizes (28, 18, 14, 12), two weights.
  final textTheme = Typography.material2021().black
      .apply(bodyColor: text, displayColor: text)
      .copyWith(
        // Recursive is a variable font; wght picks the weight.
        headlineMedium: TextStyle(
          fontFamily: 'Recursive',
          fontSize: 28,
          fontWeight: FontWeight.w700,
          fontVariations: const [FontVariation('wght', 700)],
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
    fontFamily: 'Poppins',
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
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: outline),
      ),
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
      backgroundColor: dark ? accent : brandGreen,
      foregroundColor: scheme.onPrimary,
      shape: const CircleBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
    ),
    dividerTheme: DividerThemeData(color: outline, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// The app's light theme: green on soft green-white surfaces (Stitch design).
final lightTheme = _build(Brightness.light);

/// The dark theme. Stitch uses #121912 (a green-tinged near-black) rather than pure black.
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
