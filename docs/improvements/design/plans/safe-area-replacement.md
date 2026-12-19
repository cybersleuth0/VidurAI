# Fix: The last card on each page sits under the Android navigation bar

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/safe-area-replacement
- **Needs new dependency**: none

## Why

Home, Add sources and Report each wrap their scrolling list in `SafeArea`. That shrinks the scroll area, so cards get cut off at the navigation bar line instead of sliding under it, and the end of the list has a fixed 32/40px gap that doesn't match the real bar height. The list should scroll under the bar and end with space as tall as the bar.

## Where

App: `VidurAI/` (Flutter, Android only). All paths relative to it.

```dart
// lib/core/widgets.dart (top-level helper, current)
/// List padding that keeps content <= [maxContentWidth] and centred; the scroll area stays full width.
EdgeInsets pagePadding(
  BuildContext context, {
  required double top,
  required double bottom,
}) {
  final side = math.max(
    18.0,
    (MediaQuery.sizeOf(context).width - maxContentWidth) / 2,
  );
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}
```

```dart
// lib/features/home/home_screen.dart:177 — current
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListView(
            padding: pagePadding(context, top: 16, bottom: 32),
```

```dart
// lib/features/report/report_screen.dart:21 — current
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListView(
            padding: pagePadding(context, top: 12, bottom: 40),
```

```dart
// lib/features/add_sources/add_sources_screen.dart:68 — current
      child: Scaffold(
        body: Stack(
          children: [
            GlowBackground(
              child: SafeArea(
                child: ListView(
                  padding: pagePadding(context, top: 12, bottom: 32),
```

`lib/features/splash/splash_screen.dart:99` also has a `SafeArea`, but its body is a centred non-scrolling column: out of scope.

## The fix

The article's `BottomPadding.of` logic, as a top-level function (this project avoids tiny single-use widget classes), used by `pagePadding`. Then each screen keeps `SafeArea` for the top only (`bottom: false`), so the list scrolls under the nav bar and its last item ends above it.

```dart
// target, lib/core/widgets.dart — add directly above pagePadding
/// Space for the end of a scrollable: the system nav bar height, or [minimum] if the bar is smaller/absent.
double bottomPadding(BuildContext context, {double minimum = 16}) {
  final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
  return viewPadding > minimum ? viewPadding : minimum;
}
```

```dart
// target, lib/core/widgets.dart — last line of pagePadding
  return EdgeInsets.fromLTRB(
    side,
    top,
    side,
    bottomPadding(context, minimum: bottom),
  );
```

## Steps

1. `lib/core/widgets.dart`: add the `bottomPadding` function above `pagePadding` exactly as in "The fix".
2. `lib/core/widgets.dart`: in `pagePadding`, replace `return EdgeInsets.fromLTRB(side, top, side, bottom);` with the target return above.
3. `lib/features/home/home_screen.dart:179`: change `child: SafeArea(` to `child: SafeArea(\n          bottom: false,` (i.e. add the named argument `bottom: false,` as the first argument of that `SafeArea`).
4. `lib/features/report/report_screen.dart:23`: same — add `bottom: false,` to that `SafeArea`.
5. `lib/features/add_sources/add_sources_screen.dart:72`: same — add `bottom: false,` to that `SafeArea`.
6. Run `dart format lib/core/widgets.dart lib/features/home/home_screen.dart lib/features/report/report_screen.dart lib/features/add_sources/add_sources_screen.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes (includes `test/layout_smoke_test.dart`).
- `grep -c "double bottomPadding(" lib/core/widgets.dart` → 1
- `grep -c "bottom: false" lib/features/home/home_screen.dart` → 1
- `grep -c "bottom: false" lib/features/report/report_screen.dart` → 1
- `grep -c "bottom: false" lib/features/add_sources/add_sources_screen.dart` → 1

## Don't touch

- `lib/features/splash/splash_screen.dart` (non-scrolling).
- The loading overlay `_PipelineOverlay` in add_sources (a centred card, not a page list).
- No new dependencies. No refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: pages now scroll under the Android navigation bar and the last card stops just above it, with space matching the real bar height. Open Report on a phone with 3-button navigation and scroll to the bottom to see it.
