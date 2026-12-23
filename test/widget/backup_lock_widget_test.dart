import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/life_os_app.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/design_system/design_system.dart';
import 'package:life_os/core/providers/core_providers.dart';
import 'package:life_os/core/services/backup/backup_export_service.dart';
import 'package:life_os/core/services/security/backup_crypto_engine.dart';
import 'package:life_os/features/backup/backup_providers.dart';
import 'package:life_os/features/creator/creator_providers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'End-to-end Phase 8 UI flow: Backup & Sync screen creates dual-password encrypted backup and App Lock engages & unlocks cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tempDir = Directory.systemTemp.createTempSync('life_os_ui_p8_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final db = AppDatabase(executor: NativeDatabase.memory());
    final fastCrypto = BackupCryptoEngine(kdfParams: KdfParams.fastTest);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          backupCryptoEngineProvider.overrideWithValue(fastCrypto),
          backupExportServiceProvider.overrideWith((ref) {
            return BackupExportService(
              ref.watch(appDatabaseProvider),
              fastCrypto,
              ref.watch(attachmentServiceProvider),
              ref.watch(activityLogServiceProvider),
              backupDirectoryProvider: () async => tempDir,
            );
          }),
        ],
        child: const LifeOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Settings -> Backup, Sync & Security
    await tester.scrollUntilVisible(
      find.text('Settings'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Backup, Sync & Security'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('Backup, Sync & Security'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Backup, Sync & Security'));
    await tester.pumpAndSettle();
    expect(find.text('Encrypted Backup & Data Export'), findsOneWidget);

    Future<void> pumpUntilFound(Finder finder) async {
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        if (finder.evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
    }

    // 1. Create Dual-Password Encrypted Backup from UI
    await tester.tap(find.text('Create Encrypted Backup'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Primary Password (Slot A)'),
      'PrimaryPass123!',
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Secondary Recovery Password (Slot B, optional)',
      ),
      'SecondaryPass456!',
    );
    await tester.tap(find.text('Encrypt & Save'));
    await pumpUntilFound(find.textContaining('Created encrypted backup'));
    expect(find.textContaining('Created encrypted backup'), findsOneWidget);

    // 2. Enable App Lock, Lock Now, test wrong PIN rejected, test correct PIN unlocks!
    await tester.scrollUntilVisible(
      find.text('App Lock (Salted Argon2id)'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('App Lock (Salted Argon2id)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LifeOsSwitch).first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum 4 characters'),
      '7391',
    );
    await tester.tap(find.text('Enable'));
    await pumpUntilFound(find.text('Lock App Now'));

    await tester.tap(find.text('Lock App Now'));
    await tester.pumpAndSettle();
    expect(find.text('Life OS Locked'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'PIN or password'),
      '0000',
    );
    await tester.tap(find.text('Unlock'));
    await pumpUntilFound(find.text('Incorrect PIN or password.'));
    expect(find.text('Incorrect PIN or password.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'PIN or password'),
      '7391',
    );
    await tester.tap(find.text('Unlock'));
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Life OS Locked').evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Life OS Locked'), findsNothing);
    expect(find.text('Backup, Sync & Security'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
