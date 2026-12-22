import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/life_os_app.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/providers/core_providers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'End-to-end Phase 6 flows: Dynamic Channel -> Title -> Script -> Content Library -> Published Archive & Prompt Library versioning',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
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

    // 1. Navigate to Content Studio & add a dynamic channel
    await tester.tap(find.text('Content Studio').first);
    await tester.pumpAndSettle();
    expect(find.text('Add your first channel'), findsOneWidget);

    await tester.tap(find.text('Add Channel'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Channel name'),
      'Creator Lab',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Creator Lab'), findsOneWidget);

    // 2. Titles tab: add a video title & start a script from it
    await tester.tap(find.text('Titles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Title'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Video title'),
      'Offline Productivity OS Tour',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Offline Productivity OS Tour'), findsOneWidget);

    await tester.tap(find.text('Start Script'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);

    // 3. Mark script Complete -> verify it appears in Active Content Library -> Publish -> Archive Library
    await tester.tap(find.text('Mark Complete'));
    await tester.pumpAndSettle();
    expect(find.text('Complete'), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Offline Productivity OS Tour'), findsOneWidget);
    expect(find.text('Mark Video Published'), findsOneWidget);

    await tester.tap(find.text('Mark Video Published'));
    await tester.pumpAndSettle();
    expect(
      find.text('No completed scripts awaiting video production'),
      findsOneWidget,
    );

    await tester.tap(find.text('Archive Library'));
    await tester.pumpAndSettle();
    expect(find.text('Offline Productivity OS Tour'), findsOneWidget);

    // 4. Prompt Library: create prompt, edit to v2, inspect version history
    await tester.tap(find.text('Prompt Library').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Prompt'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Prompt title'),
      'Hook Polisher',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Main prompt text'),
      'Rewrite this intro for punchy clarity.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Hook Polisher'), findsOneWidget);
    expect(find.text('Versions (v1)'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Main prompt text'),
      'Rewrite this intro in under 15 words with high curiosity.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Versions (v2)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
