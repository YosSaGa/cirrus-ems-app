import 'package:cirrus_app/screens/login_screen.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  setUp(() async {
    await LanguageService.setLanguage(AppLanguage.en);
  });

  testWidgets('starts unchecked and empty when remember password is off', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
    );
    await tester.pumpAndSettle();

    final checkbox = tester.widget<Checkbox>(
      find.byKey(const Key('remember-password-checkbox')),
    );
    expect(checkbox.value, isFalse);

    final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
    expect(fields[0].controller?.text, isEmpty);
    expect(fields[1].controller?.text, isEmpty);

    await tester.tap(find.byKey(const Key('remember-password-checkbox')));
    await tester.pump();
    final toggled = tester.widget<Checkbox>(
      find.byKey(const Key('remember-password-checkbox')),
    );
    expect(toggled.value, isTrue);
  });

  testWidgets('pre-fills remembered username and password when enabled', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'ems.rememberPasswordEnabled': true,
      'ems.rememberedUsername': 'staff01',
      'ems.rememberedPassword': 'secret-pass',
    });

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
    );
    await tester.pumpAndSettle();

    final checkbox = tester.widget<Checkbox>(
      find.byKey(const Key('remember-password-checkbox')),
    );
    expect(checkbox.value, isTrue);

    final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
    expect(fields[0].controller?.text, 'staff01');
    expect(fields[1].controller?.text, 'secret-pass');
  });
}
