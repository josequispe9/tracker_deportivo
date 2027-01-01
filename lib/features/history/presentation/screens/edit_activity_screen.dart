import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/sync_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';

class EditActivityScreen extends ConsumerStatefulWidget {
  final ActivityRecord activity;

  const EditActivityScreen({super.key, required this.activity});

  @override
  ConsumerState<EditActivityScreen> createState() => _EditActivityScreenState();
}

class _EditActivityScreenState extends ConsumerState<EditActivityScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  int? _perceivedEffort;
  late bool _includeInStats;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.activity.title ?? '');
    _descriptionController = TextEditingController(text: widget.activity.description ?? '');
    _perceivedEffort = widget.activity.perceivedEffort;
    _includeInStats = widget.activity.includeInStats;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    final db = ref.read(databaseServiceProvider);
    final syncService = SyncService(Supabase.instance.client, db);

    final success = await syncService.updateActivity(
      activityId: widget.activity.id,
      title: _titleController.text.isEmpty ? null : _titleController.text,
      description: _descriptionController.text.isEmpty ? null : _descriptionController.text,
      perceivedEffort: _perceivedEffort,
      includeInStats: _includeInStats,
    );

    setState(() => _saving = false);

    if (success && mounted) {
      Navigator.of(context).pop(true);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al guardar'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C1C1A),
                        border: Border.all(color: const Color(0xFF3D3D36)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.close, color: Color(0xFF6B6B65), size: 20),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'EDITAR ACTIVIDAD',
                      style: TextStyle(
                        color: Color(0xFFD4A84B),
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _saving ? null : _save,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B9A6B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'GUARDAR',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),

            // Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text(
                      'TÍTULO',
                      style: TextStyle(
                        color: Color(0xFF6B6B65),
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      style: const TextStyle(color: Color(0xFFE8E4DB)),
                      decoration: InputDecoration(
                        hintText: 'Ej: Carrera matutina',
                        hintStyle: const TextStyle(color: Color(0xFF4A4A44)),
                        filled: true,
                        fillColor: const Color(0xFF1C1C1A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFF3D3D36)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFF3D3D36)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFFD4A84B)),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Description
                    const Text(
                      'DESCRIPCIÓN',
                      style: TextStyle(
                        color: Color(0xFF6B6B65),
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _descriptionController,
                      style: const TextStyle(color: Color(0xFFE8E4DB)),
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Notas sobre la actividad...',
                        hintStyle: const TextStyle(color: Color(0xFF4A4A44)),
                        filled: true,
                        fillColor: const Color(0xFF1C1C1A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFF3D3D36)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFF3D3D36)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFFD4A84B)),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Perceived Effort
                    const Text(
                      'ESFUERZO PERCIBIDO',
                      style: TextStyle(
                        color: Color(0xFF6B6B65),
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(10, (index) {
                        final effort = index + 1;
                        final isSelected = _perceivedEffort == effort;
                        return GestureDetector(
                          onTap: () => setState(() => _perceivedEffort = effort),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? _getEffortColor(effort)
                                  : const Color(0xFF1C1C1A),
                              border: Border.all(
                                color: isSelected
                                    ? _getEffortColor(effort)
                                    : const Color(0xFF3D3D36),
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Center(
                              child: Text(
                                '$effort',
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFF6B6B65),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('Fácil', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 10)),
                        Text('Máximo', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 10)),
                      ],
                    ),

                    const SizedBox(height: 32),

                    // Include in stats
                    GestureDetector(
                      onTap: () => setState(() => _includeInStats = !_includeInStats),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1C1A),
                          border: Border.all(color: const Color(0xFF3D3D36)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _includeInStats
                                    ? const Color(0xFF8B9A6B)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: _includeInStats
                                      ? const Color(0xFF8B9A6B)
                                      : const Color(0xFF6B6B65),
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: _includeInStats
                                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Incluir en estadísticas',
                                    style: TextStyle(
                                      color: Color(0xFFE8E4DB),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Usar esta actividad para calcular totales y récords',
                                    style: TextStyle(
                                      color: Color(0xFF6B6B65),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getEffortColor(int effort) {
    if (effort <= 3) return const Color(0xFF8B9A6B);
    if (effort <= 6) return const Color(0xFFD4A84B);
    if (effort <= 8) return const Color(0xFFD4784B);
    return const Color(0xFFD44B4B);
  }
}
