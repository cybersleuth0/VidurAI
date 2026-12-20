import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/app_strings.dart';
import 'gemini_service.dart' show LinkUnreadableException;
import '../features/analysis/data/text_check_service.dart' show NoLabelTextException;

/// Any error -> one short user-safe message. The raw error is only logged, never returned.
String friendlyError(Object e, [StackTrace? st]) {
  debugPrint('app error: $e${st == null ? '' : '\n$st'}');
  if (e is NoLabelTextException) return S.noLabelText;
  if (e is LinkUnreadableException) return S.linkUnreadable;
  if (e is TimeoutException) return S.errTimeout;
  if (e is SocketException) return S.errOffline;
  if (e is FormatException) return S.errUnclear;
  // shortcut: firebase_ai/firebase_core/http errors are classified by text, not type; add typed cases if wording drifts.
  final m = e.toString().toLowerCase();
  bool has(List<String> k) => k.any(m.contains);
  if (has(['app check', 'app-check', 'appcheck', 'permission', '403'])) {
    return S.errNotSetUp;
  }
  if (has(['quota', '429', 'resource_exhausted', 'resource-exhausted'])) {
    return S.errQuota;
  }
  if (has(['socketexception', 'clientexception', 'host lookup', 'network'])) {
    return S.errOffline;
  }
  if (has(['timeout', 'timed out'])) return S.errTimeout;
  return S.errGeneric;
}
