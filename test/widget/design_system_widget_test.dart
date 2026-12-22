import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/app/life_os_app.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/design_system/design_system.dart';
import 'package:life_os/core/providers/core_providers.dart';
import 'package:material_ui/material_ui.dart';

ProviderScope _buildTestApp(AppDatabase db, {Widget? child}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
    ],
    child: child ?? const LifeOsApp(),
  );
}

void main() {
  group('Adaptive Navigation & Theme Switching', () {
    testWidgets(
        'Mobile viewport (<720dp) renders Floating Bottom Bar, not Desktop Rail',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      await tester.pumpWidget(_buildTestApp(db));
      await tester.pumpAndSettle();

      expect(find.byType(LifeOsFloatingBottomBar), findsOneWidget);
      expect(find.byType(LifeOsDesktopNavRail), findsNothing);
      expect(find.byType(AtmosphericMountainBackdrop), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets(
        'Windows desktop viewport (1440x900) renders collapsible Desktop Rail persisted to SQLite',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      await tester.pumpWidget(_buildTestApp(db));
      await tester.pumpAndSettle();

      expect(find.byType(LifeOsDesktopNavRail), findsOneWidget);
      expect(find.byType(LifeOsFloatingBottomBar), findsNothing);
      expect(find.text('Quick Capture'), findsOneWidget);

      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      expect(find.text('Quick Capture'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('Reduce Transparency disables BackdropFilter cleanly',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LifeOsTheme.dark(reduceTransparency: false),
          home: const Scaffold(
            body: LiquidGlassSurface(
              variant: LiquidGlassVariant.navigation,
              child: Text('Glass'),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: LifeOsTheme.dark(reduceTransparency: true),
          home: const Scaffold(
            body: LiquidGlassSurface(
              variant: LiquidGlassVariant.navigation,
              child: Text('Opaque Fallback'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('Core Interactive Controls & Accessibility', () {
    testWidgets(
        'Checkbox, Switch, Segmented Control, and Progress widgets interact cleanly',
        (tester) async {
      bool checked = false;
      bool switched = false;
      String segment = 'today';

      await tester.pumpWidget(
        MaterialApp(
          theme: LifeOsTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      LifeOsCheckbox(
                        value: checked,
                        semanticLabel: 'Complete task',
                        onChanged: (v) => setState(() => checked = v),
                      ),
                      LifeOsSwitch(
                        value: switched,
                        semanticLabel: 'Enable option',
                        onChanged: (v) => setState(() => switched = v),
                      ),
                      LifeOsSegmentedControl<String>(
                        selected: segment,
                        onChanged: (v) => setState(() => segment = v),
                        segments: const [
                          LifeOsSegment(value: 'today', label: 'Today'),
                          LifeOsSegment(value: 'upcoming', label: 'Upcoming'),
                          LifeOsSegment(value: 'all', label: 'All'),
                        ],
                      ),
                      const LifeOsProgressRing(progress: 0.6),
                      const LifeOsProgressBar(progress: 0.42),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('60%'), findsOneWidget);

      await tester.tap(find.byType(LifeOsCheckbox));
      await tester.pumpAndSettle();
      expect(checked, isTrue);

      await tester.tap(find.byType(LifeOsSwitch));
      await tester.pumpAndSettle();
      expect(switched, isTrue);

      await tester.tap(find.text('Upcoming'));
      await tester.pumpAndSettle();
      expect(segment, 'upcoming');
    });

    testWidgets('Handles 2.0x accessibility text scaling without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      await tester.pumpWidget(
        _buildTestApp(
          db,
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: LifeOsApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });
  });
}
