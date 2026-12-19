# Fix: The report can show the word "null" or blank lines

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/never-show-null
- **Needs new dependency**: none

## Why

Report text comes from Gemini (via `ProductReport.fromJson`), and Gemini sometimes sends `null`, the literal string `"null"`, or `""` for a field. The screens only guard some cases with `?? ...` or `.isNotEmpty`, so a judge can see "null" in a fact value, or an empty bullet/line. One shared guard covering all three cases fixes it everywhere.

## Where

App: `VidurAI/`. Paths relative to it. Models: `lib/features/analysis/models/{fact,claim,issue,safety,product_report}.dart` (fields like `Fact.value` are `String?`; others are `String` built with `(j['x'] ?? '').toString()`, which turns a JSON `null` into `""` but keeps `"null"` as the text "null").

```dart
// lib/features/report/report_screen.dart:64 — product name
      Text(
        r.name,
```

```dart
// lib/features/report/report_screen.dart:120 — summary bullets
              for (final s in r.summary)
                Padding(
```

```dart
// lib/features/report/report_screen.dart:176-200 — issue card
                        Text(
                          '${_typeIcon[i.type] ?? '⚠️'} ${i.title}',
...
                        if (i.detail.isNotEmpty)
                          Text(i.detail, style: const TextStyle(fontSize: 17)),
                        if (i.citation != null && i.citation!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              '📜 ${i.citation}',
```

```dart
// lib/features/report/report_screen.dart:257 — web source chip
                  label: Text('${s['title']}'),
```

```dart
// lib/features/report/report_screen.dart:319-329 — claim row
                            Text(
                              c.text,
...
                            if (c.reason != null)
                              Text(
                                c.reason!,
```

```dart
// lib/features/report/report_screen.dart:380-392 — fact row
                        child: Text(
                          f.label,
...
                            Text(
                              '${f.value ?? '❓ ${S.notGiven}'}$flag',
```

```dart
// lib/features/report/report_screen.dart:445-453 — safety card
                Text(
                  '${s.isIssue ? '❗ ' : ''}${s.title}',
...
                if (s.detail.isNotEmpty)
                  Text(s.detail, style: const TextStyle(fontSize: 17)),
```

```dart
// lib/features/home/home_screen.dart:283 — sample card name
                                    Text(
                                      r?.name ?? n,
```

```dart
// lib/features/overlay/overlay_service.dart:123 — reasons sent to the native bubble card
        'reasons': r.issues.map((i) => i.title).take(2).toList(),
```

(Line numbers may shift by a few lines if other plans ran first; match by the quoted code.)

## The fix

The article's extension, in a new shared file, then used at every display site: `orPlaceholder()` where a value must show, `isUsable` where the widget should hide instead.

```dart
// target: new file lib/core/string_x.dart
/// Display guard for API/Gemini text: null, "null" and "" are all "no value".
extension StringX on String? {
  bool get isUsable => this != null && this!.isNotEmpty && this != 'null';

  String orPlaceholder([String placeholder = '-']) =>
      isUsable ? this! : placeholder;
}
```

Targets per site (import `'../../core/string_x.dart'` in report_screen.dart and home_screen.dart, `'../../core/string_x.dart'` in overlay_service.dart — all three files sit two folders below `lib/`):

```dart
// report name
      Text(
        r.name.orPlaceholder('This product'),
// summary
              for (final s in r.summary)
                if (s.isUsable)
                  Padding(   // unchanged body
// issue
                          '${_typeIcon[i.type] ?? '⚠️'} ${i.title.orPlaceholder()}',
                        if (i.detail.isUsable)
                          Text(i.detail, style: const TextStyle(fontSize: 17)),
                        if (i.citation.isUsable)
                          Padding(   // unchanged body, '📜 ${i.citation}' stays
// web source chip
                  label: Text((s['title']?.toString()).orPlaceholder()),
// claim
                            Text(
                              c.text.orPlaceholder(),
                            if (c.reason.isUsable)
                              Text(
                                c.reason!,
// fact
                          f.label.orPlaceholder(),
                              '${f.value.orPlaceholder('❓ ${S.notGiven}')}$flag',
// safety
                  '${s.isIssue ? '❗ ' : ''}${s.title.orPlaceholder()}',
                if (s.detail.isUsable)
// home sample card
                                      (r?.name).orPlaceholder(n),
// overlay reasons
        'reasons': r.issues
            .map((i) => i.title)
            .where((t) => t.isUsable)
            .take(2)
            .toList(),
```

## Steps

1. Create `lib/core/string_x.dart` with exactly the extension above.
2. Create `test/string_x_test.dart`:
   ```dart
   import 'package:flutter_test/flutter_test.dart';
   import 'package:vidurai/core/string_x.dart';

   void main() {
     test('isUsable / orPlaceholder cover null, "null" and empty', () {
       const String? none = null;
       expect(none.isUsable, isFalse);
       expect('null'.isUsable, isFalse);
       expect(''.isUsable, isFalse);
       expect('₹54'.isUsable, isTrue);
       expect(none.orPlaceholder(), '-');
       expect('null'.orPlaceholder('N/A'), 'N/A');
       expect(''.orPlaceholder(), '-');
       expect('₹54'.orPlaceholder(), '₹54');
     });
   }
   ```
3. `lib/features/report/report_screen.dart`: add `import '../../core/string_x.dart';` with the other `../../core/` imports, then apply every report target above (name, summary, issue title/detail/citation, web chip, claim text/reason, fact label/value, safety title/detail).
4. `lib/features/home/home_screen.dart`: add the import, change `r?.name ?? n,` to `(r?.name).orPlaceholder(n),`.
5. `lib/features/overlay/overlay_service.dart`: add the import, change the `'reasons':` line to the target.
6. `dart format lib/core/string_x.dart test/string_x_test.dart lib/features/report/report_screen.dart lib/features/home/home_screen.dart lib/features/overlay/overlay_service.dart`.

## Check it

- `flutter analyze` shows no new issues (5 pre-existing `curly_braces_in_flow_control_structures` infos in `rules_engine.dart` are expected).
- `flutter test` passes, including `test/string_x_test.dart`.
- `grep -c "orPlaceholder\|isUsable" lib/features/report/report_screen.dart` → 12 or more
- `grep -c "f.value ?? " lib/features/report/report_screen.dart` → 0
- `grep -c "orPlaceholder(n)" lib/features/home/home_screen.dart` → 1
- `grep -c "isUsable" lib/features/overlay/overlay_service.dart` → 1

## Don't touch

- The model classes and `json_helpers.dart` (guard at display, per the article).
- `rules_engine.dart`, `product_repository.dart`, `gemini_service.dart`.
- Native Kotlin bubble code.
- No new dependencies, no refactors beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer: missing or "null" values from Gemini now show "-" (or "❓ Not given" for facts) or are hidden, never the word "null" or an empty line. Open any sample report on Home to see the report screen.
