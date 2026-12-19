# Fix: Horizontal lists don't look scrollable

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/shader-mask
- **Needs new dependency**: none

## Why

Home's "Try a sample" cards and Add sources' photo strip can fit the screen exactly, so nothing hints that they scroll. The trust-chip ticker's chips pop in and out at hard edges. A soft fade on the edge signals "there's more" — `ShaderMask` does it with no package.

## Where

App: `VidurAI/`. Paths relative to it.

```dart
// lib/features/home/home_screen.dart — "Try a sample" list, current (last child of the page ListView)
              SizedBox(
                height: 190,
                child: ListView(
                  scrollDirection: Axis.horizontal,
```

```dart
// lib/features/add_sources/add_sources_screen.dart — thumbnail strip, current
                      SizedBox(
                        height: 72,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
```

```dart
// lib/features/home/home_screen.dart — inside _ChipTickerState.build, current
  @override
  Widget build(BuildContext context) => Semantics(
    label: _texts.join(', '),
    child: ExcludeSemantics(
      child: SizedBox(
        height: 44,
        child: ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
```

(Another plan may have added a `padding:` line inside these `ListView(`s; that's expected.)

## The fix

The article's `ShaderMask` with the gradient direction swapped for horizontal lists (`begin: Alignment.centerLeft, end: Alignment.centerRight`), `blendMode: BlendMode.dstIn`, stops `[0.0, 0.12, 0.88, 1.0]` style. User-scrolled lists fade the END edge only (the start is where the user already is); the auto-scrolling ticker fades both edges. The project avoids tiny single-use widget classes, so write the mask inline at each site (`Alignment`/`BlendMode` spelled out; the codebase does not use dot-shorthands).

End-only fade (samples list, thumbnail strip) — wrap the existing `ListView(` (the `child:` of the `SizedBox`):

```dart
              SizedBox(
                height: 190,
                // Fade the end edge so users can tell the row scrolls.
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white,
                      Colors.white,
                      Colors.white,
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.0, 0.88, 1.0],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    // ... unchanged
                  ),
                ),
              ),
```

Both-edges fade (ticker) — wrap the `SizedBox(height: 44, ...)`:

```dart
    child: ExcludeSemantics(
      // Soft edges so chips glide in and out instead of popping at the border.
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SizedBox(
          height: 44,
          child: ListView.builder(
            // ... unchanged
          ),
        ),
      ),
    ),
```

## Steps

1. `lib/features/home/home_screen.dart`: wrap the "Try a sample" `ListView(` (child of `SizedBox(height: 190`) in the end-only `ShaderMask` exactly as above, with the one-line comment.
2. `lib/features/add_sources/add_sources_screen.dart`: wrap the thumbnail `ListView(` (child of `SizedBox(height: 72`) in the same end-only `ShaderMask` (same code, same comment).
3. `lib/features/home/home_screen.dart`, `_ChipTickerState.build`: wrap the `SizedBox(height: 44, ...)` in the both-edges `ShaderMask` exactly as above, with the comment.
4. `dart format lib/features/home/home_screen.dart lib/features/add_sources/add_sources_screen.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes.
- `grep -c "ShaderMask(" lib/features/home/home_screen.dart` → 2
- `grep -c "ShaderMask(" lib/features/add_sources/add_sources_screen.dart` → 1
- `grep -c "BlendMode.dstIn" lib/features/home/home_screen.dart` → 2

## Don't touch

- Vertical lists (page `ListView`s) — out of scope.
- The `PREVIEWS` section at the bottom of each file.
- No new dependencies, no new widget classes, no refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (an added `padding:` line inside the `ListView(` is fine).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: the sample cards and photo strip now fade out at their right edge so they clearly scroll, and the trust chips glide in and out softly. Open Home to see both.
