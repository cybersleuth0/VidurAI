import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_routes.dart';
import 'core/app_strings.dart';
import 'core/app_theme.dart';
import 'features/add_sources/check_provider.dart';
import 'features/overlay/overlay_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Safety net: log only, the user never sees raw errors.
  FlutterError.onError = (d) =>
      debugPrint('FlutterError: ${d.exceptionAsString()}\n${d.stack}');
  PlatformDispatcher.instance.onError = (e, st) {
    debugPrint('Uncaught: $e\n$st');
    return true;
  };
  if (!kDebugMode) {
    ErrorWidget.builder = (_) => const Center(
      child: Text(
        S.errScreen,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      ),
    );
  }
  OverlayService.init();
  runApp(
    ChangeNotifierProvider(
      create: (_) => CheckProvider(),
      child: const VidurApp(),
    ),
  );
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
