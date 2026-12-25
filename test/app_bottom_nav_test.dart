import 'package:cirrus_app/widgets/app_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    int index, {
    bool reduced = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: reduced,
          ),
          child: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: index,
              onTap: (_) {},
            ),
          ),
        ),
      ),
    );
  }

  double bubbleX(WidgetTester tester) =>
      tester.getCenter(find.byKey(const Key('nav-selection-bubble'))).dx;

  double bubbleY(WidgetTester tester) =>
      tester.getCenter(find.byKey(const Key('nav-selection-bubble'))).dy;

  testWidgets('selection moves continuously and retargets rapid changes', (
    tester,
  ) async {
    await show(tester, 0);
    final start = bubbleX(tester);
    await show(tester, 3);
    await tester.pump(const Duration(milliseconds: 100));
    final moving = bubbleX(tester);
    expect(moving, greaterThan(start));
    await show(tester, 1);
    expect(bubbleX(tester), closeTo(moving, 0.1));
    await tester.pumpAndSettle();
    final end = bubbleX(tester);
    expect(end, greaterThan(start));
    expect(end, lessThan(moving));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bubble sinks down during transition and pops back up', (
    tester,
  ) async {
    await show(tester, 0);
    final startY = bubbleY(tester);

    // Switch from 0 to 2
    await show(tester, 2);
    // Mid-transition (~180ms of 360ms)
    await tester.pump(const Duration(milliseconds: 180));
    final midY = bubbleY(tester);
    // Sinks down vertically into the notch
    expect(midY, greaterThan(startY));

    // Settles at destination
    await tester.pumpAndSettle();
    final endY = bubbleY(tester);
    expect(endY, closeTo(startY, 0.5));
  });

  testWidgets('tapping active item triggers bounce sink and restore', (
    tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            currentIndex: 0,
            onTap: (_) => taps++,
          ),
        ),
      ),
    );

    final restingY = bubbleY(tester);
    await tester.tap(find.byKey(const ValueKey('nav-item-0')));
    await tester.pump();
    expect(taps, 1);

    // Mid bounce (120ms of 240ms)
    await tester.pump(const Duration(milliseconds: 120));
    final bouncedY = bubbleY(tester);
    expect(bouncedY, greaterThan(restingY));

    await tester.pumpAndSettle();
    expect(bubbleY(tester), closeTo(restingY, 0.5));
  });

  testWidgets('no duplicate icon widget exists for the active tab', (
    tester,
  ) async {
    await show(tester, 0);
    // Attendance only appears once in the entire tree (in the floating bubble)
    expect(find.byIcon(Icons.event_available_rounded), findsOneWidget);

    // Switch to Profile (index 3)
    await show(tester, 3);
    await tester.pumpAndSettle();
    // Profile only appears once in the entire tree (in the floating bubble)
    expect(find.byIcon(Icons.account_circle_rounded), findsOneWidget);
    // Attendance now only appears once in the row
    expect(find.byIcon(Icons.event_available_rounded), findsOneWidget);
  });

  testWidgets(
    'reduced motion updates immediately and taps keep destination indices',
    (tester) async {
      await show(tester, 0, reduced: true);
      final start = bubbleX(tester);
      await show(tester, 3, reduced: true);
      await tester.pump();
      expect(bubbleX(tester), greaterThan(start));
      expect(tester.binding.hasScheduledFrame, isFalse);
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 0,
              onTap: (index) => selected = index,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('nav-item-2')));
      expect(selected, 2);
    },
  );

  testWidgets('Technician mode shows 5 tabs with no overflow on a narrow phone', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 780)),
          child: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 1,
              includeTechnician: true,
              onTap: (index) => selected = index,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('nav-item-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-item-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-item-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-item-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-item-4')), findsOneWidget);
    expect(find.text('Technician'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('nav-item-4')));
    expect(selected, 4);
  });

  testWidgets('Attendance red dot badge shows once when due and hides when done', (
    tester,
  ) async {
    Future<void> pumpNav({
      required int currentIndex,
      required bool showBadge,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: currentIndex,
              includeTechnician: true,
              showAttendanceBadge: showBadge,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Inactive Attendance tab while on Technician tab
    await pumpNav(currentIndex: 1, showBadge: true);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsOneWidget);

    // Active Attendance tab (floating bubble)
    await pumpNav(currentIndex: 0, showBadge: true);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsOneWidget);

    // Cleared after check-in completes
    await pumpNav(currentIndex: 1, showBadge: false);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsNothing);
  });

  testWidgets('Technician red dot badge shows once when work is available', (
    tester,
  ) async {
    Future<void> pumpNav({
      required int currentIndex,
      required bool showTechBadge,
      required bool showAttBadge,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: currentIndex,
              includeTechnician: true,
              showAttendanceBadge: showAttBadge,
              showTechnicianBadge: showTechBadge,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpNav(currentIndex: 0, showTechBadge: true, showAttBadge: false);
    expect(find.byKey(const Key('nav-technician-due-dot')), findsOneWidget);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsNothing);

    await pumpNav(currentIndex: 1, showTechBadge: true, showAttBadge: true);
    expect(find.byKey(const Key('nav-technician-due-dot')), findsOneWidget);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsOneWidget);

    await pumpNav(currentIndex: 1, showTechBadge: false, showAttBadge: false);
    expect(find.byKey(const Key('nav-technician-due-dot')), findsNothing);
    expect(find.byKey(const Key('nav-attendance-due-dot')), findsNothing);
  });

  testWidgets(
    'Technician bubble turns green when working and reverts when idle',
    (tester) async {
      Future<void> pumpNav({required bool working}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              bottomNavigationBar: AppBottomNav(
                currentIndex: 1,
                includeTechnician: true,
                technicianWorking: working,
                onTap: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpNav(working: true);
      final workingBubble = tester.widget<Container>(
        find.byKey(const Key('nav-selection-bubble')),
      );
      expect(
        (workingBubble.decoration as BoxDecoration).color,
        AppBottomNav.activeJobColor,
      );

      await pumpNav(working: false);
      final idleBubble = tester.widget<Container>(
        find.byKey(const Key('nav-selection-bubble')),
      );
      expect(
        (idleBubble.decoration as BoxDecoration).color,
        isNot(AppBottomNav.activeJobColor),
      );
    },
  );
}
