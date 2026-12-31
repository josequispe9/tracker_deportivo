import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/features/home/presentation/screens/home_screen.dart';
import 'package:tracker_deportivo/features/history/presentation/screens/history_screen.dart';
import 'package:tracker_deportivo/features/stats/presentation/screens/stats_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/recording_screen.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _currentIndex = 0;
  bool _checkedActiveSession = false;

  final _screens = const [
    HomeScreen(),
    HistoryScreen(embedded: true),
    StatsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _checkForActiveSession();
  }

  Future<void> _checkForActiveSession() async {
    if (_checkedActiveSession) return;
    _checkedActiveSession = true;

    // Wait for widget to be mounted
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    final activityNotifier = ref.read(activityProvider.notifier);
    final restored = await activityNotifier.restoreSession();

    if (restored && mounted) {
      final activityState = ref.read(activityProvider);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => RecordingScreen(activityType: activityState.activityType),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1A),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(0xFF3D3D36), width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: const Color(0xFF1C1C1A),
          selectedItemColor: const Color(0xFFD4A84B),
          unselectedItemColor: const Color(0xFF6B6B65),
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontFamily: 'monospace',
            letterSpacing: 1,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontFamily: 'monospace',
            letterSpacing: 1,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'INICIO',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'HISTORIAL',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart),
              label: 'STATS',
            ),
          ],
        ),
      ),
    );
  }
}
