import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import 'app_theme.dart';
import 'widgets.dart';

/// App theme for widget previews (`flutter widget-preview start`); UI only, no API calls.
PreviewThemeData appPreviewTheme() =>
    PreviewThemeData(materialLight: buildAppTheme());

/// `@Preview` with the app theme and VidurAI group pre-set.
final class AppPreview extends Preview {
  const AppPreview({super.name, super.size})
    : super(group: 'VidurAI', theme: appPreviewTheme);
}

@AppPreview(name: 'App logo 40 / 88')
Widget appLogoPreview() => const Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 16,
  children: [AppLogo(size: 40), AppLogo(size: 88)],
);
