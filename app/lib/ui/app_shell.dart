import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../services/app_services.dart';
import 'app_strings.dart';
import 'enrollment_page.dart';
import 'library_page.dart';
import 'live_assist_page.dart';
import 'logs_page.dart';
import 'onboarding_page.dart';
import 'settings_page.dart';
import 'test_lab_page.dart';

class VisionAssistApp extends StatefulWidget {
  const VisionAssistApp({
    required this.services,
    required this.initialSettings,
    super.key,
  });

  final AppServices services;
  final AppSettings initialSettings;

  @override
  State<VisionAssistApp> createState() => _VisionAssistAppState();
}

class _VisionAssistAppState extends State<VisionAssistApp> {
  late AppSettings _settings = widget.initialSettings;

  Future<void> _saveSettings(AppSettings settings) async {
    final finishedOnboarding =
        !_settings.onboardingComplete && settings.onboardingComplete;
    await widget.services.gallery.saveSettings(settings);
    await widget.services.speech.configure(settings);
    if (!mounted) return;
    setState(() => _settings = settings);
    if (finishedOnboarding) {
      await widget.services.speech.speak(
        widget.services.phrases.render('system_ready', settings.languageCode),
        settings.languageCode,
      );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VisionAssist',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: _settings.highContrast
          ? const ColorScheme.highContrastLight()
          : ColorScheme.fromSeed(
              seedColor: const Color(0xff146c64),
              brightness: Brightness.light,
            ),
      useMaterial3: true,
    ),
    home: AppShell(
      services: widget.services,
      settings: _settings,
      onSettingsChanged: _saveSettings,
    ),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({
    required this.services,
    required this.settings,
    required this.onSettingsChanged,
    super.key,
  });

  final AppServices services;
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  void _openLogs() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LogsPage(
          repository: widget.services.gallery,
          languageCode: widget.settings.languageCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final strings = AppStrings(settings.languageCode);
    if (!settings.onboardingComplete) {
      return OnboardingPage(
        settings: settings,
        onSettingsChanged: widget.onSettingsChanged,
      );
    }
    final labels = [
      strings.assist,
      strings.enroll,
      strings.library,
      strings.testLab,
      strings.settings,
    ];
    final pages = [
      LiveAssistPage(services: widget.services, settings: settings),
      EnrollmentPage(
        repository: widget.services.gallery,
        speech: widget.services.speech,
        embedder: widget.services.embedder,
        languageCode: settings.languageCode,
      ),
      LibraryPage(
        repository: widget.services.gallery,
        languageCode: settings.languageCode,
      ),
      TestLabPage(services: widget.services, settings: settings),
      SettingsPage(
        repository: widget.services.gallery,
        modelLoader: widget.services.modelLoader,
        deviceBridge: widget.services.deviceBridge,
        settings: settings,
        onSettingsChanged: widget.onSettingsChanged,
        onOpenLogs: _openLogs,
      ),
    ];
    const icons = [
      Icons.visibility_outlined,
      Icons.person_add_alt_1_outlined,
      Icons.collections_bookmark_outlined,
      Icons.science_outlined,
      Icons.settings_outlined,
    ];

    return Directionality(
      textDirection: strings.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.appTitle),
          actions: [
            TextButton(
              onPressed: () => widget.onSettingsChanged(
                settings.copyWith(
                  languageCode: settings.languageCode == 'ar' ? 'en' : 'ar',
                ),
              ),
              child: Text(strings.language),
            ),
          ],
        ),
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: [
            for (var index = 0; index < labels.length; index++)
              NavigationDestination(
                icon: Icon(icons[index]),
                label: labels[index],
              ),
          ],
        ),
      ),
    );
  }
}
