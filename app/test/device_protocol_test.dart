import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionassist/services/device_bridge.dart';

void main() {
  group('DeviceProtocol', () {
    test('parses bounded HC-05 distance messages', () {
      final message = DeviceProtocol.parseLine(
        '{"v":1,"seq":4,"type":"distance","cm":52.5}',
      );

      expect(message, isA<DistanceReading>());
      expect((message as DistanceReading).centimeters, 52.5);
      expect(message.sequence, 4);
    });

    test('rejects invalid protocol versions and distances', () {
      expect(
        () => DeviceProtocol.parseLine(
          '{"v":2,"seq":0,"type":"distance","cm":20}',
        ),
        throwsFormatException,
      );
      expect(
        () => DeviceProtocol.parseLine(
          '{"v":1,"seq":0,"type":"distance","cm":401}',
        ),
        throwsFormatException,
      );
    });

    test('bounds vibration commands', () {
      final frame = DeviceProtocol.encodeVibration(
        sequence: 8,
        enabled: true,
        durationMilliseconds: 180,
      );
      expect(frame.endsWith('\n'), isTrue);
      expect(jsonDecode(frame)['duration_ms'], 180);
      expect(
        () => DeviceProtocol.encodeVibration(
          sequence: 8,
          enabled: true,
          durationMilliseconds: 501,
        ),
        throwsArgumentError,
      );
    });
  });
}
