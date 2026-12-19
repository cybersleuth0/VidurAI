import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:vidurai/core/app_routes.dart';
import 'package:vidurai/core/app_theme.dart';
import 'package:vidurai/features/add_sources/add_sources_screen.dart';
import 'package:vidurai/features/add_sources/check_provider.dart';
import 'package:vidurai/features/home/home_screen.dart';
import 'package:vidurai/features/report/report_screen.dart';
import 'package:vidurai/features/splash/splash_screen.dart';

class _LoadingProvider extends CheckProvider {
  void forceLoading() {
    state = CheckState.loading;
    notifyListeners();
  }
}

// 1x1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

const _surfaces = <String, (Size, double)>{
  'phone 320x568': (Size(320, 568), 1.0),
  'phone 360x800 text1.5': (Size(360, 800), 1.5),
  'tablet portrait 800x1280': (Size(800, 1280), 1.0),
  'tablet landscape 1280x800': (Size(1280, 800), 1.0),
  'phone landscape 800x360': (Size(800, 360), 1.0),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    // Default test font (Ahem) is 1em wide per glyph and gives fake overflows; use the SDK's Roboto (close to Noto Sans widths).
    final dir =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final f in ['Regular', 'Medium', 'Bold']) {
      final file = File('$dir/Roboto-$f.ttf');
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      const MethodChannel('receive_sharing_intent/messages'),
      (_) async => null,
    );
    m.setMockStreamHandler(
      const EventChannel('receive_sharing_intent/events-media'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  });

  Future<void> run(
    WidgetTester t,
    Size size,
    double scale,
    CheckProvider p,
    Widget screen, {
    Future<void> Function()? before,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    if (before != null) await t.runAsync(before);
    await t.pumpWidget(
      ChangeNotifierProvider<CheckProvider>.value(
        value: p,
        child: MaterialApp(
          theme: buildAppTheme().copyWith(
            textTheme: buildAppTheme().textTheme.apply(
              fontFamily: 'Roboto',
              fontFamilyFallback: const [],
            ),
          ),
          routes: {...AppRoutes.routes}..remove('/'),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
    }
    // Scroll to the bottom so lazily built content is laid out too.
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await t.drag(scrollables.first, const Offset(0, -3000));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
    }
    // Dispose screens (cancels timers/tickers) and flush pending delays.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  for (final e in _surfaces.entries) {
    final (size, scale) = e.value;
    group(e.key, () {
      for (final s in CheckProvider.sampleNames) {
        testWidgets('report $s', (t) async {
          final p = CheckProvider();
          await run(
            t,
            size,
            scale,
            p,
            const ReportScreen(),
            before: () => p.loadSample(s),
          );
        });
      }
      testWidgets('add sources idle', (t) async {
        await run(t, size, scale, CheckProvider(), const AddSourcesScreen());
      });
      testWidgets('add sources with images', (t) async {
        final p = CheckProvider()
          ..addImage(Uint8List.fromList(_png))
          ..addImage(Uint8List.fromList(_png));
        await run(t, size, scale, p, const AddSourcesScreen());
      });
      testWidgets('add sources loading', (t) async {
        final p = _LoadingProvider()
          ..addImage(Uint8List.fromList(_png))
          ..forceLoading();
        await run(t, size, scale, p, const AddSourcesScreen());
      });
      testWidgets('home', (t) async {
        await run(t, size, scale, CheckProvider(), const HomeScreen());
      });
      testWidgets('splash', (t) async {
        await run(t, size, scale, CheckProvider(), const SplashScreen());
      });
    });
  }
}
