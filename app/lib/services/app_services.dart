import '../data/gallery_repository.dart';
import 'device_bridge.dart';
import 'model_loader.dart';
import 'speech_service.dart';

class AppServices {
  const AppServices({
    required this.gallery,
    required this.deviceBridge,
    required this.speech,
    required this.modelLoader,
  });

  final GalleryRepository gallery;
  final MockDeviceBridge deviceBridge;
  final SpeechService speech;
  final ModelLoader modelLoader;
}
