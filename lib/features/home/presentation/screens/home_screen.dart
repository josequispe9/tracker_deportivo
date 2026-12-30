import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/recording_screen.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';

enum ActivityType { running, hiking }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<WeekData> _weeklyData = [];
  double _totalThisWeek = 0;
  int _activitiesThisWeek = 0;

  @override
  void initState() {
    super.initState();
    _loadWeeklyData();
  }

  Future<void> _loadWeeklyData() async {
    final db = ref.read(databaseServiceProvider);
    final activities = await db.getActivities();

    // Get last 8 weeks
    final now = DateTime.now();
    final weeks = <WeekData>[];

    for (int i = 7; i >= 0; i--) {
      final weekStart = now.subtract(Duration(days: now.weekday - 1 + (i * 7)));
      final weekEnd = weekStart.add(const Duration(days: 7));

      double totalKm = 0;
      int count = 0;

      for (final activity in activities) {
        if (activity.startTime.isAfter(weekStart) && activity.startTime.isBefore(weekEnd)) {
          totalKm += activity.distanceMeters / 1000;
          count++;
        }
      }

      weeks.add(WeekData(
        weekStart: weekStart,
        totalKm: totalKm,
        activityCount: count,
      ));
    }

    // This week stats
    final thisWeekStart = now.subtract(Duration(days: now.weekday - 1));
    double thisWeekKm = 0;
    int thisWeekCount = 0;
    for (final activity in activities) {
      if (activity.startTime.isAfter(thisWeekStart)) {
        thisWeekKm += activity.distanceMeters / 1000;
        thisWeekCount++;
      }
    }

    setState(() {
      _weeklyData = weeks;
      _totalThisWeek = thisWeekKm;
      _activitiesThisWeek = thisWeekCount;
    });
  }

  void _startActivity(BuildContext context, String type) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RecordingScreen(activityType: type),
      ),
    ).then((_) => _loadWeeklyData());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF8B9A6B),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'SISTEMA ACTIVO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF8B9A6B),
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'TRACKER DEPORTIVO',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE8E4DB),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 24),

              // Weekly volume chart
              _buildWeeklyChart(),

              const SizedBox(height: 24),

              const Text(
                'INICIAR ACTIVIDAD',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B6B65),
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),

              Expanded(
                child: Column(
                  children: [
                    _ActivityTypeCard(
                      type: ActivityType.running,
                      icon: Icons.directions_run,
                      color: const Color(0xFFD4A84B),
                      title: 'RUNNING',
                      subtitle: 'Terreno urbano / senderos',
                      onTap: () => _startActivity(context, 'running'),
                    ),
                    const SizedBox(height: 12),
                    _ActivityTypeCard(
                      type: ActivityType.hiking,
                      icon: Icons.terrain,
                      color: const Color(0xFF8B9A6B),
                      title: 'HIKING',
                      subtitle: 'Montana / elevacion media',
                      onTap: () => _startActivity(context, 'hiking'),
                    ),
                  ],
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyChart() {
    final maxKm = _weeklyData.isEmpty
        ? 10.0
        : _weeklyData.map((w) => w.totalKm).reduce((a, b) => a > b ? a : b);
    final chartMax = maxKm < 1 ? 10.0 : maxKm * 1.2;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3D3D36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'VOLUMEN SEMANAL',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF6B6B65),
                  letterSpacing: 1,
                  fontFamily: 'monospace',
                ),
              ),
              Text(
                '${_totalThisWeek.toStringAsFixed(1)} km esta semana',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFFD4A84B),
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 80,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _weeklyData.asMap().entries.map((entry) {
                final index = entry.key;
                final week = entry.value;
                final isCurrentWeek = index == _weeklyData.length - 1;
                final barHeight = chartMax > 0 ? (week.totalKm / chartMax) * 60 : 0.0;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (week.totalKm > 0)
                          Text(
                            week.totalKm.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 8,
                              color: isCurrentWeek
                                  ? const Color(0xFFD4A84B)
                                  : const Color(0xFF6B6B65),
                              fontFamily: 'monospace',
                            ),
                          ),
                        const SizedBox(height: 4),
                        Container(
                          height: barHeight < 4 && week.totalKm > 0 ? 4 : barHeight,
                          decoration: BoxDecoration(
                            color: isCurrentWeek
                                ? const Color(0xFFD4A84B)
                                : const Color(0xFF8B9A6B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _getWeekLabel(week.weekStart),
                          style: TextStyle(
                            fontSize: 9,
                            color: isCurrentWeek
                                ? const Color(0xFFD4A84B)
                                : const Color(0xFF6B6B65),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  String _getWeekLabel(DateTime weekStart) {
    final now = DateTime.now();
    final thisWeekStart = now.subtract(Duration(days: now.weekday - 1));
    final diff = thisWeekStart.difference(weekStart).inDays;

    if (diff == 0) return 'HOY';
    if (diff == 7) return '-1S';
    if (diff == 14) return '-2S';
    if (diff == 21) return '-3S';

    return '${weekStart.day}/${weekStart.month}';
  }
}

class WeekData {
  final DateTime weekStart;
  final double totalKm;
  final int activityCount;

  WeekData({
    required this.weekStart,
    required this.totalKm,
    required this.activityCount,
  });
}

class _ActivityTypeCard extends StatelessWidget {
  final ActivityType type;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActivityTypeCard({
    required this.type,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A26),
          border: Border.all(color: const Color(0xFF3D3D36)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 60,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF3D3D36),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE8E4DB),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6B6B65),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: Color(0xFF6B6B65),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
