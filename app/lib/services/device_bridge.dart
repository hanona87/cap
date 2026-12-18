import 'dart:async';
import 'dart:convert';

sealed class DeviceMessage {
  const DeviceMessage(this.sequence);

  final int sequence;
}

class DistanceReading extends DeviceMessage {
  const DistanceReading(super.sequence, this.centimeters);

  final double centimeters;
}

class DeviceStatus extends DeviceMessage {
  const DeviceStatus(super.sequence, this.message);

  final String message;
}

class DeviceProtocol {
  static const version = 1;
  static const maxVibrationMilliseconds = 500;

  static DeviceMessage parseLine(String line) {
    final decoded = jsonDecode(line);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Device message must be a JSON object.');
    }
    if (decoded['v'] != version) {
      throw FormatException('Unsupported device protocol version: ${decoded['v']}');
    }
    final sequence = decoded['seq'];
    if (sequence is! int || sequence < 0) {
      throw const FormatException('Device sequence number must be a non-negative integer.');
    }
    switch (decoded['type']) {
      case 'distance':
        final centimeters = decoded['cm'];
        if (centimeters is! num ||
            !centimeters.isFinite ||
            centimeters < 0 ||
            centimeters > 400) {
          throw const FormatException('Distance must be between 0 and 400 centimeters.');
        }
        return DistanceReading(sequence, centimeters.toDouble());
      case 'status':
        final message = decoded['message'];
        if (message is! String || message.isEmpty || message.length > 120) {
          throw const FormatException('Status message must contain 1 to 120 characters.');
        }
        return DeviceStatus(sequence, message);
      default:
        throw FormatException('Unsupported device message type: ${decoded['type']}');
    }
  }

  static String encodeVibration({
    required int sequence,
    required bool enabled,
    required int durationMilliseconds,
  }) {
    if (sequence < 0) {
      throw ArgumentError.value(sequence, 'sequence', 'Must be non-negative.');
    }
    if (durationMilliseconds < 0 ||
        durationMilliseconds > maxVibrationMilliseconds) {
      throw ArgumentError.value(
        durationMilliseconds,
        'durationMilliseconds',
        'Must be between 0 and $maxVibrationMilliseconds.',
      );
    }
    if (!enabled && durationMilliseconds != 0) {
      throw ArgumentError('A disabled vibration command must have zero duration.');
    }
    return '${jsonEncode({
          'v': version,
          'seq': sequence,
          'type': 'vibration',
          'enabled': enabled,
          'duration_ms': durationMilliseconds,
        })}\n';
  }
}

abstract interface class DeviceBridge {
  Stream<DeviceMessage> get messages;
  bool get isConnected;
  Future<void> connect();
  Future<void> disconnect();
  Future<void> setVibration(bool enabled, {int durationMilliseconds = 180});
}

class MockDeviceBridge implements DeviceBridge {
  final StreamController<DeviceMessage> _controller =
      StreamController<DeviceMessage>.broadcast();
  int _sequence = 0;
  bool _isConnected = false;
  String? lastCommand;

  @override
  Stream<DeviceMessage> get messages => _controller.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  Future<void> connect() async {
    _isConnected = true;
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
  }

  void simulateDistance(double centimeters) {
    if (!_isConnected) {
      throw StateError('Connect the mock bridge before simulating sensor messages.');
    }
    final message = DeviceProtocol.parseLine(
      jsonEncode({
        'v': DeviceProtocol.version,
        'seq': _sequence++,
        'type': 'distance',
        'cm': centimeters,
      }),
    );
    _controller.add(message);
  }

  @override
  Future<void> setVibration(
    bool enabled, {
    int durationMilliseconds = 180,
  }) async {
    if (!_isConnected) {
      throw StateError('Connect the mock bridge before sending commands.');
    }
    lastCommand = DeviceProtocol.encodeVibration(
      sequence: _sequence++,
      enabled: enabled,
      durationMilliseconds: enabled ? durationMilliseconds : 0,
    );
  }

  Future<void> close() => _controller.close();
}
