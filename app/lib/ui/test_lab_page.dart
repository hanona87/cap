import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/app_services.dart';
import '../services/device_bridge.dart';
import 'app_strings.dart';

class TestLabPage extends StatefulWidget {
  const TestLabPage({
    required this.services,
    required this.languageCode,
    super.key,
  });

  final AppServices services;
  final String languageCode;

  @override
  State<TestLabPage> createState() => _TestLabPageState();
}

class _TestLabPageState extends State<TestLabPage> {
  StreamSubscription<DeviceMessage>? _subscription;
  String _status = 'Ready';
  String? _lastCommand;
  double? _distance;

  @override
  void initState() {
    super.initState();
    _subscription = widget.services.deviceBridge.messages.listen((message) {
      if (!mounted) return;
      setState(() {
        if (message is DistanceReading) {
          _distance = message.centimeters;
          _status = 'Mock sensor sequence ${message.sequence}';
        } else if (message is DeviceStatus) {
          _status = message.message;
        }
      });
      if (message is DistanceReading) {
        unawaited(widget.services.gallery.recordEvent(
          'mock_distance:${message.centimeters}',
          DateTime.now(),
        ));
      }
    });
  }

  Future<void> _connect() async {
    await widget.services.deviceBridge.connect();
    if (mounted) setState(() => _status = 'Mock bridge connected; no hardware attached.');
  }

  Future<void> _sendVibration() async {
    await widget.services.deviceBridge.setVibration(true, durationMilliseconds: 180);
    if (mounted) {
      setState(() {
        _lastCommand = widget.services.deviceBridge.lastCommand;
        _status = 'Mock vibration command recorded; actuator not tested.';
      });
    }
  }

  Future<void> _speak(String languageCode) async {
    final phrase = languageCode == 'ar' ? 'عائق قريب' : 'Obstacle nearby';
    await widget.services.speech.speak(phrase, languageCode);
    if (mounted) setState(() => _status = 'TTS request sent ($languageCode).');
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.languageCode);
    final bridge = widget.services.deviceBridge;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: ListTile(
            leading: const Icon(Icons.developer_board),
            title: Text(strings.simulated),
            subtitle: const Text(
              'Protocol behavior only. HC-05, STM32, HC-SR04 and vibration hardware are not connected.',
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: bridge.isConnected ? null : _connect,
          icon: const Icon(Icons.bluetooth_connected),
          label: Text(strings.connectMock),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed:
                  bridge.isConnected ? () => bridge.simulateDistance(40) : null,
              child: Text(strings.nearSensor),
            ),
            OutlinedButton(
              onPressed:
                  bridge.isConnected ? () => bridge.simulateDistance(80) : null,
              child: Text(strings.farSensor),
            ),
            OutlinedButton.icon(
              onPressed: bridge.isConnected ? _sendVibration : null,
              icon: const Icon(Icons.vibration),
              label: Text(strings.vibration),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => _speak('ar'),
              child: Text(strings.speakArabic),
            ),
            OutlinedButton(
              onPressed: () => _speak('en'),
              child: Text(strings.speakEnglish),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(_status)),
        if (_distance != null) Text('Latest distance: ${_distance!.toStringAsFixed(1)} cm'),
        if (_lastCommand != null)
          SelectableText('HC-05 command: ${_lastCommand!.trim()}'),
        const SizedBox(height: 12),
        Text(
          strings.isArabic
              ? 'لا يقيس هذا المختبر زمن استجابة العتاد أو دقة النموذج.'
              : 'This lab does not measure hardware latency or model accuracy.',
        ),
      ],
    );
  }
}
