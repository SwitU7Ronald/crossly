import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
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

class _CrosslyAppState extends State<CrosslyApp> {
  late StudioDependencies _dependencies;
  late bool _ownsDependencies;

  @override
  void initState() {
    super.initState();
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
    }
  }

  @override
  void dispose() {
    if (_ownsDependencies) {
      _dependencies.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _dependencies.themeRepository,
      builder: (BuildContext context, _) {
        final bool isDark = _dependencies.themeRepository.isDarkMode(context);
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: _dependencies.themeRepository.themeMode,
          home: StudioPage(
            chartRepository: _dependencies.chartRepository,
            paletteRepository: _dependencies.paletteRepository,
            patternRepository: _dependencies.patternRepository,
            exportRepository: _dependencies.exportRepository,
            fileRepository: _dependencies.fileRepository,
            storageRepository: _dependencies.storageRepository,
            isDarkMode: isDark,
            onToggleTheme: () =>
                _dependencies.themeRepository.toggleTheme(context),
          ),
        );
      },
    );
  }
}
