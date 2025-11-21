import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';

class VoiceService {
  final SpeechToText _speechToText = SpeechToText();
  bool _isInitialized = false;
  bool _isListening = false;
  String _recognizedText = '';

  bool get isListening => _isListening;
  String get recognizedText => _recognizedText;

  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      final micStatus = await Permission.microphone.request();
      print('VoiceService: microphone permission status: $micStatus');
      if (micStatus.isPermanentlyDenied) {
        print('VoiceService: microphone permission permanently denied');
        return false;
      }
      if (!micStatus.isGranted) {
        print('VoiceService: microphone permission not granted');
        return false;
      }

      // On iOS we also need speech recognition permission for some packages.
      try {
        final speechStatus = await Permission.speech.request();
        print('VoiceService: speech recognition permission status: $speechStatus');
        if (speechStatus.isPermanentlyDenied) {
          print('VoiceService: speech recognition permission permanently denied');
          // don't return here; microphone is primary, but notify via logs
        }
      } catch (e) {
        // Some platforms or permission_handler versions may not have Permission.speech.
        print('VoiceService: speech permission request not available: $e');
      }

      print('VoiceService: speech_to_text availability before init: ${_speechToText.isAvailable}');
      _isInitialized = await _speechToText.initialize(
        onError: (error) => print('Error: $error'),
        onStatus: (status) => print('Status: $status'),
      );
      print('VoiceService: speech_to_text initialize returned: $_isInitialized, isAvailable: ${_speechToText.isAvailable}');
      return _isInitialized;
    } catch (e) {
      print('Initialization error: $e');
      return false;
    }
  }

  Future<void> startListening() async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_isInitialized && !_isListening) {
      _recognizedText = '';
      _isListening = true;

      await _speechToText.listen(
        onResult: (result) {
          _recognizedText = result.recognizedWords;
        },
        localeId: 'en_US',
      );
    }
  }

  Future<String> stopListening() async {
    if (_isListening) {
      await _speechToText.stop();
      _isListening = false;
    }
    return _recognizedText;
  }

  Future<void> cancelListening() async {
    if (_isListening) {
      await _speechToText.cancel();
      _isListening = false;
      _recognizedText = '';
    }
  }

  bool get isAvailable => _speechToText.isAvailable;
}
