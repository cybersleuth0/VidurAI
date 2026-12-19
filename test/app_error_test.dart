import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/core/app_strings.dart';
import 'package:vidurai/features/analysis/data/app_error.dart';
import 'package:vidurai/features/analysis/data/text_check_service.dart';

void main() {
  test('maps errors to friendly text and never leaks raw text', () {
    expect(friendlyError(TimeoutException('x')), S.errTimeout);
    expect(friendlyError(const SocketException('boom raw')), S.errOffline);
    expect(friendlyError(const FormatException('boom raw')), S.errUnclear);
    expect(friendlyError(const NoLabelTextException()), S.noLabelText);
    expect(
      friendlyError(Exception('403 App Check token invalid')),
      S.errNotSetUp,
    );
    expect(friendlyError(Exception('429 quota exceeded')), S.errQuota);
    final raw = friendlyError(Exception('boom raw'));
    expect(raw, S.errGeneric);
    expect(raw.contains('boom raw'), false);
  });
}
