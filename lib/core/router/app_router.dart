import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tracker_deportivo/features/home/presentation/screens/home_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/recording_screen.dart';
import 'package:tracker_deportivo/features/history/presentation/screens/history_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/record/:type',
        name: 'record',
        builder: (context, state) {
          final type = state.pathParameters['type'] ?? 'running';
          return RecordingScreen(activityType: type);
        },
      ),
      GoRoute(
        path: '/history',
        name: 'history',
        builder: (context, state) => const HistoryScreen(),
      ),
    ],
  );
});
