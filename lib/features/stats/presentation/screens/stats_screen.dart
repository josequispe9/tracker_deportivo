import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/stats/presentation/screens/records_screen.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  bool _loading = true;
  bool _onlyIncluded = true; // Filtro: solo incluidas en stats

  // Totals
  int _totalActivities = 0;
  double _totalDistance = 0;
  int _totalDuration = 0;

  // Running stats
  int _runningCount = 0;
  double _runningDistance = 0;
  int _runningDuration = 0;

  // Hiking stats
  int _hikingCount = 0;
  double _hikingDistance = 0;
  int _hikingDuration = 0;

  // Records
  double _longestRun = 0;
  double _fastestPace = 0;
  int _longestDuration = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final db = ref.read(databaseServiceProvider);
    final activities = await db.getActivities();

    int totalAct = 0;
    double totalDist = 0;
    int totalDur = 0;

    int runCount = 0;
    double runDist = 0;
    int runDur = 0;

    int hikeCount = 0;
    double hikeDist = 0;
    int hikeDur = 0;

    double longest = 0;
    double fastestPace = double.infinity;
    int longestDur = 0;

    for (final activity in activities) {
      // Filtrar según _onlyIncluded
      if (_onlyIncluded && !activity.includeInStats) continue;

      totalAct++;
      totalDist += activity.distanceMeters;
      totalDur += activity.durationSeconds;

      if (activity.type == 'running') {
        runCount++;
        runDist += activity.distanceMeters;
        runDur += activity.durationSeconds;
      } else if (activity.type == 'hiking') {
        hikeCount++;
        hikeDist += activity.distanceMeters;
        hikeDur += activity.durationSeconds;
      }

      // Records
      if (activity.distanceMeters > longest) {
        longest = activity.distanceMeters;
      }
      if (activity.durationSeconds > longestDur) {
        longestDur = activity.durationSeconds;
      }
      if (activity.distanceMeters > 100) {
        final pace = (activity.durationSeconds / 60) / (activity.distanceMeters / 1000);
        if (pace < fastestPace) {
          fastestPace = pace;
        }
      }
    }

    setState(() {
      _loading = false;
      _totalActivities = totalAct;
      _totalDistance = totalDist;
      _totalDuration = totalDur;
      _runningCount = runCount;
      _runningDistance = runDist;
      _runningDuration = runDur;
      _hikingCount = hikeCount;
      _hikingDistance = hikeDist;
      _hikingDuration = hikeDur;
      _longestRun = longest;
      _fastestPace = fastestPace == double.infinity ? 0 : fastestPace;
      _longestDuration = longestDur;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1A),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
            : RefreshIndicator(
                onRefresh: _loadStats,
                color: const Color(0xFFD4A84B),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      const Text(
                        'ESTADISTICAS',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE8E4DB),
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _onlyIncluded ? 'Solo actividades incluidas' : 'Todas las actividades',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF6B6B65),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Filter toggle
                      _buildFilterToggle(),
                      const SizedBox(height: 24),

                      // Total stats
                      _buildSectionTitle('TOTALES'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildStatCard('ACTIVIDADES', '$_totalActivities', '')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('DISTANCIA', (_totalDistance / 1000).toStringAsFixed(1), 'km')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('TIEMPO', _formatDuration(_totalDuration), '')),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Running stats
                      _buildSectionTitle('RUNNING', color: const Color(0xFFD4A84B)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildStatCard('CARRERAS', '$_runningCount', '')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('DISTANCIA', (_runningDistance / 1000).toStringAsFixed(1), 'km')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('TIEMPO', _formatDuration(_runningDuration), '')),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Hiking stats
                      _buildSectionTitle('HIKING', color: const Color(0xFF8B9A6B)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _buildStatCard('CAMINATAS', '$_hikingCount', '')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('DISTANCIA', (_hikingDistance / 1000).toStringAsFixed(1), 'km')),
                          const SizedBox(width: 12),
                          Expanded(child: _buildStatCard('TIEMPO', _formatDuration(_hikingDuration), '')),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Records summary
                      _buildSectionTitle('RECORDS PERSONALES'),
                      const SizedBox(height: 12),
                      _buildRecordRow('Carrera más larga', '${(_longestRun / 1000).toStringAsFixed(2)} km'),
                      _buildRecordRow('Pace más rápido', _fastestPace > 0 ? _formatPace(_fastestPace) : '--:--'),
                      _buildRecordRow('Actividad más larga', _formatDuration(_longestDuration)),
                      const SizedBox(height: 16),

                      // Button to open detailed records
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const RecordsScreen()),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2A26),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFD4A84B)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.emoji_events, color: Color(0xFFD4A84B), size: 20),
                              SizedBox(width: 12),
                              Text(
                                'VER MEJORES TIEMPOS POR DISTANCIA',
                                style: TextStyle(
                                  color: Color(0xFFD4A84B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, {Color? color}) {
    return Row(
      children: [
        if (color != null) ...[
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color ?? const Color(0xFF6B6B65),
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, String unit) {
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
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              color: Color(0xFF6B6B65),
              letterSpacing: 1,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE8E4DB),
                    fontFamily: 'monospace',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  ' $unit',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B6B65),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecordRow(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3D3D36)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF6B6B65),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFFD4A84B),
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  String _formatPace(double paceMinPerKm) {
    final mins = paceMinPerKm.floor();
    final secs = ((paceMinPerKm - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  Widget _buildFilterToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A26),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3D3D36)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (!_onlyIncluded) {
                  setState(() => _onlyIncluded = true);
                  _loadStats();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _onlyIncluded ? const Color(0xFF8B9A6B) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'INCLUIDAS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _onlyIncluded ? Colors.white : const Color(0xFF6B6B65),
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_onlyIncluded) {
                  setState(() => _onlyIncluded = false);
                  _loadStats();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: !_onlyIncluded ? const Color(0xFFD4A84B) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'TODAS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: !_onlyIncluded ? Colors.black : const Color(0xFF6B6B65),
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
