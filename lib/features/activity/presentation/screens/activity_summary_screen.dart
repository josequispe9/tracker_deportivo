import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tracker_deportivo/core/theme/app_colors.dart';

class ActivitySummaryScreen extends ConsumerWidget {
  final String activityId;

  const ActivitySummaryScreen({
    super.key,
    required this.activityId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => context.go('/'),
                  ),
                  const Spacer(),
                  const Text(
                    'Actividad Completada',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Success icon
                    Container(
                      width: 80,
                      height: 80,
                      decoration: const BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Map preview
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text('Vista previa del recorrido'),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Quick stats
                    Row(
                      children: [
                        Expanded(
                          child: _QuickStat(
                            icon: Icons.straighten,
                            value: '5.2 km',
                            label: 'Distancia',
                          ),
                        ),
                        Expanded(
                          child: _QuickStat(
                            icon: Icons.timer,
                            value: '32:15',
                            label: 'Tiempo',
                          ),
                        ),
                        Expanded(
                          child: _QuickStat(
                            icon: Icons.speed,
                            value: '6:12',
                            label: 'Ritmo',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Title input
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Ponle un título a tu actividad',
                        prefixIcon: Icon(Icons.edit),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Description input
                    TextField(
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Añade una descripción...',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Action buttons
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      // TODO: Generate shareable content
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Generar para compartir'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () {
                      // TODO: Save and go to detail
                      context.go('/activity/$activityId');
                    },
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _QuickStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
