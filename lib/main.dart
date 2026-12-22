import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/life_os_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      // Disable Riverpod 3's default 10x auto-retry globally so local offline
      // errors surface predictably; cloud sync retries are managed explicitly.
      retry: (retryCount, error) => null,
      child: const LifeOsApp(),
    ),
  );
}
