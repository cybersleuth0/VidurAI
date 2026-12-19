import 'package:flutter/foundation.dart';

import '../analysis/data/app_error.dart';
import '../analysis/data/gemini_service.dart' show LinkUnreadableException;
import '../analysis/data/product_repository.dart';
import '../analysis/models/product_report.dart';

enum CheckState { idle, loading, done, error }

class CheckProvider extends ChangeNotifier {
  CheckProvider({ProductRepository? repository})
    : _repo = repository ?? ProductRepository();

  final ProductRepository _repo;

  CheckState state = CheckState.idle;
  static const maxImages = 4;
  final List<Uint8List> images = [];
  bool isListing = false; // false = pack photo
  ProductReport? report;
  String? error;

  void addImage(Uint8List bytes) {
    if (images.length >= maxImages) return;
    images.add(bytes);
    // New photo replaces any old error card.
    if (state == CheckState.error) state = CheckState.idle;
    error = null;
    notifyListeners();
  }

  void removeImage(int i) {
    images.removeAt(i);
    notifyListeners();
  }

  void setListing(bool v) {
    isListing = v;
    notifyListeners();
  }

  void reset() {
    state = CheckState.idle;
    images.clear();
    report = null;
    error = null;
    notifyListeners();
  }

  /// Photo -> Gemini -> rules engine -> report.
  Future<void> runCheck() async {
    if (images.isEmpty) return;
    state = CheckState.loading;
    error = null;
    notifyListeners();
    try {
      report = images.length == 1
          ? await _repo.checkImage(
              images.first,
              sourceLabel: isListing ? 'Listing screenshot' : 'Pack photo',
              sourceType: isListing ? 'listing' : 'pack',
            )
          : await _repo.checkImages(
              List.of(images),
              labelPrefix: isListing ? 'Listing screenshot' : 'Pack photo',
              sourceType: isListing ? 'listing' : 'pack',
            );
      state = CheckState.done;
    } catch (e, st) {
      error = friendlyError(e, st);
      state = CheckState.error;
    }
    notifyListeners();
  }

  /// Shared screenshots (1-3) -> one merged report.
  Future<void> runSharedImages(List<Uint8List> shared) =>
      _runShared(() => _repo.checkImages(shared));

  /// Shared product link -> report. An unreadable page ends idle (not error) with a message for a snackbar.
  Future<void> runSharedLink(String url) =>
      _runShared(() => _repo.checkLink(url));

  Future<void> _runShared(Future<ProductReport> Function() check) async {
    // shortcut: the preview images are cleared, so Retry stays disabled; user re-shares or picks a photo.
    images.clear();
    state = CheckState.loading;
    error = null;
    notifyListeners();
    try {
      report = await check();
      state = CheckState.done;
    } catch (e, st) {
      error = friendlyError(e, st);
      state = e is LinkUnreadableException ? CheckState.idle : CheckState.error;
    }
    notifyListeners();
  }

  static const sampleNames = ['oats', 'powerbank', 'sunscreen'];
  final Map<String, ProductReport> samples = {};

  /// Evaluate all samples once so Home can show their score rings.
  Future<void> preloadSamples() async {
    if (samples.length == sampleNames.length) return;
    try {
      for (final n in sampleNames) {
        samples[n] = await _repo.loadSample(n);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('preloadSamples failed: $e');
    }
  }

  /// Demo backup: no AI, instant.
  Future<void> loadSample(String name) async {
    try {
      report = samples[name] ??= await _repo.loadSample(name);
      error = null;
      state = CheckState.done;
    } catch (e) {
      debugPrint('loadSample failed: $e');
      error = "Couldn't open this sample.";
      state = CheckState.error;
    }
    notifyListeners();
  }
}
