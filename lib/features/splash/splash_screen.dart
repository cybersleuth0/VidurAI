import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_routes.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import '../../firebase_options.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOut,
  );
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_failed) setState(() => _failed = false);
    try {
      await Future.wait([
        _initFirebase(),
        _preloadFonts(),
        _precacheLogo(),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
    } catch (e) {
      debugPrint('Startup failed: $e');
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.home);
  }

  Future<void> _initFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // shortcut: debug provider only (sideloaded demo APK; Play Integrity needs the Play Store).
    // Token comes from --dart-define=APPCHECK_DEBUG_TOKEN=... at build time, never from Git;
    // without it each install makes its own token that must be registered in the console.
    const token = String.fromEnvironment('APPCHECK_DEBUG_TOKEN');
    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(
        debugToken: token.isEmpty ? null : token,
      ),
    );
  }

  /// Preload the exact weights Home uses so text never swaps fonts on first launch.
  /// Never fails startup: offline, it gives up after 3 s and text uses the fallback.
  Future<void> _preloadFonts() async {
    try {
      await GoogleFonts.pendingFonts([
        for (final w in const [
          FontWeight.w400,
          FontWeight.w500,
          FontWeight.w600,
          FontWeight.w700,
          FontWeight.w800,
        ])
          GoogleFonts.notoSans(fontWeight: w),
        GoogleFonts.inter(fontWeight: FontWeight.w800),
      ]).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Font preload skipped: $e');
    }
    // Hindi/Marathi fallback isn't on the first screen: load in the background.
    GoogleFonts.pendingFonts([GoogleFonts.notoSansDevanagari()]).ignore();
  }

  /// Decode the logo at the exact sizes AppLogo draws (Home 40, Splash 88) so it never pops in.
  Future<void> _precacheLogo() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    await Future.wait([
      for (final size in const [40.0, 88.0])
        precacheImage(
          ResizeImage(
            const AssetImage('assets/icon/icon.png'),
            width: (size * dpr).round(),
          ),
          context,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: -40,
            right: -40,
            height: 340,
            child: Opacity(
              opacity: 0.6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.4, -0.4),
                    radius:
                        0.6, // must fade to bg before the box edge, else a hard line shows
                    colors: [
                      AppColors.glowStart,
                      AppColors.glowEnd,
                      AppColors.bg.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.45, 1],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: Tween(begin: 0.85, end: 1.0).animate(_fade),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppLogo(size: 88),
                        const SizedBox(height: 24),
                        Text(
                          AppStrings.appName,
                          style: text.headlineLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppStrings.tagline,
                          textAlign: TextAlign.center,
                          style: text.titleMedium?.copyWith(
                            color: AppColors.muted,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 40),
                        if (_failed) ...[
                          Text(
                            AppStrings.startupError,
                            textAlign: TextAlign.center,
                            style: text.bodyLarge?.copyWith(fontSize: 18),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _start,
                            icon: const Icon(Icons.refresh),
                            label: const Text(AppStrings.retry),
                          ),
                        ] else
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.aiStart,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
