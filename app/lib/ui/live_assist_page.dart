import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_services.dart';
import '../services/decision_engine.dart';
import '../services/device_bridge.dart';
import '../services/model_loader.dart';
import 'app_strings.dart';

class LiveAssistPage extends StatefulWidget {
  const LiveAssistPage({
    required this.services,
    required this.languageCode,
    super.key,
  });

  final AppServices services;
  final String languageCode;

  @override
  State<LiveAssistPage> createState() => _LiveAssistPageState();
}

class _LiveAssistPageState extends State<LiveAssistPage>
    with WidgetsBindingObserver {
  final _decisionEngine = DecisionEngine();
  CameraController? _camera;
  LoadedDetector? _detector;
  StreamSubscription<DeviceMessage>? _deviceSubscription;
  Timer? _assistTimer;
  String? _status;
  double? _distanceCentimeters;
  List<Detection> _detections = [];
  bool _isProcessing = false;
  bool _isStarting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deviceSubscription = widget.services.deviceBridge.messages.listen(
      _onDeviceMessage,
    );
  }

  @override
  void didUpdateWidget(covariant LiveAssistPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services.deviceBridge != widget.services.deviceBridge) {
      _deviceSubscription?.cancel();
      _deviceSubscription = widget.services.deviceBridge.messages.listen(
        _onDeviceMessage,
      );
    }
  }

  void _onDeviceMessage(DeviceMessage message) {
    if (message is DistanceReading && mounted) {
      setState(() => _distanceCentimeters = message.centimeters);
      if (_assistTimer != null) {
        unawaited(_announce(detections: const []));
      }
    }
  }

  Future<void> _startCamera() async {
    if (_isStarting || _camera != null) return;
    setState(() {
      _isStarting = true;
      _status = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('No camera is available on this device.');
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _camera = controller);
    } on CameraException catch (error) {
      if (mounted) setState(() => _status = 'Camera error: ${error.description}');
    } on PlatformException catch (error) {
      if (mounted) setState(() => _status = 'Camera permission/error: ${error.message}');
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  Future<void> _startAssist() async {
    if (_camera == null || _assistTimer != null) return;
    try {
      _detector ??= await widget.services.modelLoader.load();
    } on FlutterError catch (error) {
      if (mounted) setState(() => _status = error.message);
      return;
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
      return;
    } on StateError catch (error) {
      if (mounted) setState(() => _status = error.message);
      return;
    }
    setState(() => _status = AppStrings(widget.languageCode).modelReady);
    _assistTimer = Timer.periodic(
      const Duration(milliseconds: 900),
      (_) => unawaited(_analyzeCurrentFrame()),
    );
    await _analyzeCurrentFrame();
  }

  Future<void> _analyzeCurrentFrame() async {
    final camera = _camera;
    final detector = _detector;
    if (_isProcessing || camera == null || detector == null) return;
    _isProcessing = true;
    try {
      final photo = await camera.takePicture();
      final bytes = await photo.readAsBytes();
      final results = detector.detect(bytes);
      if (!mounted) return;
      setState(() {
        _detections = results;
        _status = results.isEmpty
            ? AppStrings(widget.languageCode).noDetection
            : '${results.length} detections';
      });
      await _announce(detections: results);
    } on CameraException catch (error) {
      if (mounted) setState(() => _status = 'Camera error: ${error.description}');
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = 'Image/model error: ${error.message}');
    } on StateError catch (error) {
      if (mounted) setState(() => _status = 'Model error: ${error.message}');
    } on PlatformException catch (error) {
      if (mounted) setState(() => _status = 'Device error: ${error.message}');
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> _announce({
    required List<Detection> detections,
  }) async {
    final decision = _decisionEngine.decide(
      distanceCentimeters: _distanceCentimeters,
      detections: [
        for (final detection in detections)
          (label: detection.label, confidence: detection.confidence),
      ],
      languageCode: widget.languageCode,
    );
    if (decision == null) return;
    await widget.services.gallery.recordEvent(
      decision.eventKey,
      DateTime.now(),
    );
    await _decisionEngine.announce(
      decision,
      speech: widget.services.speech,
      languageCode: widget.languageCode,
    );
  }

  void _stopAssist() {
    _assistTimer?.cancel();
    _assistTimer = null;
  }

  Future<void> _stopCamera() async {
    _stopAssist();
    final camera = _camera;
    _camera = null;
    await camera?.dispose();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_stopCamera());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _assistTimer?.cancel();
    _deviceSubscription?.cancel();
    _camera?.dispose();
    _detector?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(widget.languageCode);
    final camera = _camera;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(strings.prototypeWarning),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Local camera preview. ESP32-CAM transport is not connected.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (camera != null && camera.value.isInitialized)
                  AspectRatio(
                    aspectRatio: camera.value.aspectRatio,
                    child: CameraPreview(camera),
                  )
                else
                  const SizedBox(
                    height: 220,
                    child: Center(child: Icon(Icons.camera_alt_outlined, size: 64)),
                  ),
                const SizedBox(height: 12),
                if (camera == null)
                  FilledButton.icon(
                    onPressed: _isStarting ? null : _startCamera,
                    icon: const Icon(Icons.camera_alt),
                    label: Text(strings.cameraStart),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _assistTimer == null ? _startAssist : null,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(strings.assistStart),
                      ),
                      OutlinedButton.icon(
                        onPressed: _assistTimer == null ? null : _stopAssist,
                        icon: const Icon(Icons.stop),
                        label: Text(strings.assistStop),
                      ),
                      OutlinedButton(
                        onPressed: _detector == null
                            ? null
                            : _analyzeCurrentFrame,
                        child: Text(strings.analyzeFrame),
                      ),
                      TextButton(
                        onPressed: _stopCamera,
                        child: Text(strings.stopCamera),
                      ),
                    ],
                  ),
                if (_status != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(_status!),
                  ),
                ],
                if (_distanceCentimeters != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.sensors),
                    title: Text(
                      '${_distanceCentimeters!.toStringAsFixed(1)} cm',
                    ),
                    subtitle: Text(
                      widget.services.deviceBridge.isConnected
                          ? strings.simulated
                          : 'Sensor disconnected',
                    ),
                  ),
              ],
            ),
          ),
        ),
        for (final detection in _detections)
          ListTile(
            leading: const Icon(Icons.center_focus_strong),
            title: Text(detection.label),
            subtitle: Text(
              '${(detection.confidence * 100).toStringAsFixed(1)}%',
            ),
          ),
      ],
    );
  }
}
