import 'package:flutter_test/flutter_test.dart';
import 'package:visionassist/data/gallery_repository.dart';
import 'package:visionassist/services/app_services.dart';
import 'package:visionassist/services/device_bridge.dart';
import 'package:visionassist/services/model_loader.dart';
import 'package:visionassist/services/speech_service.dart';
import 'package:visionassist/ui/app_shell.dart';

void main() {
  testWidgets('mock device lab emits and displays sensor messages', (tester) async {
    final bridge = MockDeviceBridge();
    await tester.pumpWidget(
      VisionAssistApp(
        services: AppServices(
          gallery: InMemoryGalleryRepository(),
          deviceBridge: bridge,
          speech: RecordingSpeechService(),
          modelLoader: ModelLoader(),
        ),
      ),
    );

    await tester.tap(find.text('Test Lab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect mock device'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate 40 cm'));
    await tester.pumpAndSettle();

    expect(find.text('Latest distance: 40.0 cm'), findsOneWidget);
    expect(find.text('Mock sensor sequence 0'), findsOneWidget);
    await bridge.close();
  });
}
