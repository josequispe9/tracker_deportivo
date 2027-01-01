import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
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
  Map<String, List<TrackPoint>> _trackPointsCache = {};
  bool _loading = true;
  bool _loadingMore = false;
  bool _syncing = false;
  bool _hasMore = true;
  int _totalCount = 0;
  static const int _pageSize = 20;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadActivities();
    _scrollController.addListener(_onScroll);
  }

  Future<void> _refreshActivities() async {
    setState(() {
      _loading = true;
      _activities = [];
      _trackPointsCache = {};
    });
    await _loadActivities();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMoreActivities();
    }
  }

  Future<void> _loadActivities() async {
    final db = ref.read(databaseServiceProvider);
    _totalCount = await db.getActivitiesCount();
    final activities = await db.getActivitiesPaginated(limit: _pageSize, offset: 0);

    // Load simplified track points for thumbnails
    final cache = <String, List<TrackPoint>>{};
    for (final activity in activities) {
      final points = await db.getTrackPointsSimplified(activity.id, maxPoints: 30);
      cache[activity.id] = points;
    }

    setState(() {
      _activities = activities;
      _trackPointsCache = cache;
      _loading = false;
      _hasMore = activities.length < _totalCount;
    });
  }

  Future<void> _loadMoreActivities() async {
    if (_loadingMore || !_hasMore) return;

    setState(() => _loadingMore = true);

    final db = ref.read(databaseServiceProvider);
    final newActivities = await db.getActivitiesPaginated(
      limit: _pageSize,
      offset: _activities.length,
    );

    // Load simplified track points for new activities
    for (final activity in newActivities) {
      final points = await db.getTrackPointsSimplified(activity.id, maxPoints: 30);
      _trackPointsCache[activity.id] = points;
    }

    setState(() {
      _activities.addAll(newActivities);
      _loadingMore = false;
      _hasMore = _activities.length < _totalCount;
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
    // Listen for refresh trigger from settings
    ref.listen<int>(historyRefreshProvider, (previous, next) {
      if (previous != next) {
        _refreshActivities();
      }
    });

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
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: grouped.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= grouped.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: Color(0xFFD4A84B)),
            ),
          );
        }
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
    final color = _getActivityColor(activity.type);
    final trackPoints = _trackPointsCache[activity.id] ?? [];

    return Dismissible(
      key: Key(activity.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFC9463D),
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) => _confirmDelete(activity),
      onDismissed: (direction) => _deleteActivity(activity),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => ActivityDetailScreen(activity: activity)),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF3D3D36)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Thumbnail + Title/Description
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Larger thumbnail
                    Stack(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2A26),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF3D3D36)),
                          ),
                          child: trackPoints.length > 1
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: CustomPaint(
                                    size: const Size(80, 80),
                                    painter: _TrackThumbnailPainter(trackPoints, color),
                                  ),
                                )
                              : Icon(_getActivityIcon(activity.type), color: color, size: 32),
                        ),
                        if (activity.perceivedEffort != null)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                              decoration: BoxDecoration(
                                color: _getEffortColor(activity.perceivedEffort!),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  bottomRight: Radius.circular(7),
                                ),
                              ),
                              child: Text(
                                '${activity.perceivedEffort}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    // Title and description
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Date and favorite
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDateFull(activity.startTime),
                                style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11, fontFamily: 'monospace'),
                              ),
                              GestureDetector(
                                onTap: () => _toggleFavorite(activity),
                                child: Icon(
                                  activity.isFavorite ? Icons.star : Icons.star_border,
                                  color: activity.isFavorite ? const Color(0xFFD4A84B) : const Color(0xFF4A4A44),
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Title
                          Text(
                            activity.title ?? activity.type.toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFFE8E4DB),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          // Description (40+ chars visible)
                          Text(
                            activity.description ?? 'Sin descripción',
                            style: TextStyle(
                              color: activity.description != null
                                  ? const Color(0xFF8B8B85)
                                  : const Color(0xFF4A4A44),
                              fontSize: 12,
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Divider
              Container(
                height: 1,
                color: const Color(0xFF2A2A26),
              ),
              // Stats row at bottom
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    _buildStatChip(Icons.straighten, '${activity.formattedDistance} km'),
                    const SizedBox(width: 12),
                    _buildStatChip(Icons.timer_outlined, activity.formattedDuration),
                    const SizedBox(width: 12),
                    _buildStatChip(Icons.speed, '${activity.formattedPace}/km'),
                    const Spacer(),
                    const Icon(Icons.chevron_right, color: Color(0xFF4A4A44), size: 22),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A26),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF6B6B65), size: 14),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFD4A84B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateFull(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day} ${months[date.month - 1]} ${date.year} · $hour:$minute';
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

  Color _getEffortColor(int effort) {
    if (effort <= 3) return const Color(0xFF8B9A6B);
    if (effort <= 5) return const Color(0xFFD4A84B);
    if (effort <= 7) return const Color(0xFFE07B39);
    return const Color(0xFFC9463D);
  }
}

class _TrackThumbnailPainter extends CustomPainter {
  final List<TrackPoint> points;
  final Color color;

  _TrackThumbnailPainter(this.points, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    // Find bounds
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLon = points.first.longitude;
    double maxLon = points.first.longitude;

    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLon) minLon = p.longitude;
      if (p.longitude > maxLon) maxLon = p.longitude;
    }

    final latRange = maxLat - minLat;
    final lonRange = maxLon - minLon;
    final range = latRange > lonRange ? latRange : lonRange;
    if (range == 0) return;

    // Add padding
    final padding = 6.0;
    final drawWidth = size.width - padding * 2;
    final drawHeight = size.height - padding * 2;

    // Calculate scale to fit
    final scale = (drawWidth < drawHeight ? drawWidth : drawHeight) / range;
    final centerLat = (minLat + maxLat) / 2;
    final centerLon = (minLon + maxLon) / 2;

    // Draw track
    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final x = padding + drawWidth / 2 + (points[i].longitude - centerLon) * scale;
      final y = padding + drawHeight / 2 - (points[i].latitude - centerLat) * scale;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, paint);

    // Draw start point
    final startX = padding + drawWidth / 2 + (points.first.longitude - centerLon) * scale;
    final startY = padding + drawHeight / 2 - (points.first.latitude - centerLat) * scale;
    canvas.drawCircle(Offset(startX, startY), 3, Paint()..color = const Color(0xFF8B9A6B));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
