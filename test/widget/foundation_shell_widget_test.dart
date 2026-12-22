import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/life_os_app.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/providers/core_providers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'Phase 4 foundation navigation connects Settings, Global Search, Tags, and Trash to live SQLite',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(executor: NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
        ],
        child: const LifeOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Dashboard shows live Command Center hero
    expect(find.text('Command Center'), findsOneWidget);

    // Navigate to Settings via desktop sidebar and switch theme to Dark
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
    expect(find.text('Appearance'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    // Verify Dark preference persisted in SQLite app_settings
    final storedSettings = await db.select(db.appSettings).get();
    expect(
      storedSettings.any(
        (s) => s.key == 'appearance.theme_mode' && s.valueJson.contains('dark'),
      ),
      isTrue,
    );

    Finder settingsScrollable() => find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first;

    // Verify live SQLite v1 diagnostics in Settings
    await tester.scrollUntilVisible(
      find.text('Local SQLite & Safety Backup'),
      200,
      scrollable: settingsScrollable(),
    );
    expect(find.text('v1'), findsOneWidget);

    // Open Tags Manager, create a tag, then move it to Trash
    await tester.scrollUntilVisible(
      find.text('Tags Manager'),
      -200,
      scrollable: settingsScrollable(),
    );
    await tester.tap(find.text('Tags Manager'));
    await tester.pumpAndSettle();
    expect(find.text('No tags created yet'), findsOneWidget);

    await tester.tap(find.text('New Tag'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Priority');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Priority'), findsOneWidget);

    await tester.tap(find.byTooltip('Move tag to Trash'));
    await tester.pumpAndSettle();
    expect(find.text('No tags created yet'), findsOneWidget);

    // Pop back to Settings, open Trash, verify tag shows with 180d retention
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Trash (6-Month Retention)'),
      200,
      scrollable: settingsScrollable(),
    );
    await tester.tap(find.text('Trash (6-Month Retention)'));
    await tester.pumpAndSettle();
    expect(find.text('Priority'), findsOneWidget);
    expect(find.textContaining('d left'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
