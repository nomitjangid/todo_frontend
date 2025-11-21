import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/voice_service.dart';
import '../services/ai_service.dart';
import 'voice_task_dialog.dart';
import '../models/todo.dart';

class VoiceRecordingButton extends StatefulWidget {
  final Function(List<Todo>) onTasksExtracted;

  const VoiceRecordingButton({
    super.key,
    required this.onTasksExtracted,
  });

  @override
  State<VoiceRecordingButton> createState() => _VoiceRecordingButtonState();
}

class _VoiceRecordingButtonState extends State<VoiceRecordingButton>
    with SingleTickerProviderStateMixin {
  late VoiceService _voiceService;
  late AiService _aiService;
  late AnimationController _animationController;
  bool _isRecording = false;
  bool _isProcessing = false;
  String _listeningText = '';

  @override
  void initState() {
    super.initState();
    _voiceService = VoiceService();
    _aiService = AiService();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    // Explicit pre-request for microphone permission so iOS Simulator shows the prompt
    try {
      final preStatus = await Permission.microphone.request();
      print('Widget: pre-request microphone status: $preStatus');
      if (!preStatus.isGranted) {
        if (preStatus.isPermanentlyDenied) {
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Microphone Permission'),
              content: const Text(
                  'Microphone permission is permanently denied. Open app settings to enable it.'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await openAppSettings();
                  },
                  child: const Text('Open Settings'),
                ),
              ],
            ),
          );
          return;
        }
        _showError('Microphone permission denied');
        return;
      }

    } catch (e) {
      print('Widget: pre-request microphone permission failed: $e');
    }

    final initialized = await _voiceService.initialize();
    if (!initialized) {
      final status = await Permission.microphone.status;
      if (status.isPermanentlyDenied) {
        // Show dialog to open app settings
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Microphone Permission'),
            content: const Text(
                'Microphone permission is permanently denied. Open app settings to enable it.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                },
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await openAppSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
        return;
      }

      // If microphone permission is granted but initialization failed,
      // it's likely speech recognition / microphone capture isn't available
      // on the Simulator. Provide a clearer message.
      if (status.isGranted) {
        if (!_voiceService.isAvailable) {
          _showError('Speech recognition not available on Simulator. Test on a real device.');
        } else {
          _showError('Microphone access granted but initialization failed.');
        }
      } else {
        _showError('Microphone permission denied');
      }

      return;
    }

    setState(() {
      _isRecording = true;
      _listeningText = 'Listening...';
    });

    await _voiceService.startListening();
  }

  Future<void> _stopRecording() async {
    setState(() {
      _isRecording = false;
      _isProcessing = true;
      _listeningText = 'Processing...';
    });

    final text = await _voiceService.stopListening();

    if (text.isEmpty) {
      _showError('No speech detected. Please try again.');
      setState(() => _isProcessing = false);
      return;
    }

    try {
      final tasks = await _aiService.extractTasksFromVoice(text);

      if (tasks.isEmpty) {
        _showError('No tasks found in your speech.');
      } else {
        _showTaskDialog(tasks);
      }
    } catch (e) {
      _showError('Error processing speech: ${e.toString()}');
    }

    setState(() => _isProcessing = false);
  }

  void _showTaskDialog(List<Task> tasks) {
    showDialog(
      context: context,
      builder: (context) => VoiceTaskDialog(
        tasks: tasks,
        onConfirm: (todos) {
          widget.onTasksExtracted(todos);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Added ${todos.length} task(s)'),
              backgroundColor: Colors.green,
            ),
          );
        },
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_isRecording || _isProcessing)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.8, end: 1.2).animate(
                CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.red.withOpacity(0.1),
                ),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red,
                  ),
                  child: const Icon(
                    Icons.mic,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
        if (_isRecording || _isProcessing)
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF6366F1).withOpacity(0.3),
              ),
            ),
            child: Column(
              children: [
                Text(
                  _listeningText,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6366F1),
                  ),
                ),
                const SizedBox(height: 12),
                if (_isRecording)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: _stopRecording,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.stop, color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Stop',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        if (!_isRecording && !_isProcessing)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GestureDetector(
              onTap: _startRecording,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.mic, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Create Task with Voice',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            // Small debug button to request permissions and show status
                            IconButton(
                              icon: const Icon(Icons.bug_report, color: Colors.white, size: 18),
                              tooltip: 'Request mic permissions (debug)',
                              onPressed: () async {
                                try {
                                  final mic = await Permission.microphone.request();
                                  String msg = 'Microphone: $mic';
                                  try {
                                    final speech = await Permission.speech.request();
                                    msg += ' • Speech: $speech';
                                  } catch (_) {}
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(msg)),
                                  );
                                } catch (e) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Permission request failed: $e')),
                                  );
                                }
                              },
                            ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
