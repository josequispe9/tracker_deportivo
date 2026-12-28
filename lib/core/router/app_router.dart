import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tracker_deportivo/features/home/presentation/screens/home_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/activity_recording_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/activity_detail_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/activity_summary_screen.dart';
import 'package:tracker_deportivo/features/map/presentation/screens/map_screen.dart';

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
          return ActivityRecordingScreen(activityType: type);
        },
      ),
      GoRoute(
        path: '/activity/:id',
        name: 'activity-detail',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ActivityDetailScreen(activityId: id);
        },
      ),
      GoRoute(
        path: '/activity/:id/summary',
        name: 'activity-summary',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ActivitySummaryScreen(activityId: id);
        },
      ),
      GoRoute(
        path: '/map',
        name: 'map',
        builder: (context, state) => const MapScreen(),
      ),
    ],
  );
});
