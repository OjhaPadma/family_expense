import 'package:family_expense/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('follows the phone until the user chooses', () async {
    final c = await _container({});
    expect(c.read(themeModeProvider), ThemeMode.system);
  });

  test('reads a saved choice', () async {
    final c = await _container({'theme_mode': 'dark'});
    expect(c.read(themeModeProvider), ThemeMode.dark);
  });

  test('ignores an unreadable saved value', () async {
    final c = await _container({'theme_mode': 'purple'});
    expect(c.read(themeModeProvider), ThemeMode.system);
  });

  test('a new choice applies at once and is saved', () async {
    final c = await _container({});
    await c.read(themeModeProvider.notifier).set(ThemeMode.light);
    expect(c.read(themeModeProvider), ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'light');
  });

  test(
    'the dark theme uses the #121912 surface (dark green-black from the Stitch design)',
    () {
      expect(darkTheme.brightness, Brightness.dark);
      expect(darkTheme.colorScheme.surface, const Color(0xFF121912));
    },
  );
}
