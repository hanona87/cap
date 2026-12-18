import 'dart:typed_data';

import 'package:camera/camera.dart';

abstract interface class FrameSource {
  Future<void> start();
  Future<Uint8List> captureFrame();
  Future<void> stop();
}

class PhoneCameraSource implements FrameSource {
  PhoneCameraSource(this.controller);

  final CameraController controller;

  @override
  Future<void> start() async {
    if (!controller.value.isInitialized) {
      await controller.initialize();
    }
  }

  @override
  Future<Uint8List> captureFrame() async {
    if (!controller.value.isInitialized) {
      throw StateError('Phone camera source is not initialized.');
    }
    final image = await controller.takePicture();
    return image.readAsBytes();
  }

  @override
  Future<void> stop() async {
    if (controller.value.isInitialized) await controller.dispose();
  }
}

class Esp32CamSource implements FrameSource {
  const Esp32CamSource(this.streamUri);

  final Uri streamUri;

  @override
  Future<void> start() => _unavailable();

  @override
  Future<Uint8List> captureFrame() => _unavailable();

  @override
  Future<void> stop() => _unavailable();

  Future<T> _unavailable<T>() => Future.error(
        UnimplementedError(
          'ESP32-CAM stream transport is a later integration. No network request was made.',
        ),
      );
}
