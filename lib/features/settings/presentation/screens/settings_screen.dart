import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/import_service.dart';
import 'package:tracker_deportivo/data/services/sync_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _importing = false;
  bool _downloading = false;
  bool _downloadingQuick = false; // true = últimas 20, false = todas
  bool _recalculatingRecords = false;
  String? _importStatus;
  String? _downloadStatus;

  Future<void> _recalculateRecords() async {
    setState(() => _recalculatingRecords = true);

    try {
      final db = ref.read(databaseServiceProvider);
      final count = await db.recalculateAllRecords();

      setState(() => _recalculatingRecords = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Se encontraron $count récords personales'),
            backgroundColor: const Color(0xFF8B9A6B),
          ),
        );
      }
    } catch (e) {
      setState(() => _recalculatingRecords = false);
      _showSnackBar('Error: $e');
    }
  }

  Future<void> _downloadFromCloud({int? limit}) async {
    setState(() {
      _downloading = true;
      _downloadingQuick = limit != null;
      _downloadStatus = limit != null
          ? 'Descargando últimas $limit actividades...'
          : 'Descargando todas las actividades...';
    });

    try {
      final db = ref.read(databaseServiceProvider);
      final syncService = SyncService(Supabase.instance.client, db);

      final result = await syncService.downloadActivities(limit: limit);

      setState(() {
        _downloading = false;
        _downloadStatus = null;
      });

      // Trigger history refresh
      ref.read(historyRefreshProvider.notifier).state++;

      _showDownloadResultDialog(result);
    } catch (e) {
      setState(() {
        _downloading = false;
        _downloadStatus = null;
      });
      _showSnackBar('Error: $e');
    }
  }

  void _showDownloadResultDialog(DownloadResult result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(
              result.success ? Icons.cloud_done : Icons.cloud_off,
              color: result.success ? const Color(0xFF8B9A6B) : const Color(0xFFC9463D),
            ),
            const SizedBox(width: 12),
            const Text(
              'Descarga completada',
              style: TextStyle(color: Color(0xFFE8E4DB), fontSize: 18),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResultRow('Descargadas', result.downloaded, const Color(0xFF8B9A6B)),
            _buildResultRow('Ya existían', result.skipped, const Color(0xFF6B6B65)),
            if (result.errors.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Errores:', style: TextStyle(color: Color(0xFFC9463D), fontSize: 12)),
              const SizedBox(height: 4),
              ...result.errors.take(3).map((e) => Text(
                e,
                style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: Color(0xFFD4A84B))),
          ),
        ],
      ),
    );
  }

  Future<void> _importGpxFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: true,
    );

    if (result == null || result.files.isEmpty) return;

    // Filter GPX files
    final gpxFiles = result.files
        .where((f) => f.path != null && (f.path!.endsWith('.gpx') || f.path!.endsWith('.GPX')))
        .map((f) => File(f.path!))
        .toList();

    if (gpxFiles.isEmpty) {
      _showSnackBar('No se encontraron archivos GPX');
      return;
    }

    setState(() {
      _importing = true;
      _importStatus = 'Importando ${gpxFiles.length} archivos...';
    });

    try {
      final db = ref.read(databaseServiceProvider);
      final importService = ImportService(db);

      final importResult = await importService.importGpxFiles(
        gpxFiles,
        defaultType: 'running',
        includeInStats: true,
      );

      setState(() {
        _importing = false;
        _importStatus = null;
      });

      _showImportResultDialog(importResult);
    } catch (e) {
      setState(() {
        _importing = false;
        _importStatus = null;
      });
      _showSnackBar('Error: $e');
    }
  }

  void _showImportResultDialog(ImportResult result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(
              result.imported > 0 ? Icons.check_circle : Icons.warning,
              color: result.imported > 0 ? const Color(0xFF8B9A6B) : const Color(0xFFD4A84B),
            ),
            const SizedBox(width: 12),
            const Text(
              'Importación completada',
              style: TextStyle(color: Color(0xFFE8E4DB), fontSize: 18),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResultRow('Importados', result.imported, const Color(0xFF8B9A6B)),
            _buildResultRow('Omitidos', result.skipped, const Color(0xFF6B6B65)),
            _buildResultRow('Fallidos', result.failed, const Color(0xFFC9463D)),
            if (result.newRecordDistances.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.emoji_events, color: Color(0xFFFFD700), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '${result.newRecordDistances.length} nuevos récords!',
                    style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
            if (result.errors.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Errores:', style: TextStyle(color: Color(0xFFC9463D), fontSize: 12)),
              const SizedBox(height: 4),
              ...result.errors.take(3).map((e) => Text(
                e,
                style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )),
              if (result.errors.length > 3)
                Text(
                  '... y ${result.errors.length - 3} más',
                  style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11),
                ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: Color(0xFFD4A84B))),
          ),
        ],
      ),
    );
  }

  Widget _buildResultRow(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF6B6B65))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2A2A26),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1C1C1A),
        title: const Text(
          'AJUSTES',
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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Import section
          const Text(
            'IMPORTAR DATOS',
            style: TextStyle(
              color: Color(0xFF6B6B65),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),

          _buildSettingCard(
            icon: Icons.cloud_download,
            title: 'Descargar últimas 20',
            subtitle: 'Descarga rápida de las actividades recientes',
            onTap: _downloading ? null : () => _downloadFromCloud(limit: 20),
            trailing: (_downloading && _downloadingQuick)
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFD4A84B),
                    ),
                  )
                : const Icon(Icons.chevron_right, color: Color(0xFF6B6B65)),
          ),

          const SizedBox(height: 8),

          _buildSettingCard(
            icon: Icons.cloud_sync,
            title: 'Descargar todas',
            subtitle: 'Sincronizar todas las actividades de Supabase',
            onTap: _downloading ? null : () => _downloadFromCloud(),
            trailing: (_downloading && !_downloadingQuick)
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFD4A84B),
                    ),
                  )
                : const Icon(Icons.chevron_right, color: Color(0xFF6B6B65)),
          ),

          if (_downloadStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(
                _downloadStatus!,
                style: const TextStyle(color: Color(0xFFD4A84B), fontSize: 12),
              ),
            ),

          const SizedBox(height: 8),

          _buildSettingCard(
            icon: Icons.file_upload,
            title: 'Importar desde GPX',
            subtitle: 'Strava, Adidas Running, Garmin, etc.',
            onTap: _importing ? null : _importGpxFiles,
            trailing: _importing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFD4A84B),
                    ),
                  )
                : const Icon(Icons.chevron_right, color: Color(0xFF6B6B65)),
          ),

          if (_importStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _importStatus!,
                style: const TextStyle(color: Color(0xFFD4A84B), fontSize: 12),
              ),
            ),

          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF3D3D36)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Cómo exportar desde Strava:',
                  style: TextStyle(color: Color(0xFFE8E4DB), fontSize: 12, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 8),
                Text(
                  '1. Ir a strava.com/settings/profile\n'
                  '2. "Descargar o eliminar tu cuenta"\n'
                  '3. "Solicitar tu archivo"\n'
                  '4. Descargar el ZIP y extraer\n'
                  '5. Seleccionar los archivos .gpx',
                  style: TextStyle(color: Color(0xFF6B6B65), fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Records section
          const Text(
            'RÉCORDS PERSONALES',
            style: TextStyle(
              color: Color(0xFF6B6B65),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),

          _buildSettingCard(
            icon: Icons.emoji_events,
            title: 'Recalcular récords',
            subtitle: 'Analizar todas las actividades',
            onTap: _recalculatingRecords ? null : _recalculateRecords,
            trailing: _recalculatingRecords
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFD4A84B),
                    ),
                  )
                : const Icon(Icons.chevron_right, color: Color(0xFF6B6B65)),
          ),

          const SizedBox(height: 32),

          // About section
          const Text(
            'INFORMACIÓN',
            style: TextStyle(
              color: Color(0xFF6B6B65),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),

          _buildSettingCard(
            icon: Icons.info_outline,
            title: 'Versión',
            subtitle: '1.0.0',
            onTap: null,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingCard({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF3D3D36)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A26),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: const Color(0xFFD4A84B), size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFFE8E4DB),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 12),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }
}
