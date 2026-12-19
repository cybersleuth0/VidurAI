# Fix: Horizontal lists are cut off 18px before the screen edge

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/horizontal-list-padding
- **Needs new dependency**: none

## Why

Home's "Try a sample" cards and the trust-chip ticker, and Add sources' photo-thumbnail strip, live inside a page `ListView` that has horizontal padding, so they get clipped at that padding line instead of sliding to the screen edge. The rule: horizontal lists reach the edges and carry their own padding; the page list has no horizontal padding and every other child gets its own.

## Where

App: `VidurAI/` (Flutter, Android only). Paths relative to it.

`pagePadding(context, top:, bottom:)` in `lib/core/widgets.dart` returns `EdgeInsets` whose `left`/`right` is the page side margin (18px on phones, larger on tablets to cap content at 600px). Its `.left` value is the side margin to reuse below.

```dart
// lib/features/home/home_screen.dart:177-238 — current (page list and its children, up to the samples list)
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListView(
            padding: pagePadding(context, top: 16, bottom: 32),
            children: [
              Row(
                children: [
                  const AppLogo(size: 40),
                  ...
                ],
              ),
              const SizedBox(height: 14),
              _RotatingHeadline( ... ),
              const SizedBox(height: 10),
              Text(S.sub, ...),
              const SizedBox(height: 16),
              BigButton( ... label: S.checkOne, ... ),
              const SizedBox(height: 10),
              BigButton( ... label: S.bubble, ... ),
              const SizedBox(height: 14),
              const _ChipTicker(),
              const SizedBox(height: 6),
              SectionTitle(S.how),
              const _HowTimeline(),
              SectionTitle(S.trySample),
              SizedBox(
                height: 190,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...CheckProvider.sampleNames.map((n) {
```

(`...` above stands for code that stays exactly as it is in the file; do not change it.) The samples `SizedBox(height: 190, ...)` is the LAST child of the page list.

`_ChipTicker` (same file) builds `SizedBox(height: 44, child: ListView.builder(controller: _scroll, scrollDirection: Axis.horizontal, physics: const NeverScrollableScrollPhysics(), itemBuilder: ...))` — it auto-scrolls forever; it just needs to span the full width.

```dart
// lib/features/add_sources/add_sources_screen.dart:72-74 — current
              child: SafeArea(
                child: ListView(
                  padding: pagePadding(context, top: 12, bottom: 32),
                  children: [
```

Its children, in order: `Align(back button)`, `SizedBox(12)`, title `Text(S.addTitle)`, `SizedBox(16)`, `BigButton(takePhoto)`, `SizedBox(10)`, `BigButton(gallery)`, `SizedBox(16)`, `SizedBox(8)`, `Text(S.multiTip)`, `SizedBox(16)`, then:

```dart
// lib/features/add_sources/add_sources_screen.dart:118-140 — current
                    if (p.images.isNotEmpty) ...[
                      Container(
                        height: 220,
                        ...                       // big preview with ScanLine
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 72,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final (i, b) in p.images.indexed)
```

then, after the `...[ ]` spread closes: `const SizedBox(height: 16)`, `AppCard(tip)`, `if (p.state == CheckState.error) ...[ ... ]`, and any remaining children up to the end of the page list.

## The fix

Page list: keep top/bottom padding, drop left/right. Wrap the non-horizontal children in `Padding(horizontal: side)` + `Column(crossAxisAlignment: CrossAxisAlignment.stretch)` (stretch reproduces how `ListView` sizes its children). Horizontal lists stay direct children of the page list and get `padding: EdgeInsets.symmetric(horizontal: side)` on their own `ListView`.

Home target:

```dart
    final pad = pagePadding(context, top: 16, bottom: 32);
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListView(
            // Horizontal lists reach the screen edges; everything else carries the side margin.
            padding: pad.copyWith(left: 0, right: 0),
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad.left),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // the children from `Row(` (logo row) through the
                    // `const SizedBox(height: 14),` right before `const _ChipTicker(),`
                    // — moved here unchanged
                  ],
                ),
              ),
              const _ChipTicker(),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad.left),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    SectionTitle(S.how),
                    const _HowTimeline(),
                    SectionTitle(S.trySample),
                  ],
                ),
              ),
              SizedBox(
                height: 190,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: pad.left),
                  children: [
                    // unchanged sample cards
```

Add sources target:

```dart
    final pad = pagePadding(context, top: 12, bottom: 32);
    ...
              child: SafeArea(
                child: ListView(
                  // Thumbnail strip reaches the screen edges; everything else carries the side margin.
                  padding: pad.copyWith(left: 0, right: 0),
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad.left),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // children from `Align(` (back button) through the
                          // `const SizedBox(height: 16),` right before `if (p.images.isNotEmpty) ...[`
                          // — moved here unchanged
                        ],
                      ),
                    ),
                    if (p.images.isNotEmpty) ...[
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: pad.left),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // the `Container(height: 220, ...)` preview and the
                            // `const SizedBox(height: 10),` after it — unchanged
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 72,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: pad.left),
                          children: [
                            // unchanged thumbnails + add tile
                          ],
                        ),
                      ),
                    ],
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad.left),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // every child after the images spread, from
                          // `const SizedBox(height: 16),` + `AppCard(` (tip) to the
                          // end of the page list — moved here unchanged, including
                          // the `if (...) ...[ ]` blocks (Column supports them)
                        ],
                      ),
                    ),
                  ],
                ),
              ),
```

`final pad = ...` goes as the first statement of each `build` method body that contains the page list (Home: in `_HomeScreenState.build`, next to `final text = ...`; Add sources: in `_AddSourcesScreenState.build`, next to `final text = ...`).

## Steps

1. `lib/features/home/home_screen.dart`: add `final pad = pagePadding(context, top: 16, bottom: 32);` in `build` next to `final samples = ...`.
2. Same file: replace the page `ListView`'s `padding: pagePadding(context, top: 16, bottom: 32),` with `padding: pad.copyWith(left: 0, right: 0),` and the one-line comment shown above it.
3. Same file: restructure the page list children exactly as the Home target: first `Padding`+`Column(stretch)` holding the logo `Row` through the `SizedBox(height: 14)`; then `const _ChipTicker(),`; then a `Padding`+`Column(stretch)` with `SizedBox(height: 6)`, `SectionTitle(S.how)`, `const _HowTimeline()`, `SectionTitle(S.trySample)`; then the samples `SizedBox(height: 190, ...)` with `padding: EdgeInsets.symmetric(horizontal: pad.left),` added to its horizontal `ListView`. Move widget code verbatim; do not edit it.
4. `lib/features/add_sources/add_sources_screen.dart`: add `final pad = pagePadding(context, top: 12, bottom: 32);` in `build` next to `final text = ...`.
5. Same file: replace the page `ListView`'s padding with `pad.copyWith(left: 0, right: 0)` + comment, and restructure its children exactly as the Add sources target. Add `padding: EdgeInsets.symmetric(horizontal: pad.left),` to the thumbnail `ListView`.
6. `dart format lib/features/home/home_screen.dart lib/features/add_sources/add_sources_screen.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes (includes `test/layout_smoke_test.dart`, which renders Home and Add sources at 5 screen sizes).
- `grep -c "pad.copyWith(left: 0, right: 0)" lib/features/home/home_screen.dart` → 1
- `grep -c "pad.copyWith(left: 0, right: 0)" lib/features/add_sources/add_sources_screen.dart` → 1
- `grep -c "EdgeInsets.symmetric(horizontal: pad.left)" lib/features/home/home_screen.dart` → 3
- `grep -c "EdgeInsets.symmetric(horizontal: pad.left)" lib/features/add_sources/add_sources_screen.dart` → 4

## Don't touch

- `lib/features/report/report_screen.dart` (no horizontal lists in its page list).
- `_ChipTicker`'s internals, `_HowTimeline`, the sample card and thumbnail widget code (only moved/padded, never edited).
- `SafeArea` arguments (another plan may change `bottom:`; leave whatever is there).
- No new dependencies, no new widget classes, no refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (a `bottom: false,` inside `SafeArea(` or a `bottomPadding` call is fine — another plan adds those).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: the "Try a sample" cards, the trust-chip ticker and the photo thumbnails now slide all the way to the screen edges, while everything else keeps its margin. Open Home and swipe the sample cards to see it.
