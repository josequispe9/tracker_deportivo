import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tracker_deportivo/core/theme/app_colors.dart';
import 'package:tracker_deportivo/features/activity/domain/entities/activity.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Text(
                'Tracker Deportivo',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Registra tu actividad',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 40),

              // Activity type selection
              Expanded(
                child: Column(
                  children: [
                    _ActivityTypeCard(
                      type: ActivityType.running,
                      icon: Icons.directions_run,
                      color: AppColors.running,
                      onTap: () => context.push('/record/running'),
                    ),
                    const SizedBox(height: 16),
                    _ActivityTypeCard(
                      type: ActivityType.hiking,
                      icon: Icons.terrain,
                      color: AppColors.hiking,
                      onTap: () => context.push('/record/hiking'),
                    ),
                    const SizedBox(height: 16),
                    _ActivityTypeCard(
                      type: ActivityType.trekking,
                      icon: Icons.landscape,
                      color: AppColors.trekking,
                      onTap: () => context.push('/record/trekking'),
                    ),
                  ],
                ),
              ),

              // Recent activities button
              OutlinedButton.icon(
                onPressed: () {
                  // TODO: Navigate to activities list
                },
                icon: const Icon(Icons.history),
                label: const Text('Ver actividades anteriores'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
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
  final VoidCallback onTap;

  const _ActivityTypeCard({
    required this.type,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withValues(alpha: 0.8),
                color,
              ],
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 48,
                color: Colors.white,
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getTypeName(type),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getTypeDescription(type),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getTypeName(ActivityType type) {
    switch (type) {
      case ActivityType.running:
        return 'Running';
      case ActivityType.hiking:
        return 'Hiking';
      case ActivityType.trekking:
        return 'Trekking';
    }
  }

  String _getTypeDescription(ActivityType type) {
    switch (type) {
      case ActivityType.running:
        return 'Correr en ciudad o senderos';
      case ActivityType.hiking:
        return 'Caminatas en montaña';
      case ActivityType.trekking:
        return 'Expediciones largas';
    }
  }
}
