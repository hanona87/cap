import 'package:flutter/services.dart';

import 'speech_service.dart';

class AssistDecision {
  const AssistDecision(this.eventKey, this.text);

  final String eventKey;
  final String text;
}

class DecisionEngine {
  DecisionEngine({
    this.minimumConfidence = 0.35,
    this.distanceWarningCm = 60,
    this.cooldown = const Duration(seconds: 3),
  });

  final double minimumConfidence;
  final double distanceWarningCm;
  final Duration cooldown;
  final Map<String, DateTime> _lastAnnounced = {};

  AssistDecision? decide({
    required double? distanceCentimeters,
    required List<({String label, double confidence})> detections,
    required String languageCode,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    if (distanceCentimeters != null && distanceCentimeters <= distanceWarningCm) {
      return _withCooldown(
        AssistDecision(
        'near_obstacle',
        languageCode == 'ar' ? 'عائق قريب' : 'Obstacle nearby',
        ),
        currentTime,
      );
    }
    final usable = detections
        .where((detection) => detection.confidence >= minimumConfidence)
        .toList()
      ..sort((a, b) {
        final priority = _priority(b.label) - _priority(a.label);
        return priority != 0 ? priority : b.confidence.compareTo(a.confidence);
      });
    if (usable.isEmpty) return null;

    final label = usable.first.label.toLowerCase();
    final phrase = _phrases[languageCode]?[label] ??
        (languageCode == 'ar' ? 'تم رصد $label' : '$label detected');
    return _withCooldown(AssistDecision(label, phrase), currentTime);
  }

  AssistDecision? _withCooldown(AssistDecision decision, DateTime now) {
    final previous = _lastAnnounced[decision.eventKey];
    if (previous != null && now.difference(previous) < cooldown) return null;
    _lastAnnounced[decision.eventKey] = now;
    return decision;
  }

  Future<void> announce(
    AssistDecision decision, {
    required SpeechService speech,
    required String languageCode,
  }) async {
    await HapticFeedback.selectionClick();
    await speech.speak(decision.text, languageCode);
  }

  int _priority(String label) => switch (label.toLowerCase()) {
        'stairs' || 'curb' || 'pothole' => 100,
        'door' || 'doorway' || 'open door' => 90,
        'person' => 80,
        'car' || 'bus' || 'truck' || 'motorcycle' => 75,
        'bicycle' || 'pedestrian crossing' => 70,
        _ => 10,
      };

  static const _phrases = {
    'en': {
      'stairs': 'Stairs ahead',
      'curb': 'Curb ahead',
      'pothole': 'Road hazard ahead',
      'door': 'Door ahead',
      'doorway': 'Doorway ahead',
      'open door': 'Open door ahead',
      'person': 'Person ahead',
      'car': 'Vehicle nearby',
      'bus': 'Vehicle nearby',
      'truck': 'Vehicle nearby',
      'motorcycle': 'Vehicle nearby',
      'bicycle': 'Bicycle nearby',
      'pedestrian crossing': 'Crossing ahead',
    },
    'ar': {
      'stairs': 'درج أمامك',
      'curb': 'رصيف أمامك',
      'pothole': 'خطر في الطريق أمامك',
      'door': 'باب أمامك',
      'doorway': 'مدخل أمامك',
      'open door': 'باب مفتوح أمامك',
      'person': 'شخص أمامك',
      'car': 'مركبة قريبة',
      'bus': 'مركبة قريبة',
      'truck': 'مركبة قريبة',
      'motorcycle': 'مركبة قريبة',
      'bicycle': 'دراجة قريبة',
      'pedestrian crossing': 'معبر أمامك',
    },
  };
}
