import 'package:material_ui/material_ui.dart';

import 'controllers/chart_controller.dart';
import 'screens/studio_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const CrosslyApp());
}

/// Root Material 3 application for Crossly by Alephaz.
class CrosslyApp extends StatefulWidget {
  const CrosslyApp({super.key, this.controller});

  /// Optional chart controller override.
  final ChartController? controller;

  @override
  State<CrosslyApp> createState() => _CrosslyAppState();
}

class _CrosslyAppState extends State<CrosslyApp> {
  ThemeMode _themeMode = ThemeMode.system;

  bool _isDarkMode(BuildContext context) {
    return switch (_themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
  }

  void _toggleTheme(BuildContext context) {
    final bool currentlyDark = _isDarkMode(context);
    setState(() {
      _themeMode = currentlyDark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = _isDarkMode(context);
    return MaterialApp(
      title: 'Crossly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: _themeMode,
      home: StudioScreen(
        controller: widget.controller,
        isDarkMode: isDark,
        onToggleTheme: () => _toggleTheme(context),
      ),
    );
  }
}
