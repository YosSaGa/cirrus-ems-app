import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cirrus_app/screens/cirrus_brand_transition_screen.dart';
import 'package:cirrus_app/theme/app_theme.dart';

void main() {
  testWidgets(
    'renders cirrus GROUP tiles cleanly on narrow screen and transitions after animation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
            ),
            child: CirrusBrandTransitionScreen(
              duration: const Duration(milliseconds: 600),
              destinationBuilder: (_) => const Scaffold(
                body: Center(child: Text('HOME_READY')),
              ),
            ),
          ),
        ),
      );

      // Advance to mid-animation where tiles and GROUP are visible.
      await tester.pump(const Duration(milliseconds: 400));
      for (final ch in ['c', 'i', 'r', 'u', 's', 'G', 'R', 'O', 'U', 'P']) {
        expect(find.text(ch), findsWidgets);
      }
      expect(tester.takeException(), isNull);

      // Complete animation + route transition to destination.
      await tester.pumpAndSettle();
      expect(find.text('HOME_READY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'immediately transitions when disableAnimations is true',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CirrusBrandTransitionScreen(
              destinationBuilder: (_) => const Scaffold(
                body: Center(child: Text('HOME_READY')),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('HOME_READY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
