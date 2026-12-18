import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'data/gallery_repository.dart';
import 'models/app_settings.dart';
import 'services/app_services.dart';
import 'services/device_bridge.dart';
import 'services/model_loader.dart';
import 'services/phrase_catalog.dart';
import 'services/speech_service.dart';
import 'ui/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VisionAssistBootstrap());
}

class VisionAssistBootstrap extends StatefulWidget {
  const VisionAssistBootstrap({super.key});

  @override
  State<VisionAssistBootstrap> createState() => _VisionAssistBootstrapState();
}

class _VisionAssistBootstrapState extends State<VisionAssistBootstrap> {
  late Future<_BootstrapData> _bootstrap = _initialize();

  Future<_BootstrapData> _initialize() async {
    final gallery = await SqliteGalleryRepository.open();
    final settings = await gallery.loadSettings();
    final installed = await gallery.loadArtifact();
    PhraseCatalog phrases;
    if (installed != null) {
      final manifest = jsonDecode(installed.manifestJson);
      final phraseMap = manifest is Map<String, dynamic>
          ? manifest['phrases']
          : null;
      phrases = phraseMap is Map<String, dynamic>
          ? PhraseCatalog.fromMap(phraseMap)
          : await PhraseCatalog.load();
    } else {
      phrases = await PhraseCatalog.load();
    }
    final speech = FlutterSpeechService();
    await speech.configure(settings);
    final bridge = MockDeviceBridge();
    return _BootstrapData(
      services: AppServices(
        gallery: gallery,
        deviceBridge: bridge,
        speech: speech,
        modelLoader: ModelLoader(repository: gallery),
        phrases: phrases,
      ),
      settings: settings,
    );
  }

  void _retry() {
    setState(() => _bootstrap = _initialize());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_BootstrapData>(
    future: _bootstrap,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 56),
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Local startup failed: ${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Retry startup'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: Semantics(
                liveRegion: true,
                label: 'Loading local database and AI configuration',
                child: const CircularProgressIndicator(),
              ),
            ),
          ),
        );
      }
      final data = snapshot.data!;
      return VisionAssistApp(
        services: data.services,
        initialSettings: data.settings,
      );
    },
  );
}

class _BootstrapData {
  const _BootstrapData({required this.services, required this.settings});

  final AppServices services;
  final AppSettings settings;
}
