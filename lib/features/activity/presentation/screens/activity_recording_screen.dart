import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ActivityRecordingScreen extends ConsumerStatefulWidget {
  final String activityType;

  const ActivityRecordingScreen({
    super.key,
    required this.activityType,
  });

  @override
  ConsumerState<ActivityRecordingScreen> createState() =>
      _ActivityRecordingScreenState();
}

class _ActivityRecordingScreenState
    extends ConsumerState<ActivityRecordingScreen> {
  bool _isRecording = false;
  bool _isPaused = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with back button
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => _showExitConfirmation(context),
                  ),
                  const Spacer(),
                  Text(
                    widget.activityType.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.camera_alt, color: Colors.white),
                    onPressed: _isRecording ? _takePhoto : null,
                  ),
                ],
              ),
            ),

            // Map placeholder
            Expanded(
              flex: 2,
              child: Container(
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'MAPA',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ),

            // Stats display
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _StatDisplay(
                      label: 'DISTANCIA',
                      value: '0.00',
                      unit: 'km',
                    ),
                    _StatDisplay(
                      label: 'TIEMPO',
                      value: '00:00',
                      unit: '',
                    ),
                    _StatDisplay(
                      label: 'RITMO',
                      value: '--:--',
                      unit: '/km',
                    ),
                  ],
                ),
              ),
            ),

            // Control buttons
            Padding(
              padding: const EdgeInsets.all(32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isRecording) ...[
                    // Pause button
                    _ControlButton(
                      icon: _isPaused ? Icons.play_arrow : Icons.pause,
                      size: 60,
                      color: Colors.orange,
                      onPressed: _togglePause,
                    ),
                    const SizedBox(width: 32),
                  ],
                  // Start/Stop button
                  _ControlButton(
                    icon: _isRecording ? Icons.stop : Icons.play_arrow,
                    size: 80,
                    color: _isRecording ? Colors.red : Colors.green,
                    onPressed: _isRecording ? _stopRecording : _startRecording,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startRecording() {
    setState(() {
      _isRecording = true;
      _isPaused = false;
    });
    // TODO: Start GPS tracking
  }

  void _stopRecording() {
    // TODO: Stop tracking and navigate to summary
    setState(() {
      _isRecording = false;
      _isPaused = false;
    });
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
    // TODO: Pause/resume tracking
  }

  void _takePhoto() {
    // TODO: Capture photo with current location
  }

  void _showExitConfirmation(BuildContext context) {
    if (!_isRecording) {
      Navigator.of(context).pop();
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar actividad?'),
        content: const Text('Se perderán los datos registrados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Continuar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
  }
}

class _StatDisplay extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _StatDisplay({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (unit.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Text(
                  unit,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 14,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color color;
  final VoidCallback onPressed;

  const _ControlButton({
    required this.icon,
    required this.size,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: Colors.white,
          size: size * 0.5,
        ),
      ),
    );
  }
}
