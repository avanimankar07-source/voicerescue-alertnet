import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records the survivor's original voice locally so a coordinator can listen
/// back when reviewing the report.
class AudioService {
  final AudioRecorder _recorder = AudioRecorder();
  DateTime? _startedAt;
  String? _currentPath;
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  Future<({bool started, String? message})> startRecording() async {
    try {
      if (!await _recorder.hasPermission()) {
        return (
          started: false,
          message: 'Microphone permission denied — original voice not recorded.',
        );
      }

      String filePath;
      if (kIsWeb) {
        filePath = '';
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final ts = DateTime.now().millisecondsSinceEpoch;
        filePath = '${dir.path}/sos_$ts.m4a';
      }

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: filePath,
      );
      _startedAt = DateTime.now();
      _currentPath = filePath.isEmpty ? null : filePath;
      _isRecording = true;
      return (started: true, message: null);
    } catch (e) {
      debugPrint('Audio record error: $e');
      return (
        started: false,
        message: 'Local audio recording unavailable on this platform.',
      );
    }
  }

  Future<({String? path, int? durationSeconds})> stopRecording() async {
    if (!_isRecording) return (path: null, durationSeconds: null);
    try {
      final path = await _recorder.stop();
      final duration = _startedAt == null
          ? null
          : DateTime.now().difference(_startedAt!).inSeconds;
      _isRecording = false;
      _startedAt = null;
      return (path: path ?? _currentPath, durationSeconds: duration);
    } catch (e) {
      debugPrint('Audio stop error: $e');
      _isRecording = false;
      return (path: null, durationSeconds: null);
    }
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }
}
