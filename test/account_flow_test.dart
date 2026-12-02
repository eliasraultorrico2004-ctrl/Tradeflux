import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradeflux/app.dart';
import 'package:tradeflux/features/account/domain/account_repository.dart';
import 'package:tradeflux/navigation/app_router.dart';

import 'support/fake_account_repository.dart';
import 'support/phone.dart';

Future<void> go(WidgetTester tester, String path) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  container.read(appRouterProvider).go(path);
  await tester.pumpAndSettle();
}

Future<void> fillCredentials(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('account-email')),
    'andrea@example.com',
  );
  await tester.enterText(
    find.byKey(const ValueKey('account-password')),
    'contraseña de prueba',
  );
}

Future<void> submit(WidgetTester tester) async {
  final button = find.byKey(const ValueKey('account-submit'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Sin configuración no hay acceso privado ni ingreso ficticio', (
    tester,
  ) async {
    configurePhone(tester);
    await tester.pumpWidget(const TradefluxApp());
    await tester.pumpAndSettle();
    await go(tester, '/account');
    expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
    expect(
      find.textContaining('Las cuentas todavía no están disponibles.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('account-submit')))
          .onPressed,
      isNull,
    );
    await go(tester, '/auth/password');
    expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
  });

  testWidgets('Registro valida y exige confirmación antes de una sesión', (
    tester,
  ) async {
    configurePhone(tester);
    final repository = FakeAccountRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(TradefluxApp(accountRepository: repository));
    await tester.pumpAndSettle();
    await go(tester, '/auth/register');
    await submit(tester);
    expect(repository.signUpCalls, 0);
    await fillCredentials(tester);
    await tester.enterText(
      find.byKey(const ValueKey('account-password-confirmation')),
      'otra',
    );
    await submit(tester);
    expect(repository.signUpCalls, 0);
    await tester.enterText(
      find.byKey(const ValueKey('account-password-confirmation')),
      'contraseña de prueba',
    );
    await submit(tester);
    expect(repository.signUpCalls, 1);
    expect(
      find.textContaining('recibirás un enlace para confirmar'),
      findsOneWidget,
    );
    expect(repository.currentSession, isNull);
    await go(tester, '/account');
    expect(find.text('Ingresá a Tradeflux'), findsOneWidget);
  });

  testWidgets(
    'Ingreso muestra error y bloquea envíos repetidos mientras espera',
    (tester) async {
      configurePhone(tester);
      final repository = FakeAccountRepository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(TradefluxApp(accountRepository: repository));
      await tester.pumpAndSettle();
      await go(tester, '/auth/login');
      await fillCredentials(tester);
      repository.nextFailure = const AccountFailure(
        'Correo o contraseña incorrectos.',
      );
      await submit(tester);
      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      repository.pendingSignIn = Completer<void>();
      final button = find.byKey(const ValueKey('account-submit'));
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(repository.signInCalls, 2);
      repository.pendingSignIn!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Mi cuenta'), findsOneWidget);
      expect(find.text('andrea@example.com'), findsOneWidget);
    },
  );

  testWidgets(
    'Guarda perfil del titular y no conserva borradores al cambiar de cuenta',
    (tester) async {
      configurePhone(tester);
      final repository = FakeAccountRepository(
        session: const AccountSession(userId: 'user-a', email: 'a@example.com'),
      );
      addTearDown(repository.dispose);
      await tester.pumpWidget(TradefluxApp(accountRepository: repository));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-name')),
        'Andrea',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-city')),
        'Tarija',
      );
      await tester.tap(find.byKey(const ValueKey('account-save-profile')));
      await tester.pumpAndSettle();
      expect(repository.profiles['user-a']?.name, 'Andrea');
      expect(find.text('Perfil guardado en tu cuenta.'), findsOneWidget);
      await go(tester, '/publish');
      await tester.enterText(
        find.byKey(const ValueKey('listing-title')),
        'Borrador privado de A',
      );
      await go(tester, '/account');
      final signOut = find.byKey(const ValueKey('account-sign-out'));
      await tester.ensureVisible(signOut);
      await tester.tap(signOut);
      await tester.pumpAndSettle();
      expect(find.text('Mi cuenta'), findsNothing);
      repository.emit(
        const AccountSession(userId: 'user-b', email: 'b@example.com'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Andrea'), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('account-name')))
            .controller!
            .text,
        isEmpty,
      );
      await go(tester, '/publish');
      expect(find.text('Borrador privado de A'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Recuperación no revela cuentas y obliga a guardar nueva contraseña',
    (tester) async {
      configurePhone(tester, size: const Size(320, 700), textScale: 1.6);
      final repository = FakeAccountRepository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(TradefluxApp(accountRepository: repository));
      await tester.pumpAndSettle();
      await go(tester, '/auth/forgot');
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'andrea@example.com',
      );
      await submit(tester);
      expect(repository.resetCalls, 1);
      expect(find.textContaining('Si existe una cuenta'), findsOneWidget);
      repository.emit(
        const AccountSession(
          userId: 'user-a',
          email: 'andrea@example.com',
          recoveringPassword: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Elegí una nueva contraseña'), findsOneWidget);
      await go(tester, '/home');
      expect(find.text('Elegí una nueva contraseña'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-password')),
        'nueva contraseña',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-password-confirmation')),
        'nueva contraseña',
      );
      await submit(tester);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(repository.updatePasswordCalls, 1);
      expect(find.text('Mi cuenta'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Error del stream de sesión se atiende sin cerrar la aplicación',
    (tester) async {
      configurePhone(tester);
      final repository = FakeAccountRepository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(TradefluxApp(accountRepository: repository));
      await tester.pumpAndSettle();
      await go(tester, '/auth/login');
      repository.emitError();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No pudimos validar el enlace'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
