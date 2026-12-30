import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/sync_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/history/presentation/screens/activity_detail_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const HistoryScreen({super.key, this.embedded = false});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<ActivityRecord> _activities = [];
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    final db = ref.read(databaseServiceProvider);
    final activities = await db.getActivities();
    setState(() {
      _activities = activities;
      _loading = false;
    });
  }

  Future<void> _syncToCloud() async {
    setState(() => _syncing = true);

    final db = ref.read(databaseServiceProvider);
    final syncService = SyncService(Supabase.instance.client, db);
    final result = await syncService.syncActivities();

    setState(() => _syncing = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.success ? const Color(0xFF8B9A6B) : const Color(0xFFC9463D),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return Scaffold(
        backgroundColor: const Color(0xFF1C1C1A),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'HISTORIAL',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE8E4DB),
                        letterSpacing: -0.5,
                      ),
                    ),
                    IconButton(
                      icon: _syncing
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD4A84B)))
                        : const Icon(Icons.cloud_upload_outlined, color: Color(0xFF6B6B65)),
                      onPressed: _syncing ? null : _syncToCloud,
                      tooltip: 'Sincronizar con la nube',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
                    : _activities.isEmpty
                        ? _buildEmptyState()
                        : _buildActivityList(),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1C1C1A),
        title: const Text(
          'HISTORIAL',
          style: TextStyle(
            color: Color(0xFFD4A84B),
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
            fontFamily: 'monospace',
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF6B6B65)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: _syncing
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD4A84B)))
              : const Icon(Icons.cloud_upload_outlined, color: Color(0xFF6B6B65)),
            onPressed: _syncing ? null : _syncToCloud,
            tooltip: 'Sincronizar con la nube',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
          : _activities.isEmpty
              ? _buildEmptyState()
              : _buildActivityList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A26),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF3D3D36)),
            ),
            child: const Icon(Icons.directions_run, color: Color(0xFF6B6B65), size: 40),
          ),
          const SizedBox(height: 20),
          const Text(
            'SIN MISIONES',
            style: TextStyle(
              color: Color(0xFF6B6B65),
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Completa tu primera actividad',
            style: TextStyle(color: Color(0xFF6B6B65), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityList() {
    // Group by month
    final Map<String, List<ActivityRecord>> grouped = {};
    for (final activity in _activities) {
      final key = '${activity.startTime.year}-${activity.startTime.month.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(key, () => []).add(activity);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final key = grouped.keys.elementAt(index);
        final activities = grouped[key]!;
        final date = DateTime.parse('$key-01');
        final monthName = _getMonthName(date.month);

        // Calculate totals for the month
        final totalDistance = activities.fold<double>(0, (sum, a) => sum + a.distanceMeters);
        final totalDuration = activities.fold<int>(0, (sum, a) => sum + a.durationSeconds);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A26),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$monthName ${date.year}',
                    style: const TextStyle(
                      color: Color(0xFFD4A84B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    '${activities.length} actividades · ${(totalDistance / 1000).toStringAsFixed(1)} km',
                    style: const TextStyle(
                      color: Color(0xFF6B6B65),
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Activities
            ...activities.map((activity) => _buildActivityCard(activity)),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _buildActivityCard(ActivityRecord activity) {
    final icon = _getActivityIcon(activity.type);
    final color = _getActivityColor(activity.type);

    return Dismissible(
      key: Key(activity.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFC9463D),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) => _confirmDelete(activity),
      onDismissed: (direction) => _deleteActivity(activity),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => ActivityDetailScreen(activity: activity)),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF3D3D36)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border(left: BorderSide(color: color, width: 3)),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            activity.title ?? activity.type.toUpperCase(),
                            style: const TextStyle(color: Color(0xFFE8E4DB), fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_formatDate(activity.startTime), style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 10, fontFamily: 'monospace')),
                      ],
                    ),
                    if (activity.description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        activity.description!,
                        style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildMiniStat('DIST', '${activity.formattedDistance} km'),
                        const SizedBox(width: 16),
                        _buildMiniStat('TIME', activity.formattedDuration),
                        const SizedBox(width: 16),
                        _buildMiniStat('PACE', '${activity.formattedPace} /km'),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  GestureDetector(
                    onTap: () => _toggleFavorite(activity),
                    child: Icon(
                      activity.isFavorite ? Icons.star : Icons.star_border,
                      color: activity.isFavorite ? const Color(0xFFD4A84B) : const Color(0xFF6B6B65),
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(Icons.chevron_right, color: Color(0xFF6B6B65), size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(ActivityRecord activity) async {
    final db = ref.read(databaseServiceProvider);
    await db.updateFavorite(activity.id, !activity.isFavorite);
    await _loadActivities();
  }

  Future<bool> _confirmDelete(ActivityRecord activity) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A26),
        title: const Text('Eliminar actividad?', style: TextStyle(color: Colors.white)),
        content: Text(
          '${activity.type.toUpperCase()} - ${activity.formattedDistance} km\n${_formatDate(activity.startTime)}',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFF8B9A6B))),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar', style: TextStyle(color: Color(0xFFC9463D))),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<void> _deleteActivity(ActivityRecord activity) async {
    final db = ref.read(databaseServiceProvider);

    // Delete from local DB
    await db.deleteActivity(activity.id);

    // Delete from Supabase
    final syncService = SyncService(Supabase.instance.client, db);
    await syncService.deleteActivity(activity.id);

    setState(() {
      _activities.removeWhere((a) => a.id == activity.id);
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Actividad eliminada'), backgroundColor: Color(0xFF6B6B65)),
      );
    }
  }

  Widget _buildMiniStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 8,
            color: Color(0xFF6B6B65),
            fontFamily: 'monospace',
            letterSpacing: 1,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFFE8E4DB),
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  void _showActivityDetail(ActivityRecord activity) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1A),
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  activity.type.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFFD4A84B),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  _formatDate(activity.startTime),
                  style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Main stats
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildDetailStat('DISTANCIA', '${activity.formattedDistance}', 'KM'),
                _buildDetailStat('TIEMPO', activity.formattedDuration, ''),
                _buildDetailStat('PACE', activity.formattedPace, '/KM'),
              ],
            ),
            const SizedBox(height: 24),
            // Secondary stats
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A26),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  _buildDetailRow('Puntos GPS', '${activity.pointsCount}'),
                  if (activity.maxAltitude != null)
                    _buildDetailRow('Altitud máx', '${activity.maxAltitude!.toStringAsFixed(0)} m'),
                  if (activity.minAltitude != null)
                    _buildDetailRow('Altitud mín', '${activity.minAltitude!.toStringAsFixed(0)} m'),
                  if (activity.maxAltitude != null && activity.minAltitude != null)
                    _buildDetailRow('Desnivel', '${(activity.maxAltitude! - activity.minAltitude!).toStringAsFixed(0)} m'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Delete button
            TextButton(
              onPressed: () async {
                final confirm = await _confirmDelete(activity);
                if (confirm && mounted) {
                  await _deleteActivity(activity);
                  Navigator.of(context).pop();
                }
              },
              child: const Text('ELIMINAR', style: TextStyle(color: Color(0xFFC9463D), letterSpacing: 1)),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailStat(String label, String value, String unit) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Color(0xFFE8E4DB), fontFamily: 'monospace')),
            if (unit.isNotEmpty) Text(' $unit', style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B65))),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 12)),
          Text(value, style: const TextStyle(color: Color(0xFFE8E4DB), fontSize: 12, fontFamily: 'monospace')),
        ],
      ),
    );
  }


  IconData _getActivityIcon(String type) {
    switch (type) {
      case 'running': return Icons.directions_run;
      case 'hiking': return Icons.terrain;
      default: return Icons.directions_walk;
    }
  }

  Color _getActivityColor(String type) {
    switch (type) {
      case 'running': return const Color(0xFFD4A84B);
      case 'hiking': return const Color(0xFF8B9A6B);
      default: return const Color(0xFF6B6B65);
    }
  }

  String _getMonthName(int month) {
    const months = ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC'];
    return months[month - 1];
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
