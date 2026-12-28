import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/core/theme/app_theme.dart';
import 'package:tracker_deportivo/core/router/app_router.dart';
import 'package:tracker_deportivo/data/local/database.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait during activities for better UX
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize local database
  await AppDatabase.initialize();

  runApp(
    const ProviderScope(
      child: TrackerDeportivoApp(),
    ),
  );
}

class TrackerDeportivoApp extends ConsumerWidget {
  const TrackerDeportivoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Tracker Deportivo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
