import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('app_store_screenshot');

Future<String?> resolveAppStoreScreenshotScene() async {
  final environmentScene = Platform.environment['APP_STORE_SCREENSHOT_SCENE']
      ?.trim();
  if (environmentScene != null && environmentScene.isNotEmpty) {
    return environmentScene;
  }

  try {
    final nativeScene = await _channel.invokeMethod<String>('initialScene');
    final normalized = nativeScene?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
