import 'package:material_ui/material_ui.dart';

import '../services/app_services.dart';
import 'app_strings.dart';
import 'enrollment_page.dart';
import 'library_page.dart';
import 'live_assist_page.dart';
import 'test_lab_page.dart';

class VisionAssistApp extends StatelessWidget {
  const VisionAssistApp({required this.services, super.key});

  final AppServices services;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'VisionAssist',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff146c64),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
        ),
        home: AppShell(services: services),
      );
}

class AppShell extends StatefulWidget {
  const AppShell({required this.services, super.key});

  final AppServices services;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  String _languageCode = 'en';

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(_languageCode);
    final pages = [
      LiveAssistPage(
        services: widget.services,
        languageCode: _languageCode,
      ),
      EnrollmentPage(
        repository: widget.services.gallery,
        languageCode: _languageCode,
      ),
      LibraryPage(
        repository: widget.services.gallery,
        languageCode: _languageCode,
      ),
      TestLabPage(
        services: widget.services,
        languageCode: _languageCode,
      ),
    ];
    final labels = [
      strings.assist,
      strings.enroll,
      strings.library,
      strings.testLab,
    ];
    final icons = [
      Icons.visibility_outlined,
      Icons.person_add_alt_1_outlined,
      Icons.collections_bookmark_outlined,
      Icons.science_outlined,
    ];

    return Directionality(
      textDirection: strings.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.appTitle),
          actions: [
            TextButton(
              onPressed: () => setState(
                () => _languageCode = strings.isArabic ? 'en' : 'ar',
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
