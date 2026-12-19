# Fix: The logo pops in a frame late on Home

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/precache-icons
- **Needs new dependency**: none

## Why

The app logo is an asset image. Flutter decodes it only when a widget first asks, so it paints a frame or two late. Precaching it during the splash makes it ready the moment Home appears.

## Where

App: `VidurAI/`. Paths relative to it.

```dart
// lib/core/widgets.dart:135-145 — AppLogo, current
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        'assets/icon/icon.png',
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      ),
    ),
  );
```

Used as `AppLogo(size: 40)` on Home (`lib/features/home/home_screen.dart`) and `AppLogo(size: 88)` on Splash (`lib/features/splash/splash_screen.dart`). It is the only asset image in the app (no SVGs, no `flutter_svg`).

Important: because `Image.asset` passes `cacheWidth`, Flutter caches it under a `ResizeImage(AssetImage(...), width: cacheWidth)` key. Precaching a plain `AssetImage` would cache a different key and not help. Precache the same `ResizeImage` keys.

```dart
// lib/features/splash/splash_screen.dart:41-48 — current
  Future<void> _start() async {
    if (_failed) setState(() => _failed = false);
    try {
      await Future.wait([
        _initFirebase(),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
```

## The fix

The article's `precacheImage` during the splash, adapted to the resized cache key. `precacheImage` needs `MediaQuery` from `context`, which isn't safe inside `initState`, so wait for the first frame before calling it. `precacheImage` reports failures instead of throwing, so it can't fail startup.

```dart
// target, lib/features/splash/splash_screen.dart — inside _start's Future.wait list
      await Future.wait([
        _initFirebase(),
        _precacheLogo(),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
```

```dart
// target, lib/features/splash/splash_screen.dart — new method after _initFirebase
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
```

## Steps

1. `lib/features/splash/splash_screen.dart`: add `_precacheLogo(),` to the `Future.wait([...])` list in `_start`, as in the target (keep any other entries already in the list).
2. Same file: add the `_precacheLogo` method after `_initFirebase` (or after `_preloadFonts` if that method exists) exactly as in the target.
3. `dart format lib/features/splash/splash_screen.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes (`test/layout_smoke_test.dart` renders SplashScreen).
- `grep -c "precacheImage(" lib/features/splash/splash_screen.dart` → 1
- `grep -c "_precacheLogo()" lib/features/splash/splash_screen.dart` → 1

## Don't touch

- `AppLogo` in `lib/core/widgets.dart` (keep its `cacheWidth`; the precache matches it).
- Firebase / App Check init code.
- No new dependencies, no refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (an extra `_preloadFonts()` entry in the `Future.wait` list from another plan is fine).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: the logo is now decoded during the splash, so it's already there when Home opens instead of appearing a frame late. Cold-start the app and watch the Home header.
