import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/providers/core_providers.dart';
import '../core/services/settings/settings_service.dart';
import '../features/backup/presentation/app_lock_gate.dart';
import 'router.dart';

/// Root Life OS application widget backed by Drift SQLite, Riverpod 3.5,
/// GoRouter 18, and the locked Phase 3 Liquid Glass Light & Dark design system.
class LifeOsApp extends ConsumerWidget {
  const LifeOsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Trigger offline 6-month Trash auto-purge quietly once per session.
    ref.watch(startupMaintenanceProvider);

    final settings =
        ref.watch(settingsStreamProvider).asData?.value ?? const LifeOsSettings();
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Life OS',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: LifeOsTheme.light(
        reduceTransparency: settings.reduceTransparency,
      ),
      darkTheme: LifeOsTheme.dark(
        reduceTransparency: settings.reduceTransparency,
      ),
      builder: (context, child) => AppLockGate(
        child: child ?? const SizedBox.shrink(),
      ),
      routerConfig: router,
    );
  }
}
