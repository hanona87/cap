import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import 'app_strings.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({
    required this.settings,
    required this.onSettingsChanged,
    super.key,
  });

  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(settings.languageCode);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appTitle),
        actions: [
          TextButton(
            onPressed: () => onSettingsChanged(
              settings.copyWith(
                languageCode: settings.languageCode == 'ar' ? 'en' : 'ar',
              ),
            ),
            child: Text(strings.language),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              Semantics(
                header: true,
                child: Text(
                  strings.onboardingTitle,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 16),
              Text(strings.onboardingPrivacy),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(strings.cameraPermission),
                subtitle: Text(strings.cameraPermissionContext),
              ),
              ListTile(
                leading: const Icon(Icons.bluetooth_disabled),
                title: Text(strings.bluetoothFirmwareLater),
                subtitle: Text(strings.mockOnly),
              ),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(strings.safetyNotice),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => onSettingsChanged(
                  settings.copyWith(onboardingComplete: true),
                ),
                child: Text(strings.nextToLive),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
