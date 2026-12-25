import 'dart:developer';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum AiMicPermissionStatus { granted, denied, permanentlyDenied }

/// Encapsulates on-device STT (`speech_to_text`), fallback recording (`record`),
/// and Arabic TTS (`flutter_tts`).
///
/// Hard rule: NEVER requests microphone permission during startup — only when
/// the user explicitly taps the mic button while the voice feature flag is ON.
class AiVoiceService {
  final SpeechToText _stt = SpeechToText();
  final AudioRecorder _recorder = AudioRecorder();
  final FlutterTts _tts = FlutterTts();

  bool _sttInitialized = false;
  bool _ttsConfigured = false;
  String? _activeRecordingPath;

  Future<AiMicPermissionStatus> ensureMicPermission() async {
    final current = await Permission.microphone.status;
    if (current.isGranted) return AiMicPermissionStatus.granted;
    final req = await Permission.microphone.request();
    if (req.isGranted) return AiMicPermissionStatus.granted;
    if (req.isPermanentlyDenied) return AiMicPermissionStatus.permanentlyDenied;
    return AiMicPermissionStatus.denied;
  }

  Future<bool> openSettings() => openAppSettings();

  Future<bool> startListening({
    required void Function(String words, bool isFinal) onResult,
  }) async {
    try {
      if (!_sttInitialized) {
        _sttInitialized = await _stt.initialize(
          onError: (err) => log('[AiVoiceService] STT error: ${err.errorMsg}'),
        );
      }
      if (!_sttInitialized) return false;
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          partialResults: true,
          localeId: 'ar_EG',
        ),
        onResult: (res) => onResult(res.recognizedWords, res.finalResult),
      );
      return true;
    } catch (e) {
      log('[AiVoiceService] startListening failed: $e');
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      if (_stt.isListening) await _stt.stop();
    } catch (_) {}
  }

  /// Fallback voice file recording if on-device STT is unavailable.
  Future<bool> startFallbackRecording() async {
    try {
      if (!await _recorder.hasPermission()) return false;
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/ai_cmd_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(), path: path);
      _activeRecordingPath = path;
      return true;
    } catch (e) {
      log('[AiVoiceService] fallback record error: $e');
      return false;
    }
  }

  Future<String?> stopFallbackRecording() async {
    try {
      if (!await _recorder.isRecording()) return _activeRecordingPath;
      return await _recorder.stop();
    } catch (_) {
      return null;
    }
  }

  Future<void> speakArabic(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    try {
      if (!_ttsConfigured) {
        await _tts.setLanguage('ar-EG');
        await _tts.setSpeechRate(0.48);
        _ttsConfigured = true;
      }
      await _tts.speak(clean);
    } catch (e) {
      log('[AiVoiceService] TTS error: $e');
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stopListening();
    await stopSpeaking();
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}
