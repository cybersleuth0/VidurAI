import 'package:flutter/material.dart';

import 'core/app_routes.dart';
import 'core/app_strings.dart';
import 'core/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VidurApp());
}

class VidurApp extends StatelessWidget {
  const VidurApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routes: AppRoutes.routes,
      initialRoute: AppRoutes.splash,
    );
  }
}
