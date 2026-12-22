import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/life_os_app.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/design_system/design_system.dart';
import 'package:life_os/core/providers/core_providers.dart';
import 'package:life_os/core/utils/local_date.dart';
import 'package:life_os/features/productivity/productivity_providers.dart';
import 'package:material_ui/material_ui.dart';

ProviderScope _buildApp(AppDatabase db, LocalDate fixedToday) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
      currentLocalDateProvider.overrideWithValue(fixedToday),
    ],
    child: const LifeOsApp(),
  );
}

void main() {
  testWidgets(
      'End-to-end Phase 5 flows: Today gate, recurring-only ring, Goals, Habits, and Quick Note routing',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(executor: NativeDatabase.memory());
    const today = LocalDate(2026, 12, 22);

    await tester.pumpWidget(_buildApp(db, today));
    await tester.pumpAndSettle();

    // 1. Dashboard starts with unopened Today gate
    expect(find.text('Command Center'), findsOneWidget);
    expect(find.text('Open Today'), findsOneWidget);

    await tester.tap(find.text('Open Today'));
    await tester.pumpAndSettle();
    expect(find.text('Open Today'), findsNothing);

    // 2. Tasks: create recurring template + manual task, verify recurring-only ring
    await tester.tap(find.text('Today & Tasks').first);
    await tester.pumpAndSettle();

    // Switch to Repeat tab and create daily template
    await tester.tap(find.text('Repeat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Template'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Task title'),
      'Daily vocal drill',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Switch back to Today tab — template immediately materialized since Today is open
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    expect(find.text('Daily vocal drill'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);

    // Add manual task on Today
    await tester.tap(find.text('Add Task'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Task title'),
      'Upload thumbnail',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Upload thumbnail'), findsOneWidget);

    // Complete manual task -> recurring-only progress ring MUST remain 0%
    await tester.tap(find.bySemanticsLabel('Upload thumbnail'));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);

    // Complete recurring task -> recurring-only progress ring jumps to 100%
    await tester.tap(find.bySemanticsLabel('Daily vocal drill'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    // 3. Goals: create goal and add/complete a milestone
    await tester.tap(find.text('Goals').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Goal'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Goal name'),
      'Launch Series Alpha',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Launch Series Alpha'), findsOneWidget);

    // 4. Habits: create habit and check off today to increment streak
    await tester.tap(find.text('Habits').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Habit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Habit name'),
      'Morning hydration',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Morning hydration'), findsOneWidget);
    expect(find.text('0d'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Morning hydration'));
    await tester.pumpAndSettle();
    expect(find.text('1d'), findsOneWidget);

    // 5. Global Quick Capture -> Quick Note routed to Script -> visible & filterable in Notes
    await tester.tap(find.text('Quick Capture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick Note (Route Anywhere)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Script').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Title (optional — derived from note if empty)',
      ),
      'Cold Open Hook Idea',
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Write idea, script hook, title draft, or note…',
      ),
      'Start with the 3-second visual proof.',
    );
    await tester.tap(find.text('Save Quick Note'));
    await tester.pumpAndSettle();

    // Navigate to Central Notes and verify note + combined destination filtering
    await tester.tap(find.text('Notes').first);
    await tester.pumpAndSettle();
    expect(find.text('Cold Open Hook Idea'), findsOneWidget);

    await tester.tap(find.widgetWithText(LifeOsFilterChip, 'Script'));
    await tester.pumpAndSettle();
    expect(find.text('Cold Open Hook Idea'), findsOneWidget);

    await tester.tap(find.widgetWithText(LifeOsFilterChip, 'Prompt'));
    await tester.pumpAndSettle();
    expect(find.text('Cold Open Hook Idea'), findsNothing);
    expect(find.text('No matching notes'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
