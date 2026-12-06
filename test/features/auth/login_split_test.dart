import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/app/theme/norte_theme.dart';
import 'package:porquinho/features/auth/auth_models.dart';
import 'package:porquinho/features/auth/auth_providers.dart';
import 'package:porquinho/features/auth/auth_repository.dart';
import 'package:porquinho/features/auth/login_screen.dart';
import 'package:porquinho/features/auth/session_controller.dart';
import 'package:porquinho/features/auth/widgets/login_hero.dart';
import 'package:porquinho/features/auth/widgets/login_wide_hero.dart';
import 'package:porquinho/shared/web/web_layout.dart';

class _Auth implements AuthRepository {
  final _changes = StreamController<AuthUser?>.broadcast();
  final _recovery = StreamController<void>.broadcast();
  @override
  Future<AuthUser?> restoreSession() async => null;
  @override
  Stream<void> get passwordRecovery => _recovery.stream;
  @override
  Stream<AuthUser?> get userChanges => _changes.stream;
  @override
  Future<AuthUser> signInWithEmail(String email, String password) =>
      Completer<AuthUser>().future; // fica carregando
  @override
  Future<AuthUser?> signUpWithEmail(String email, String password) async =>
      null;
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> updatePassword(String newPassword) async {}
  @override
  Future<AuthUser> signInWithGoogle() => Completer<AuthUser>().future;
  @override
  Future<void> signOut() async {}
}

class _NoPending implements PendingSyncCounter {
  @override
  Future<int> countPending(String ownerId) async => 0;
}

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  Brightness brightness = Brightness.dark,
  double keyboard = 0,
  double statusBar = 24,
  bool web = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: statusBar);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  final auth = _Auth();
  final session = SessionController(auth, _NoPending());
  await session.start();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        sessionControllerProvider.overrideWithValue(session),
        isWebPlatformProvider.overrideWithValue(web),
      ],
      child: MaterialApp(
        theme: NorteTheme.light(),
        darkTheme: NorteTheme.dark(),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: const LoginScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    for (final size in const [
      Size(1024, 700),
      Size(1440, 900),
      Size(1920, 1080),
    ]) {
      testWidgets('Web dividida $size (${brightness.name}) sem estouro', (
        tester,
      ) async {
        await _pump(tester, size, brightness: brightness, statusBar: 0);
        expect(tester.takeException(), isNull);
        expect(find.byType(LoginWideHero), findsOneWidget);
        expect(find.byType(LoginHero), findsNothing);
        expect(find.text('Bem-vindo ao Nordri'), findsOneWidget);
        expect(find.textContaining('na direção certa.'), findsOneWidget);
        expect(find.text('Organize. Equilibre. Evolua.'), findsOneWidget);
        // Rótulos acima dos campos e "Esqueci minha senha" na linha da senha.
        expect(find.text('E-mail'), findsOneWidget);
        expect(find.text('Senha'), findsOneWidget);
        final senha = tester.getRect(find.text('Senha'));
        final esqueci = tester.getRect(
          find.widgetWithText(TextButton, 'Esqueci minha senha'),
        );
        expect((esqueci.center.dy - senha.center.dy).abs(), lessThan(20));
        expect(esqueci.left, greaterThan(senha.right));
        for (final f in [
          find.widgetWithText(FilledButton, 'Entrar'),
          find.widgetWithText(OutlinedButton, 'Entrar com Google'),
          find.widgetWithText(TextButton, 'Criar conta'),
          find.widgetWithText(TextButton, 'Política de privacidade'),
        ]) {
          await tester.ensureVisible(f);
          final r = tester.getRect(f);
          expect(r.top, greaterThanOrEqualTo(0));
          expect(r.bottom, lessThanOrEqualTo(size.height));
        }
        // Formulário na metade direita.
        expect(
          tester.getRect(find.byType(TextFormField).first).left,
          greaterThan(size.width / 2),
        );
      });
    }
  }

  testWidgets('Web entre 600 e 1024 px mantém o cartão atual', (tester) async {
    await _pump(tester, const Size(900, 800), statusBar: 0);
    expect(find.byType(LoginWideHero), findsNothing);
    expect(find.byType(LoginHero), findsOneWidget);
  });

  testWidgets('Fora da Web (tablet largo) nada muda', (tester) async {
    await _pump(tester, const Size(1280, 800), statusBar: 0, web: false);
    expect(find.byType(LoginWideHero), findsNothing);
    expect(find.byType(LoginHero), findsOneWidget);
  });

  testWidgets('criar conta na Web larga mostra "Repita a senha" e sem '
      '"Esqueci minha senha"', (tester) async {
    await _pump(tester, const Size(1440, 900), statusBar: 0);
    await tester.tap(find.widgetWithText(TextButton, 'Criar conta'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Crie sua conta'), findsOneWidget);
    expect(find.text('Repita a senha'), findsOneWidget);
    expect(find.text('Esqueci minha senha'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });

  testWidgets('validação e Enter funcionam na Web larga', (tester) async {
    await _pump(tester, const Size(1440, 900), statusBar: 0);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Informe um e-mail válido.'), findsOneWidget);
    expect(find.text('Informe a senha.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'senha1234');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    // O repositório de teste fica "carregando": o botão mostra o indicador.
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    // Deixa o tempo limite de espera (15 s) vencer antes de encerrar.
    await tester.pump(const Duration(seconds: 16));
  });
}
