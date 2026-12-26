import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_strings.dart';
import 'core/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/records_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/students_screen.dart';
import 'state/app_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final provider = AppProvider();
  await provider.init();

  runApp(
    ChangeNotifierProvider.value(
      value: provider,
      child: const SmartAttendanceApp(),
    ),
  );
}

class SmartAttendanceApp extends StatelessWidget {
  const SmartAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final locale = Locale(provider.languageCode);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: provider.isArabic ? 'حضور ذكي' : 'Smart Attendance',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: provider.themeMode,
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _selectedIndex = 0;
  int _scanTabInitialMode = 0; // 0 = live camera, 1 = video scan

  void _openScan({int mode = 0}) {
    setState(() {
      _scanTabInitialMode = mode;
      _selectedIndex = 1;
    });
  }

  void _openTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    final pages = [
      HomeScreen(
        onStartCamera: () => _openScan(mode: 0),
        onStartVideo: () => _openScan(mode: 1),
        onOpenStudents: () => _openTab(2),
        onOpenRecords: () => _openTab(3),
        onOpenSettings: _openSettings,
      ),
      ScanScreen(
        key: ValueKey('scan_$_scanTabInitialMode'),
        initialMode: _scanTabInitialMode,
        isVisible: _selectedIndex == 1,
      ),
      StudentsScreen(onOpenSettings: _openSettings),
      RecordsScreen(onOpenSettings: _openSettings),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outline,
              width: 0.8,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: s.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.face_retouching_natural_outlined),
              selectedIcon: const Icon(Icons.face_retouching_natural),
              label: s.navScan,
            ),
            NavigationDestination(
              icon: const Icon(Icons.groups_outlined),
              selectedIcon: const Icon(Icons.groups_rounded),
              label: s.navStudents,
            ),
            NavigationDestination(
              icon: const Icon(Icons.assignment_outlined),
              selectedIcon: const Icon(Icons.assignment_rounded),
              label: s.navRecords,
            ),
          ],
        ),
      ),
    );
  }
}
