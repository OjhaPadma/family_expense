import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/theme.dart';
import 'main.dart' show MyApp;
import 'sample/sample_data.dart';

/// The public sample app: a made-up family, no sign-in and no Supabase.
/// Build it with `flutter build apk --release -t lib/main_sample.dart`.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...sampleOverrides(),
      ],
      child: const MyApp(),
    ),
  );
}
