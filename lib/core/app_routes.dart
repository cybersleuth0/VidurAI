import 'package:flutter/material.dart';

import '../features/add_sources/add_sources_screen.dart';
import '../features/compare/compare_screen.dart';
import '../features/home/home_screen.dart';
import '../features/report/report_screen.dart';
import '../features/splash/splash_screen.dart';

/// All route names in one place. Screens read their data from CheckProvider,
/// so no route takes arguments.
class AppRoutes {
  static const splash =
      '/'; // must be '/': initialRoute '/x' also pushes '/' underneath
  static const home = '/home';
  static const addSources = '/add-sources';
  static const report = '/report';
  static const compare = '/compare';

  static final Map<String, WidgetBuilder> routes = {
    splash: (_) => const SplashScreen(),
    home: (_) => const HomeScreen(),
    addSources: (_) => const AddSourcesScreen(),
    report: (_) => const ReportScreen(),
    compare: (_) => const CompareScreen(),
  };
}
