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

void main() {
  testWidgets(
      'End-to-end Phase 7 flows: Watchlist episode auto-archive, Deep Voice drills & metrics, Custom Section Builder (fields + views)',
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
          currentLocalDateProvider.overrideWithValue(
            const LocalDate(2026, 12, 22),
          ),
        ],
        child: const LifeOsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Watchlist: add 1-episode item -> tap +1 Episode -> auto-moves to Watchlist Archive
    await tester.tap(find.text('Watchlist').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Solo Film');
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Total episodes (optional for movies/sites)',
      ),
      '1',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Solo Film'), findsOneWidget);

    await tester.tap(find.text('+1 Episode'));
    await tester.pumpAndSettle();
    expect(find.text('Solo Film'), findsNothing);
    await tester.tap(find.text('Watchlist Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Solo Film'), findsOneWidget);

    Finder sidebarScrollable() => find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;

    // 2. Deep Voice Practice: add drill & check off -> log separate vocal pitch metric
    await tester.scrollUntilVisible(
      find.text('Deep Voice'),
      150,
      scrollable: sidebarScrollable(),
    );
    await tester.tap(find.text('Deep Voice').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Exercise'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Exercise (e.g. Chest Resonance Humming)',
      ),
      'Resonance Hum',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Resonance Hum'), findsOneWidget);
    await tester.tap(find.byType(LifeOsCheckbox).first);
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Vocal Metrics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Metric'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Measured value'),
      '112',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('112.0 Hz'), findsOneWidget);

    // 3. Custom No-Code Section Builder: create section, add field, add record, switch to Table & Board
    await tester.scrollUntilVisible(
      find.text('Custom Sections'),
      150,
      scrollable: sidebarScrollable(),
    );
    await tester.tap(find.text('Custom Sections').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create First Section'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Section name (e.g. Sponsors, Gear, Books)',
      ),
      'Gear Locker',
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Gear Locker'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Add Field'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Field name'), 'Brand');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Record'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Record title'),
      'Shure SM7B',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Shure SM7B'), findsOneWidget);

    await tester.tap(find.text('Table'));
    await tester.pumpAndSettle();
    expect(find.text('Shure SM7B'), findsOneWidget);

    await tester.tap(find.text('Board'));
    await tester.pumpAndSettle();
    expect(find.text('Shure SM7B'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
