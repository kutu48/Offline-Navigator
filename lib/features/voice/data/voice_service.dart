import 'package:flutter_tts/flutter_tts.dart';

abstract interface class VoiceService {
  /// Returns a warning when no offline Indonesian voice is usable.
  Future<String?> prepare(double volume);
  Future<void> speak(String text);
  Future<void> stop();
}

class TtsVoiceService implements VoiceService {
  final FlutterTts _tts = FlutterTts();

  @override
  Future<String?> prepare(double volume) async {
    const warning = 'Suara Indonesia offline belum terpasang. Pasang lewat '
        'Pengaturan HP > Text-to-speech > Unduh data suara.';
    try {
      await _tts.setVolume(volume);
      if (await _tts.isLanguageAvailable('id-ID') != true) return warning;
      await _tts.setLanguage('id-ID');
      try {
        if (await _tts.isLanguageInstalled('id-ID') != true) return warning;
      } catch (_) {
        // Only Android can tell whether the voice data is on the device.
      }
      return null;
    } catch (_) {
      return warning;
    }
  }

  @override
  Future<void> speak(String text) async => _tts.speak(text);

  @override
  Future<void> stop() async => _tts.stop();
}
