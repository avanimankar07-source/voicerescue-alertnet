import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// On-device Speech-to-Text (English `en-IN` and Hindi `hi-IN`) + TTS read-back.
///
/// Prototype engine: `speech_to_text` with `onDevice: true`.
/// Upgrade path for air-gapped phones without OS language packs: `sherpa_onnx`.
class SpeechService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _initialized = false;
  bool get isListening => _stt.isListening;

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      _initialized = await _stt.initialize(
        onError: (e) => debugPrint('STT error: ${e.errorMsg}'),
        onStatus: (s) => debugPrint('STT status: $s'),
      );
      return _initialized;
    } catch (e) {
      debugPrint('STT unavailable: $e');
      return false;
    }
  }

  Future<List<LocaleName>> getAvailableLocales() async {
    try {
      if (!await initialize()) return [];
      return await _stt.locales();
    } catch (_) {
      return [];
    }
  }

  /// Starts listening with `onDevice: true` preferred so speech converts
  /// offline on mobile devices that have the language pack installed.
  Future<({bool started, bool usedOnDevice, String? message})> startListening({
    required String localeId,
    required void Function(String text, bool isFinal) onResult,
  }) async {
    final ok = await initialize();
    if (!ok) {
      return (
        started: false,
        usedOnDevice: false,
        message:
            'Speech recognition is unavailable on this device/browser. Please type your emergency or use a demo sample.',
      );
    }

    // Check whether requested locale is available; otherwise let OS fall back.
    final locales = await _stt.locales();
    String? chosenLocale;
    final prefix = localeId.split('-').first.toLowerCase();
    for (final l in locales) {
      if (l.localeId.toLowerCase() == localeId.toLowerCase()) {
        chosenLocale = l.localeId;
        break;
      }
    }
    chosenLocale ??= locales
        .where((l) => l.localeId.toLowerCase().startsWith(prefix))
        .map((l) => l.localeId)
        .firstOrNull;

    final requestOnDevice = !kIsWeb;

    try {
      await _stt.listen(
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
        listenOptions: SpeechListenOptions(
          localeId: chosenLocale,
          onDevice: requestOnDevice,
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
      return (
        started: true,
        usedOnDevice: requestOnDevice,
        message: requestOnDevice
            ? 'Listening on-device ($localeId). Download the offline language pack in phone settings for no-signal use.'
            : 'Listening via browser speech API (web demo — not offline on web).',
      );
    } catch (e) {
      return (
        started: false,
        usedOnDevice: false,
        message: 'Could not start microphone listening: $e',
      );
    }
  }

  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  /// Reads back the understood rescue card aloud so the survivor can confirm.
  Future<void> speakReadBack(String text, {String language = 'en-IN'}) async {
    try {
      await _tts.stop();
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(0.92);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS unavailable: $e');
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
