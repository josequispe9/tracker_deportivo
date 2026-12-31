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
  List<WeekData> _runningData = [];
  List<WeekData> _hikingData = [];
  double _runningThisWeek = 0;
  double _hikingThisWeek = 0;
  bool _useFakeData = false;
  int? _selectedWeekIndex;

  @override
  void initState() {
    super.initState();
    _loadWeeklyData();
  }

  Future<void> _loadWeeklyData() async {
    final db = ref.read(databaseServiceProvider);
    final activities = await db.getActivities();

    final now = DateTime.now();
    final runningWeeks = <WeekData>[];
    final hikingWeeks = <WeekData>[];

    // Fake data for visualization
    final fakeRunning = <double>[12.5, 8.0, 15.2, 6.0, 10.8, 18.3, 5.5, 14.0];
    final fakeHiking = <double>[0.0, 0.0, 8.5, 0.0, 0.0, 12.0, 0.0, 0.0];

    for (int i = 7; i >= 0; i--) {
      final weekStart = now.subtract(Duration(days: now.weekday - 1 + (i * 7)));
      final weekEnd = weekStart.add(const Duration(days: 7));

      double runningKm = 0;
      double hikingKm = 0;

      for (final activity in activities) {
        if (activity.startTime.isAfter(weekStart) && activity.startTime.isBefore(weekEnd)) {
          if (activity.type == 'running') {
            runningKm += activity.distanceMeters / 1000;
          } else if (activity.type == 'hiking') {
            hikingKm += activity.distanceMeters / 1000;
          }
        }
      }

      final weekIndex = 7 - i;
      runningWeeks.add(WeekData(
        weekStart: weekStart,
        totalKm: _useFakeData ? fakeRunning[weekIndex] : runningKm,
        activityCount: 0,
      ));
      hikingWeeks.add(WeekData(
        weekStart: weekStart,
        totalKm: _useFakeData ? fakeHiking[weekIndex] : hikingKm,
        activityCount: 0,
      ));
    }

    setState(() {
      _runningData = runningWeeks;
      _hikingData = hikingWeeks;
      _runningThisWeek = _useFakeData ? fakeRunning.last : runningWeeks.last.totalKm;
      _hikingThisWeek = _useFakeData ? fakeHiking.last : hikingWeeks.last.totalKm;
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

              // Weekly volume chart (both activities)
              _buildCombinedChart(),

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

  Widget _buildCombinedChart() {
    const double chartMax = 70.0; // Fixed Y axis 0-70 km
    const double leftPadding = 32.0; // Space for Y axis labels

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
              Row(
                children: [
                  Container(width: 8, height: 3, decoration: BoxDecoration(color: const Color(0xFFD4A84B), borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 4),
                  const Text('RUN', style: TextStyle(fontSize: 9, color: Color(0xFFD4A84B), fontFamily: 'monospace')),
                  const SizedBox(width: 10),
                  Container(width: 8, height: 3, decoration: BoxDecoration(color: const Color(0xFF8B9A6B), borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 4),
                  const Text('HIKE', style: TextStyle(fontSize: 9, color: Color(0xFF8B9A6B), fontFamily: 'monospace')),
                ],
              ),
            ],
          ),
          // Show selected week info
          if (_selectedWeekIndex != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1A),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF3D3D36)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _getWeekLabel(_runningData[_selectedWeekIndex!].weekStart),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF6B6B65), fontFamily: 'monospace'),
                  ),
                  const SizedBox(width: 16),
                  Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFD4A84B), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(
                    '${_runningData[_selectedWeekIndex!].totalKm.toStringAsFixed(1)} km',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFD4A84B), fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                  ),
                  const SizedBox(width: 16),
                  Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFF8B9A6B), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(
                    '${_hikingData[_selectedWeekIndex!].totalKm.toStringAsFixed(1)} km',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF8B9A6B), fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: Row(
              children: [
                // Y axis labels
                SizedBox(
                  width: leftPadding,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('70', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                      const Text('50', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                      const Text('30', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                      const Text('10', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                      const Text('0', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Chart area
                Expanded(
                  child: GestureDetector(
                    onTapDown: (details) {
                      if (_runningData.isEmpty) return;
                      final chartWidth = context.size!.width - leftPadding - 24 - 16; // Subtract padding
                      final tapX = details.localPosition.dx;
                      final stepX = chartWidth / (_runningData.length - 1).clamp(1, _runningData.length);
                      final index = (tapX / stepX).round().clamp(0, _runningData.length - 1);
                      setState(() => _selectedWeekIndex = index);
                    },
                    child: CustomPaint(
                      size: const Size(double.infinity, 200),
                      painter: _DualLineChartPainter(
                        runningData: _runningData,
                        hikingData: _hikingData,
                        maxValue: chartMax,
                        selectedIndex: _selectedWeekIndex,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: leftPadding + 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _runningData.asMap().entries.map((entry) {
                final index = entry.key;
                final week = entry.value;
                final isSelected = _selectedWeekIndex == index;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedWeekIndex = _selectedWeekIndex == index ? null : index),
                    child: Text(
                      _getWeekLabel(week.weekStart),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8,
                        color: isSelected ? const Color(0xFFD4A84B) : const Color(0xFF6B6B65),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontFamily: 'monospace',
                      ),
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

class _DualLineChartPainter extends CustomPainter {
  final List<WeekData> runningData;
  final List<WeekData> hikingData;
  final double maxValue;
  final int? selectedIndex;

  static const runningColor = Color(0xFFD4A84B);
  static const hikingColor = Color(0xFF8B9A6B);

  _DualLineChartPainter({
    required this.runningData,
    required this.hikingData,
    required this.maxValue,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (runningData.isEmpty && hikingData.isEmpty) return;

    final chartHeight = size.height - 16;
    final chartWidth = size.width;
    final dataLength = runningData.length;
    final stepX = chartWidth / (dataLength - 1).clamp(1, dataLength);

    // Draw horizontal grid lines
    final gridPaint = Paint()
      ..color = const Color(0xFF3D3D36)
      ..strokeWidth = 0.5;

    for (int i = 0; i <= 4; i++) {
      final y = chartHeight * i / 4;
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    // Draw vertical line for selected week
    if (selectedIndex != null && selectedIndex! < dataLength) {
      final x = dataLength == 1 ? chartWidth / 2 : selectedIndex! * stepX;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, chartHeight),
        Paint()
          ..color = const Color(0xFF6B6B65)
          ..strokeWidth = 1,
      );
    }

    // Draw hiking first (behind)
    _drawLine(canvas, hikingData, chartHeight, chartWidth, stepX, hikingColor, false);
    // Draw running on top
    _drawLine(canvas, runningData, chartHeight, chartWidth, stepX, runningColor, true);
  }

  void _drawLine(Canvas canvas, List<WeekData> data, double chartHeight, double chartWidth, double stepX, Color color, bool isRunning) {
    if (data.isEmpty) return;

    final points = <Offset>[];
    for (int i = 0; i < data.length; i++) {
      final x = data.length == 1 ? chartWidth / 2 : i * stepX;
      final y = chartHeight - (data[i].totalKm / maxValue) * chartHeight;
      points.add(Offset(x, y.clamp(0, chartHeight)));
    }

    // Draw filled area
    final areaPath = Path();
    areaPath.moveTo(points.first.dx, chartHeight);
    for (final point in points) {
      areaPath.lineTo(point.dx, point.dy);
    }
    areaPath.lineTo(points.last.dx, chartHeight);
    areaPath.close();

    final areaPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.fill;
    canvas.drawPath(areaPath, areaPaint);

    // Draw line
    if (points.length > 1) {
      final linePath = Path();
      linePath.moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }

      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, linePaint);
    }

    // Draw points
    for (int i = 0; i < points.length; i++) {
      final isSelected = selectedIndex == i;
      final point = points[i];
      final value = data[i].totalKm;

      if (value > 0 || isSelected) {
        // Draw white border for selected point
        if (isSelected) {
          canvas.drawCircle(point, 8, Paint()..color = const Color(0xFF1C1C1A));
          canvas.drawCircle(point, 7, Paint()..color = color);
          canvas.drawCircle(point, 4, Paint()..color = const Color(0xFF1C1C1A));
        } else {
          canvas.drawCircle(point, 3, Paint()..color = color);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DualLineChartPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
           oldDelegate.runningData != runningData ||
           oldDelegate.hikingData != hikingData;
  }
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
