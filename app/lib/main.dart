import 'package:material_ui/material_ui.dart';

import 'data/gallery_repository.dart';
import 'services/app_services.dart';
import 'services/device_bridge.dart';
import 'services/model_loader.dart';
import 'services/speech_service.dart';
import 'ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final gallery = await SqliteGalleryRepository.open();
  runApp(
    VisionAssistApp(
      services: AppServices(
        gallery: gallery,
        deviceBridge: MockDeviceBridge(),
        speech: FlutterSpeechService(),
        modelLoader: ModelLoader(),
      ),
    ),
  );
}
