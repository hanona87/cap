import 'package:flutter_tts/flutter_tts.dart';

abstract interface class SpeechService {
  Future<void> speak(String text, String languageCode);
  Future<void> stop();
}

class FlutterSpeechService implements SpeechService {
  FlutterSpeechService([FlutterTts? engine]) : _engine = engine ?? FlutterTts();

  final FlutterTts _engine;

  @override
  Future<void> speak(String text, String languageCode) async {
    final locale = switch (languageCode) {
      'ar' => 'ar-SA',
      'en' => 'en-US',
      _ => throw ArgumentError.value(languageCode, 'languageCode'),
    };
    await _engine.setLanguage(locale);
    await _engine.speak(text);
  }

  @override
  Future<void> stop() async {
    await _engine.stop();
  }
}

class RecordingSpeechService implements SpeechService {
  final List<({String text, String languageCode})> utterances = [];

  @override
  Future<void> speak(String text, String languageCode) async {
    utterances.add((text: text, languageCode: languageCode));
  }

  @override
  Future<void> stop() async {}
}
