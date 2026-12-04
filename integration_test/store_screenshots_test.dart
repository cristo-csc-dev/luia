import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luia/auth/user_auth.dart';
import 'package:luia/main.dart' as app;
import 'package:luia/screens/home_screen.dart';
import 'package:luia/widgets/list_card.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Capturas de Inicio y Mis listas para App Store',
    (tester) async {
      const email = String.fromEnvironment('SCREENSHOT_EMAIL');
      const password = String.fromEnvironment('SCREENSHOT_PASSWORD');
      expect(
        email,
        isNotEmpty,
        reason: 'Configura SCREENSHOT_EMAIL en Codemagic.',
      );
      expect(
        password,
        isNotEmpty,
        reason: 'Configura SCREENSHOT_PASSWORD en Codemagic.',
      );

      await app.main();
      await FirebaseAuth.instance.signOut();
      await UserAuth.instance.signIn(email, password);
      expect(
        FirebaseAuth.instance.currentUser!.emailVerified,
        isTrue,
        reason: 'La cuenta de demostración debe tener el email verificado.',
      );
      await waitFor(tester, find.byType(HomeScreen));
      await waitForContent(tester);
      await binding.takeScreenshot('01-inicio');

      final context = tester.element(find.byType(HomeScreen));
      GoRouter.of(context).go('/home/wishlists/mine');
      await waitFor(tester, find.text('Mis Listas'));
      await waitForContent(tester);
      expect(
        find.byType(ListCard),
        findsWidgets,
        reason:
            'Añade listas de ejemplo a la cuenta antes de generar capturas.',
      );
      await binding.takeScreenshot('02-mis-listas');
      await FirebaseAuth.instance.signOut();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 120; attempt++) {
    await tester.pump(const Duration(milliseconds: 500));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('No apareció la pantalla esperada: $finder');
}

Future<void> waitForContent(WidgetTester tester) async {
  // Las suscripciones de Firebase pueden impedir pumpAndSettle.
  await tester.pump(const Duration(seconds: 2));
  for (var attempt = 0; attempt < 120; attempt++) {
    await tester.pump(const Duration(milliseconds: 500));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('Error:'), findsNothing);
      expect(tester.takeException(), isNull);
      return;
    }
  }
  fail(
    'La pantalla no terminó de cargar. Revisa Firebase y la cuenta de demo.',
  );
}
