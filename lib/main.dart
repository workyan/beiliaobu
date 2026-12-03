import 'package:flutter/widgets.dart';

import 'app_store_screenshot.dart';
import 'src/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scene = await resolveAppStoreScreenshotScene();
  final initialTab = switch (scene) {
    'materials' => 1,
    'stock' => 2,
    'waste' => 3,
    'restock' => 4,
    'analytics' => 5,
    _ => 0,
  };
  runApp(PrepLedgerApp(initialTabIndex: initialTab));
}
