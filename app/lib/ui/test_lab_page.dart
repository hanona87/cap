import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/app_settings.dart';
import '../models/gallery_entry.dart';
import '../services/app_services.dart';
import '../services/decision_engine.dart';
import '../services/device_bridge.dart';
import '../services/model_loader.dart';
import 'app_strings.dart';

class TestLabPage extends StatefulWidget {
  const TestLabPage({
    required this.services,
    required this.settings,
    super.key,
  });

  final AppServices services;
  final AppSettings settings;

  @override
  State<TestLabPage> createState() => _TestLabPageState();
}

class _ScoredCase {
  const _ScoredCase({
    required this.photo,
    required this.expected,
    this.predicted,
    this.confidence,
  });

  final Uint8List photo;
  final String expected;
  final String? predicted;
  final double? confidence;

  _ScoredCase withPrediction(Detection? detection) => _ScoredCase(
    photo: photo,
    expected: expected,
    predicted: detection?.label,
    confidence: detection?.confidence,
  );

  bool get correct => predicted?.toLowerCase() == expected.toLowerCase();
}

class _TestLabPageState extends State<TestLabPage> {
  final _picker = ImagePicker();
  final List<_ScoredCase> _cases = [];
  StreamSubscription<DeviceTelemetry>? _telemetrySubscription;
  StreamSubscription<DeviceConnectionState>? _connectionSubscription;
  LoadedDetector? _detector;
  List<_ScoredCase> _scoredCases = [];
  String? _expectedClass;
  String? _status;
  double _sliderDistance = 300;
  DeviceTelemetry? _telemetry;
  DeviceConnectionState _connectionState = DeviceConnectionState.disconnected;
  bool _isEvaluating = false;
  bool _modelAvailable = false;
  AssistDecision? _lastDecision;

  @override
  void initState() {
    super.initState();
    _connectionState = widget.services.deviceBridge.connectionState;
    unawaited(_refreshModelAvailability());
    _telemetrySubscription = widget.services.deviceBridge.telemetry().listen(
      _onTelemetry,
    );
    _connectionSubscription = widget.services.deviceBridge
        .connectionStates()
        .listen((state) {
          if (mounted) setState(() => _connectionState = state);
        });
  }

  Future<void> _refreshModelAvailability() async {
    final available = await widget.services.modelLoader.hasManifest();
    if (mounted) setState(() => _modelAvailable = available);
  }

  void _onTelemetry(DeviceTelemetry telemetry) {
    if (!mounted) return;
    setState(() => _telemetry = telemetry);
    final settings = widget.settings;
    final engine = DecisionEngine(
      minimumConfidence: settings.detectionConfidence,
      warningDistanceCm: settings.warningDistanceCm.toDouble(),
      criticalDistanceCm: settings.criticalDistanceCm.toDouble(),
      cooldown: Duration(milliseconds: settings.speechDebounceMs),
      phrases: widget.services.phrases,
    );
    final decision = engine.decide(
      distanceCentimeters: telemetry.distanceCentimeters,
      detections: const [],
      languageCode: settings.languageCode,
    );
    if (decision == null) return;
    _lastDecision = decision;
    unawaited(
      widget.services.scheduler.announce(
        decision,
        languageCode: settings.languageCode,
        settings: settings,
      ),
    );
    unawaited(
      widget.services.gallery.recordEvent(
        EventLogRecord(
          id: null,
          timestamp: DateTime.now(),
          eventType: 'obstacle',
          source: 'mock',
          label: decision.eventKey,
        ),
      ),
    );
  }

  Future<void> _connectMock() async {
    await widget.services.deviceBridge.connect();
    if (mounted) {
      setState(
        () => _status = 'Mock connected. No physical device is attached.',
      );
    }
  }

  Future<void> _setMockDistance(double value) async {
    _sliderDistance = value;
    await widget.services.deviceBridge.setMockDistanceCm(value.round());
    if (mounted) setState(() {});
  }

  Future<void> _pickTestPhotos() async {
    final expected = _expectedClass;
    if (expected == null) {
      setState(
        () =>
            _status = 'Load a verified detector before selecting test labels.',
      );
      return;
    }
    try {
      final files = await _picker.pickMultiImage(
        imageQuality: 100,
        maxWidth: 1600,
      );
      if (files.isEmpty) return;
      final photos = await Future.wait(files.map((file) => file.readAsBytes()));
      if (!mounted) return;
      setState(() {
        _cases.addAll(
          photos.map((photo) => _ScoredCase(photo: photo, expected: expected)),
        );
        _scoredCases = [];
        _status = '${photos.length} local test images added as "$expected".';
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _status = 'Test image picker error: ${error.message}');
      }
    }
  }

  Future<void> _loadDetector() async {
    try {
      _detector ??= await widget.services.modelLoader.load();
      if (!mounted) return;
      setState(() {
        _modelAvailable = true;
        _expectedClass ??= _detector!.classNames.first;
        _status = 'Verified detector ready for local evaluation.';
      });
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _status = 'Model runtime error: ${error.message}');
      }
    }
  }

  Future<void> _importModel() async {
    try {
      final imported = await widget.services.modelLoader.importColabZip();
      if (!mounted || !imported) return;
      await _refreshModelAvailability();
      setState(() => _status = 'Verified Colab detector imported locally.');
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _status = 'Artifact rejected: ${error.message}');
      }
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _status = 'File import failed: ${error.message}');
      }
    }
  }

  Future<void> _runEvaluation() async {
    if (_cases.isEmpty || _isEvaluating) return;
    setState(() {
      _isEvaluating = true;
      _status = null;
    });
    try {
      _detector ??= await widget.services.modelLoader.load();
      final scored = <_ScoredCase>[];
      for (final testCase in _cases) {
        final detections = _detector!.detect(testCase.photo);
        final top = detections.isEmpty
            ? null
            : detections.reduce(
                (left, right) =>
                    left.confidence >= right.confidence ? left : right,
              );
        scored.add(testCase.withPrediction(top));
      }
      final now = DateTime.now().toUtc();
      final correct = scored.where((item) => item.correct).length;
      final report = {
        'created_at': now.toIso8601String(),
        'model_version': await widget.services.modelLoader.modelVersion(),
        'total': scored.length,
        'correct': correct,
        'accuracy': scored.isEmpty ? null : correct / scored.length,
        'cases': [
          for (final item in scored)
            {
              'expected': item.expected,
              'predicted': item.predicted,
              'confidence': item.confidence,
              'correct': item.correct,
            },
        ],
        'privacy': 'No test image bytes are included in this report.',
      };
      final record = TestRunRecord(
        id: now.microsecondsSinceEpoch.toString(),
        startedAt: now,
        completedAt: now,
        total: scored.length,
        correct: correct,
        modelVersion: await widget.services.modelLoader.modelVersion(),
        reportJson: jsonEncode(report),
      );
      await widget.services.gallery.saveTestRun(record);
      await widget.services.gallery.recordEvent(
        EventLogRecord(
          id: null,
          timestamp: now,
          eventType: 'test_run',
          source: 'test_lab',
          score: scored.isEmpty ? null : record.accuracy,
        ),
      );
      if (!mounted) return;
      setState(() {
        _scoredCases = scored;
        _status = 'Measured on ${scored.length} labeled local images.';
      });
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _status = 'Evaluation runtime error: ${error.message}');
      }
    } finally {
      if (mounted) setState(() => _isEvaluating = false);
    }
  }

  Future<void> _exportReport() async {
    if (_scoredCases.isEmpty) return;
    final correct = _scoredCases.where((item) => item.correct).length;
    final report = {
      'generated_at': DateTime.now().toUtc().toIso8601String(),
      'model_version': await widget.services.modelLoader.modelVersion(),
      'total': _scoredCases.length,
      'correct': correct,
      'accuracy_percent': 100 * correct / _scoredCases.length,
      'cases': [
        for (final item in _scoredCases)
          {
            'expected': item.expected,
            'predicted': item.predicted,
            'confidence': item.confidence,
            'correct': item.correct,
          },
      ],
      'privacy': 'Images and personal data are excluded.',
    };
    await SharePlus.instance.share(
      ShareParams(
        subject: 'VisionAssist measured accuracy report',
        text: const JsonEncoder.withIndent('  ').convert(report),
      ),
    );
  }

  @override
  void dispose() {
    _telemetrySubscription?.cancel();
    _connectionSubscription?.cancel();
    _detector?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.settings.languageCode);
    final bridge = widget.services.deviceBridge;
    final accuracy = _scoredCases.isEmpty
        ? null
        : _scoredCases.where((item) => item.correct).length /
              _scoredCases.length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: ListTile(
            leading: const Icon(Icons.developer_board),
            title: Text(strings.simulated),
            subtitle: Text(strings.mockOnly),
          ),
        ),
        if (_connectionState == DeviceConnectionState.disconnected)
          FilledButton.icon(
            onPressed: _connectMock,
            icon: const Icon(Icons.bluetooth_connected),
            label: Text(strings.connectMock),
          )
        else
          OutlinedButton(
            onPressed: bridge.disconnect,
            child: Text(strings.disconnectMock),
          ),
        Text(
          _telemetry == null
              ? 'Heartbeat: -- · Battery: -- · Distance: --'
              : 'Heartbeat: ${_telemetry!.heartbeatId} · '
                    'Battery: ${_telemetry!.batteryPercent ?? '--'}% · '
                    'Distance: ${_telemetry!.distanceCentimeters?.toStringAsFixed(0) ?? '--'} cm',
          semanticsLabel: 'Device heartbeat, battery and distance status',
        ),
        Semantics(
          label: strings.obstacleDistance,
          value: '${_sliderDistance.round()} cm',
          child: Slider(
            value: _sliderDistance,
            min: 0,
            max: 300,
            divisions: 300,
            label: '${_sliderDistance.round()} cm',
            onChanged: _connectionState == DeviceConnectionState.disconnected
                ? null
                : (value) => setState(() => _sliderDistance = value),
            onChangeEnd: _connectionState == DeviceConnectionState.disconnected
                ? null
                : _setMockDistance,
          ),
        ),
        Text(
          _sliderDistance <= widget.settings.criticalDistanceCm
              ? '${strings.critical}: ${_sliderDistance.round()} cm'
              : _sliderDistance <= widget.settings.warningDistanceCm
              ? '${strings.warning}: ${_sliderDistance.round()} cm'
              : '${strings.safeDistance}: ${_sliderDistance.round()} cm',
        ),
        if (_lastDecision != null)
          Semantics(
            liveRegion: true,
            child: Text('Last spoken warning: ${_lastDecision!.text}'),
          ),
        const Divider(),
        if (_modelAvailable)
          FilledButton(
            onPressed: _loadDetector,
            child: Text(strings.loadDetector),
          )
        else ...[
          Text(strings.modelMissingCTA),
          OutlinedButton.icon(
            onPressed: _importModel,
            icon: const Icon(Icons.file_open_outlined),
            label: Text(strings.importModel),
          ),
        ],
        if (_detector != null) ...[
          DropdownButtonFormField<String>(
            initialValue: _expectedClass,
            decoration: InputDecoration(labelText: strings.testCaseExpected),
            items: [
              for (final name in _detector!.classNames)
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (value) => setState(() => _expectedClass = value),
          ),
          OutlinedButton.icon(
            onPressed: _pickTestPhotos,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(strings.addTestImages),
          ),
        ],
        Text('${strings.testImages}: ${_cases.length}'),
        FilledButton.icon(
          onPressed: _isEvaluating ? null : _runEvaluation,
          icon: const Icon(Icons.play_arrow),
          label: Text(strings.runEvaluation),
        ),
        if (accuracy != null) ...[
          Semantics(
            liveRegion: true,
            label:
                '${strings.accuracy} ${(accuracy * 100).toStringAsFixed(1)}%',
            child: Text(
              '${strings.accuracy}: ${(accuracy * 100).toStringAsFixed(1)}% '
              '(${_scoredCases.where((item) => item.correct).length}/${_scoredCases.length})',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _exportReport,
            icon: const Icon(Icons.ios_share),
            label: Text(strings.exportReport),
          ),
          for (final item in _scoredCases)
            ListTile(
              leading: Icon(
                item.correct ? Icons.check_circle_outline : Icons.error_outline,
              ),
              title: Text(
                '${item.expected} → ${item.predicted ?? 'no detection'}',
              ),
              subtitle: Text(
                item.confidence == null
                    ? 'No prediction'
                    : 'Confidence ${(item.confidence! * 100).toStringAsFixed(1)}%',
              ),
            ),
        ],
        if (_status != null) Semantics(liveRegion: true, child: Text(_status!)),
        if (bridge is MockDeviceBridge && bridge.lastVibrationCommand != null)
          SelectableText(
            'Mock vibration command: ${bridge.lastVibrationCommand!.trim()}',
          ),
        if (_lastDecision == null)
          const Text(
            'A measured accuracy score appears only after running labeled images.',
          ),
      ],
    );
  }
}
