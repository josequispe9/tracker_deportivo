import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/settings/presentation/screens/settings_screen.dart';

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

  // Personal records by distance
  Map<int, List<PersonalRecord>> _personalRecords = {};
  int? _expandedDistance; // Which distance card is expanded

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

    for (final activity in activities) {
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
    }

    final personalRecords = await db.getPersonalRecords();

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
      _personalRecords = personalRecords;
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'ESTADISTICAS',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE8E4DB),
                              letterSpacing: -0.5,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const SettingsScreen()),
                            ),
                            icon: const Icon(Icons.settings, color: Color(0xFF6B6B65)),
                          ),
                        ],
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

                      // Best times by distance (expandable)
                      _buildSectionTitle('MEJORES TIEMPOS'),
                      const SizedBox(height: 12),
                      _buildBestTimesTable(),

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

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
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

  Widget _buildBestTimesTable() {
    // Filter only distances that have records
    final distancesWithRecords = PersonalRecord.distances
        .where((d) => (_personalRecords[d] ?? []).isNotEmpty)
        .toList();

    if (distancesWithRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A26),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF3D3D36)),
        ),
        child: const Center(
          child: Text(
            'Sin récords aún',
            style: TextStyle(color: Color(0xFF6B6B65), fontSize: 12),
          ),
        ),
      );
    }

    return Column(
      children: [
        // Header row
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
          child: Row(
            children: const [
              SizedBox(width: 70, child: Text('DIST', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              SizedBox(width: 70, child: Text('TIEMPO', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              SizedBox(width: 80, child: Text('PACE', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              Expanded(child: Text('FECHA', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1), textAlign: TextAlign.right)),
            ],
          ),
        ),
        // Data rows
        ...distancesWithRecords.map((distance) {
          final records = _personalRecords[distance] ?? [];
          if (records.isEmpty) return const SizedBox.shrink();

          final bestRecord = records.first;
          final isExpanded = _expandedDistance == distance;

          return _buildBestTimeRow(distance, bestRecord, records, isExpanded);
        }),
      ],
    );
  }

  Widget _buildBestTimeRow(int distance, PersonalRecord bestRecord, List<PersonalRecord> allRecords, bool isExpanded) {
    final distanceLabel = _formatDistanceLabel(distance);
    final pace = (bestRecord.timeSeconds / 60) / (distance / 1000);
    final paceStr = '${pace.floor()}:${((pace - pace.floor()) * 60).round().toString().padLeft(2, '0')}/km';
    final dateStr = _formatShortDate(bestRecord.achievedAt);

    return GestureDetector(
      onTap: () {
        setState(() {
          _expandedDistance = isExpanded ? null : distance;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isExpanded ? const Color(0xFFD4A84B).withOpacity(0.1) : const Color(0xFF2A2A26),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isExpanded ? const Color(0xFFD4A84B) : const Color(0xFF3D3D36),
            width: isExpanded ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            // Best time row
            Row(
              children: [
                // Medal icon
                Icon(
                  Icons.emoji_events,
                  color: const Color(0xFFFFD700),
                  size: 16,
                ),
                const SizedBox(width: 8),
                // Distance
                SizedBox(
                  width: 54,
                  child: Text(
                    distanceLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isExpanded ? const Color(0xFFD4A84B) : const Color(0xFFE8E4DB),
                    ),
                  ),
                ),
                // Time
                SizedBox(
                  width: 70,
                  child: Text(
                    bestRecord.formattedTime,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isExpanded ? const Color(0xFFD4A84B) : const Color(0xFFE8E4DB),
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                // Pace
                SizedBox(
                  width: 80,
                  child: Text(
                    paceStr,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8B9A6B),
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                // Date
                Expanded(
                  child: Text(
                    dateStr,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF6B6B65),
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
                // Expand indicator
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: const Color(0xFF6B6B65),
                  size: 18,
                ),
              ],
            ),
            // Expanded: show 2nd and 3rd place
            if (isExpanded && allRecords.length > 1) ...[
              const SizedBox(height: 8),
              const Divider(color: Color(0xFF3D3D36), height: 1),
              const SizedBox(height: 8),
              ...allRecords.skip(1).take(2).toList().asMap().entries.map((entry) {
                final rank = entry.key + 2; // 2nd or 3rd
                final record = entry.value;
                final recordPace = (record.timeSeconds / 60) / (distance / 1000);
                final recordPaceStr = '${recordPace.floor()}:${((recordPace - recordPace.floor()) * 60).round().toString().padLeft(2, '0')}/km';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      // Rank medal
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: rank == 2 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$rank',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Time
                      SizedBox(
                        width: 60,
                        child: Text(
                          record.formattedTime,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B6B65),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      // Pace
                      Text(
                        recordPaceStr,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B6B65),
                          fontFamily: 'monospace',
                        ),
                      ),
                      const Spacer(),
                      // Date
                      Text(
                        _formatShortDate(record.achievedAt),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF6B6B65),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDistanceLabel(int meters) {
    if (meters >= 1000) {
      final km = meters / 1000;
      if (meters == 21097) return '21.1K';
      if (meters == 42195) return '42.2K';
      return '${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 1)}K';
    }
    return '${meters}m';
  }

  String _formatShortDate(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return '${date.day} ${months[date.month - 1]}';
  }
}
