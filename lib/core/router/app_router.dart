import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tracker_deportivo/features/home/presentation/screens/main_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/recording_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        name: 'main',
        builder: (context, state) => const MainScreen(),
      ),
      GoRoute(
        path: '/record/:type',
        name: 'record',
        builder: (context, state) {
          final type = state.pathParameters['type'] ?? 'running';
          return RecordingScreen(activityType: type);
        },
      ),
    ],
  );
});
