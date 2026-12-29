import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/core/constants/secrets.dart';
import 'package:tracker_deportivo/core/constants/supabase_config.dart';
import 'package:tracker_deportivo/core/theme/app_theme.dart';
import 'package:tracker_deportivo/features/home/presentation/screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize Mapbox
  MapboxOptions.setAccessToken(Secrets.mapboxPublicToken);

  // Initialize Supabase
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  runApp(
    const ProviderScope(
      child: TrackerDeportivoApp(),
    ),
  );
}

// Global Supabase client accessor
final supabase = Supabase.instance.client;

class TrackerDeportivoApp extends ConsumerWidget {
  const TrackerDeportivoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Tracker Deportivo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const HomeScreen(),
    );
  }
}
