import 'package:flutter_test/flutter_test.dart';
import 'package:visionassist/services/decision_engine.dart';

void main() {
  group('DecisionEngine', () {
    test('prioritizes an independent close-range sensor alert', () {
      final engine = DecisionEngine();

      final decision = engine.decide(
        distanceCentimeters: 30,
        detections: [(label: 'person', confidence: 0.99)],
        languageCode: 'en',
        now: DateTime.utc(2026),
      );

      expect(decision?.eventKey, 'near_obstacle');
      expect(decision?.text, 'Obstacle nearby');
    });

    test('prioritizes navigation hazards and suppresses repeated announcements', () {
      final engine = DecisionEngine();
      final time = DateTime.utc(2026);
      final detections = [
        (label: 'person', confidence: 0.99),
        (label: 'stairs', confidence: 0.40),
      ];

      final first = engine.decide(
        distanceCentimeters: null,
        detections: detections,
        languageCode: 'ar',
        now: time,
      );
      final repeated = engine.decide(
        distanceCentimeters: null,
        detections: detections,
        languageCode: 'ar',
        now: time.add(const Duration(seconds: 1)),
      );

      expect(first?.text, 'درج أمامك');
      expect(repeated, isNull);
    });
  });
}
