# Fix: Text flashes in the default font before switching on first launch

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/google-fonts-glitch
- **Needs new dependency**: none (`google_fonts` is already in pubspec)

## Why

The app's whole text theme is Noto Sans from `google_fonts`, and Home's headline is Inter. The package downloads fonts on first use, so on a fresh install (or slow venue Wi-Fi) text appears in the default font and then swaps. Preloading the exact weights during the splash makes text right from the first frame.

## Where

App: `VidurAI/`. Paths relative to it.

```dart
// lib/core/app_theme.dart:43 — current
  final text = GoogleFonts.notoSansTextTheme().apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
    fontFamilyFallback: [GoogleFonts.notoSansDevanagari().fontFamily!],
  );
```

```dart
// lib/features/home/home_screen.dart:197 — current
              _RotatingHeadline(
                // Inter extrabold, tight tracking: matches the reference hero.
                style: GoogleFonts.inter(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
```

Weights used in the app: Material 3 text theme defaults w400 and w500, plus explicit `FontWeight.w600`, `w700`, `w800` throughout `lib/`. Inter is only used at w800.

```dart
// lib/features/splash/splash_screen.dart:41-55 — current
  Future<void> _start() async {
    if (_failed) setState(() => _failed = false);
    try {
      await Future.wait([
        _initFirebase(),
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
```

## The fix

The article's `GoogleFonts.pendingFonts` preload, run in parallel with the existing splash work. Fonts Home needs immediately are awaited (Noto Sans w400/w500/w600/w700/w800 and Inter w800); Devanagari loads in the background. A font failure (offline first launch) must never block or fail startup: cap it with a timeout and swallow errors (the text then just uses the fallback, same as today).

```dart
// target, lib/features/splash/splash_screen.dart — inside _start's Future.wait list
      await Future.wait([
        _initFirebase(),
        _preloadFonts(),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
```

```dart
// target, lib/features/splash/splash_screen.dart — new method after _initFirebase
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
```

Add `import 'package:google_fonts/google_fonts.dart';` to splash_screen.dart's imports (alphabetical, after `package:flutter/material.dart`).

## Steps

1. `lib/features/splash/splash_screen.dart`: add the `google_fonts` import.
2. Same file: add `_preloadFonts()` to the `Future.wait([...])` list in `_start` exactly as in the target.
3. Same file: add the `_preloadFonts` method right after `_initFirebase` exactly as in the target.
4. `dart format lib/features/splash/splash_screen.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes (`test/layout_smoke_test.dart` renders SplashScreen).
- `grep -c "pendingFonts" lib/features/splash/splash_screen.dart` → 2
- `grep -c "_preloadFonts()" lib/features/splash/splash_screen.dart` → 1

## Don't touch

- `lib/core/app_theme.dart` and the Inter style in home_screen.dart (fonts stay the same; only preloaded).
- Firebase / App Check init code.
- No new dependencies, no bundled font assets, no refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (an added precache call in `_start`'s list from another plan is fine).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: on first launch the splash now waits for the app's fonts (up to 3 s), so Home opens in the right typography with no font swap. Clear app data and open the app to see it.
