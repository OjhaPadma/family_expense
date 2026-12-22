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

  // Teal & Slate palette. Light values are darkened a little from the mockup
  // so 14-16 px amounts keep 4.5:1 contrast on white.
  static const light = MoneyColors(
    saved: Color(0xFF1F8A4C),
    over: Color(0xFFC93B3B),
    warning: Color(0xFF9A6212),
    savedContainer: Color(0xFFE3F4EA),
    onSavedContainer: Color(0xFF14532D),
    warningContainer: Color(0xFFFFF4DC),
    onWarningContainer: Color(0xFF5C3A00),
    overContainer: Color(0xFFFDEBEB),
    onOverContainer: Color(0xFF8A1F1F),
  );
  static const dark = MoneyColors(
    saved: Color(0xFF6FD39A),
    over: Color(0xFFF08A8A),
    warning: Color(0xFFF2C26B),
    savedContainer: Color(0xFF12301F),
    onSavedContainer: Color(0xFFC6F0D6),
    warningContainer: Color(0xFF3A2C0C),
    onWarningContainer: Color(0xFFFBE3B0),
    overContainer: Color(0xFF451A1A),
    onOverContainer: Color(0xFFFAD0D0),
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
  // Teal & Slate: cool slate-tinted neutrals and one teal brand colour.
  final background = dark ? const Color(0xFF0E1618) : const Color(0xFFF5F8F8);
  final card = dark ? const Color(0xFF162225) : Colors.white;
  final text = dark ? const Color(0xFFE6EEF0) : const Color(0xFF12202A);
  final secondaryText = dark
      ? const Color(0xFF9FB0B5)
      : const Color(0xFF52636E);
  final accent = dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
  final outline = dark ? const Color(0xFF263538) : const Color(0xFFD9E3E3);

  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF0F766E),
        brightness: brightness,
      ).copyWith(
        primary: accent,
        onPrimary: dark ? const Color(0xFF042F2A) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF123733)
            : const Color(0xFFE1F1EF),
        onPrimaryContainer: dark
            ? const Color(0xFFB8F5EA)
            : const Color(0xFF0A4A45),
        outlineVariant: outline,
        surface: background,
        onSurface: text,
        onSurfaceVariant: secondaryText,
        surfaceContainerLowest: card,
        surfaceContainerHighest: dark
            ? const Color(0xFF1F3033)
            : const Color(0xFFEAF1F1),
        error: dark ? const Color(0xFFF08A8A) : const Color(0xFFC93B3B),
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
        bodySmall: TextStyle(fontSize: 12, color: secondaryText),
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
      backgroundColor: accent,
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

/// The app's light theme: teal on cool slate-white surfaces (Teal & Slate).
final lightTheme = _build(Brightness.light);

/// The dark theme. Teal & Slate uses #0E1618 (a teal-tinged near-black) rather than pure black.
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
