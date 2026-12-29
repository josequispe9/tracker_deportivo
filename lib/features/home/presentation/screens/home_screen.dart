import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/recording_screen.dart';
import 'package:tracker_deportivo/features/history/presentation/screens/history_screen.dart';

enum ActivityType { running, hiking, trekking }

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _startActivity(BuildContext context, String type) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RecordingScreen(activityType: type),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'TRACKER DEPORTIVO',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE8E4DB),
                      letterSpacing: -0.5,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const HistoryScreen()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A26),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF3D3D36)),
                      ),
                      child: const Icon(Icons.history, color: Color(0xFFD4A84B), size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Selecciona tipo de operacion',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF6B6B65),
                ),
              ),
              const SizedBox(height: 40),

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
                    const SizedBox(height: 12),
                    _ActivityTypeCard(
                      type: ActivityType.trekking,
                      icon: Icons.landscape,
                      color: const Color(0xFFA67C52),
                      title: 'TREKKING',
                      subtitle: 'Expediciones / larga duracion',
                      onTap: () => _startActivity(context, 'trekking'),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF3D3D36)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.history, color: Color(0xFF6B6B65), size: 18),
                    SizedBox(width: 10),
                    Text(
                      'HISTORIAL DE OPERACIONES',
                      style: TextStyle(
                        color: Color(0xFF6B6B65),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A2A26),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StatusIndicator(label: 'GPS', isActive: true),
                    _StatusIndicator(label: 'SYNC', isActive: true),
                    Row(
                      children: const [
                        Icon(Icons.battery_full, color: Color(0xFF6B6B65), size: 14),
                        SizedBox(width: 8),
                        Text(
                          '87%',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF6B6B65),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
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

class _StatusIndicator extends StatelessWidget {
  final String label;
  final bool isActive;

  const _StatusIndicator({required this.label, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF8B9A6B) : const Color(0xFF6B6B65),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF6B6B65),
            fontFamily: 'monospace',
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}
