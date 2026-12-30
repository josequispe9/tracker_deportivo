import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  Map<int, List<PersonalRecord>> _records = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    final db = ref.read(databaseServiceProvider);
    final records = await db.getPersonalRecords();
    setState(() {
      _records = records;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1C1C1A),
        title: const Text(
          'RÉCORDS PERSONALES',
          style: TextStyle(
            color: Color(0xFFD4A84B),
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF6B6B65)),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
          : _records.values.every((list) => list.isEmpty)
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: PersonalRecord.distances.length,
                  itemBuilder: (context, index) {
                    final distance = PersonalRecord.distances[index];
                    final records = _records[distance] ?? [];
                    return _buildDistanceCard(distance, records);
                  },
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events_outlined, color: Color(0xFF6B6B65), size: 64),
          const SizedBox(height: 16),
          const Text(
            'SIN RÉCORDS',
            style: TextStyle(color: Color(0xFF6B6B65), fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 2),
          ),
          const SizedBox(height: 8),
          const Text(
            'Completa más actividades para\nregistrar tus mejores tiempos',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF6B6B65), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildDistanceCard(int distance, List<PersonalRecord> records) {
    final distanceLabel = _formatDistance(distance);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3D3D36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: records.isNotEmpty ? const Color(0xFFD4A84B) : const Color(0xFF3D3D36),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  distanceLabel,
                  style: TextStyle(
                    color: records.isNotEmpty ? Colors.black : const Color(0xFF6B6B65),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              if (records.isEmpty)
                const Text('Sin récord', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 11)),
            ],
          ),
          if (records.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...records.asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final record = entry.value;
              return _buildRecordRow(rank, record);
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildRecordRow(int rank, PersonalRecord record) {
    final medalColor = rank == 1
        ? const Color(0xFFFFD700)
        : rank == 2
            ? const Color(0xFFC0C0C0)
            : const Color(0xFFCD7F32);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: medalColor.withOpacity(0.2),
              shape: BoxShape.circle,
              border: Border.all(color: medalColor, width: 2),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: TextStyle(color: medalColor, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            record.formattedTime,
            style: const TextStyle(
              color: Color(0xFFE8E4DB),
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
            ),
          ),
          const Spacer(),
          Text(
            _formatDate(record.achievedAt),
            style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }

  String _formatDistance(int meters) {
    if (meters == 21097) return '21.1K';
    if (meters == 42195) return '42.2K';
    if (meters >= 1000) return '${meters ~/ 1000}K';
    return '${meters}m';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
