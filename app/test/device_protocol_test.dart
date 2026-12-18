import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionassist/services/device_bridge.dart';

void main() {
  group('Device telemetry schema', () {
    test('parses valid mock telemetry with bounded distance and battery', () {
      final telemetry = DeviceTelemetry.parse(
        jsonEncode({
          'type': 'telemetry',
          'ts_ms': 100,
          'distance_cm': 52,
          'battery_pct': 87,
          'heartbeat_id': 4,
          'ultrasonic_ok': true,
        }),
      );

      expect(telemetry.distanceCentimeters, 52);
      expect(telemetry.batteryPercent, 87);
      expect(telemetry.heartbeatId, 4);
    });

    test('rejects invalid distance, battery and message types', () {
      for (final fields in [
        {'distance_cm': 301},
        {'battery_pct': 101},
        {'type': 'vibration_cmd'},
      ]) {
        expect(
          () => DeviceTelemetry.parse(
            jsonEncode({
              'type': 'telemetry',
              'ts_ms': 100,
              'distance_cm': 10,
              'battery_pct': 80,
              'heartbeat_id': 4,
              'ultrasonic_ok': true,
              ...fields,
            }),
          ),
          throwsFormatException,
        );
      }
    });
  });

  group('VibrationCommand', () {
    test('encodes the bounded firmware-ready schema', () {
      final command = VibrationCommand(
        pattern: VibrationPattern.critical,
        intensity: 80,
        durationMilliseconds: 300,
      );
      expect(command.encode().endsWith('\n'), isTrue);
      expect(jsonDecode(command.encode())['pattern'], 'critical');
      expect(jsonDecode(command.encode())['duration_ms'], 300);
    });

    test('rejects out-of-range values and nonzero off duration', () {
      expect(
        () => VibrationCommand(
          pattern: VibrationPattern.warn,
          intensity: 101,
          durationMilliseconds: 100,
        ).encode(),
        throwsArgumentError,
      );
      expect(
        () => VibrationCommand(
          pattern: VibrationPattern.off,
          intensity: 0,
          durationMilliseconds: 1,
        ).encode(),
        throwsArgumentError,
      );
    });
  });

  test(
    'slider distance drives telemetry and mock vibration records commands',
    () async {
      final bridge = MockDeviceBridge(
        heartbeatInterval: const Duration(seconds: 10),
      );
      final telemetry = bridge.telemetry().firstWhere(
        (sample) => sample.distanceCentimeters == 25,
      );
      await bridge.connect();
      await bridge.setMockDistanceCm(25);
      final sample = await telemetry;
      expect(sample.distanceCentimeters, 25);

      await bridge.sendVibration(
        const VibrationCommand(
          pattern: VibrationPattern.critical,
          intensity: 80,
          durationMilliseconds: 300,
        ),
      );
      expect(jsonDecode(bridge.lastVibrationCommand!)['pattern'], 'critical');
      await bridge.close();
    },
  );

  test('heartbeat timeout reports link loss once', () async {
    final bridge = MockDeviceBridge(
      heartbeatInterval: const Duration(milliseconds: 10),
      heartbeatTimeout: const Duration(milliseconds: 30),
    );
    final states = <DeviceConnectionState>[];
    final subscription = bridge.connectionStates().listen(states.add);
    await bridge.connect();
    bridge.simulateHeartbeatLoss();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(states, contains(DeviceConnectionState.mock));
    expect(states.last, DeviceConnectionState.disconnected);
    expect(
      states.where((state) => state == DeviceConnectionState.disconnected),
      hasLength(1),
    );
    await subscription.cancel();
    await bridge.close();
  });
}
