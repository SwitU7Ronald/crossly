import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/repositories/theme_repository.dart';
import '../core/theme/app_theme.dart';
import '../features/studio/pages/studio_page.dart';
import 'studio_dependencies.dart';

/// Root Material 3 application for Crossly.
class CrosslyApp extends StatefulWidget {
  const CrosslyApp({super.key, this.dependencies});

  /// Optional dependency container override.
  final StudioDependencies? dependencies;

  @override
  State<CrosslyApp> createState() => _CrosslyAppState();
}

class _CrosslyAppState extends State<CrosslyApp> with WidgetsBindingObserver {
  late StudioDependencies _dependencies;
  late bool _ownsDependencies;
  bool? _lastSyncedDark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsDependencies = widget.dependencies == null;
    _dependencies = widget.dependencies ?? StudioDependencies();
  }

  @override
  void didUpdateWidget(covariant CrosslyApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dependencies != oldWidget.dependencies) {
      if (_ownsDependencies) {
        _dependencies.dispose();
      }
      _ownsDependencies = widget.dependencies == null;
      _dependencies = widget.dependencies ?? StudioDependencies();
      _lastSyncedDark = null;
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (_dependencies.themeRepository.themeMode == ThemeMode.system &&
        mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsDependencies) {
      _dependencies.dispose();
    }
    super.dispose();
  }

  void _scheduleBrowserThemeSync(bool isDark) {
    if (_lastSyncedDark == isDark) {
      return;
    }
    _lastSyncedDark = isDark;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ThemeRepository.syncBrowserTheme(isDark: isDark);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _dependencies.themeRepository,
      builder: (BuildContext context, _) {
        final bool isDark = _dependencies.themeRepository.isDarkMode(context);
        _scheduleBrowserThemeSync(isDark);
        Widget buildStudioPage(BuildContext routeContext) {
          return StudioPage(
            chartRepository: _dependencies.chartRepository,
            paletteRepository: _dependencies.paletteRepository,
            patternRepository: _dependencies.patternRepository,
            exportRepository: _dependencies.exportRepository,
            fileRepository: _dependencies.fileRepository,
            storageRepository: _dependencies.storageRepository,
            isDarkMode: isDark,
            onToggleTheme: () =>
                _dependencies.themeRepository.toggleTheme(routeContext),
          );
        }

        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: _dependencies.themeRepository.themeMode,
          home: Builder(builder: buildStudioPage),
          onUnknownRoute: (RouteSettings settings) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: buildStudioPage,
            );
          },
        );
      },
    );
  }
}
