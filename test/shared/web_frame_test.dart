import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/app/app.dart';
import 'package:porquinho/features/auth/auth_models.dart';
import 'package:porquinho/features/auth/auth_providers.dart';
import 'package:porquinho/features/auth/auth_repository.dart';
import 'package:porquinho/features/auth/session_controller.dart';
import 'package:porquinho/features/preferences/preferences_providers.dart';
import 'package:porquinho/shared/web/web_layout.dart';
import 'package:porquinho/shared/web/web_sidebar.dart';

import '../support/fake_preferences_repository.dart';
import '../support/period_gate_fake.dart';

const _user = AuthUser(id: 'u1', email: 'a@b.com');

class _Auth implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => _user;
  @override
  Stream<void> get passwordRecovery => const Stream.empty();
  @override
  Stream<AuthUser?> get userChanges => const Stream.empty();
  @override
  Future<AuthUser> signInWithEmail(String email, String password) async =>
      _user;
  @override
  Future<AuthUser?> signUpWithEmail(String email, String password) async =>
      null;
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> updatePassword(String newPassword) async {}
  @override
  Future<AuthUser> signInWithGoogle() async => _user;
  @override
  Future<void> signOut() async {}
}

class _NoPending implements PendingSyncCounter {
  @override
  Future<int> countPending(String ownerId) async => 0;
}

void main() {
  test('modo de navegação por largura (só a Web muda)', () {
    expect(webNavModeFor(1280, isWeb: true), WebNavMode.full);
    expect(webNavModeFor(1024, isWeb: true), WebNavMode.full);
    expect(webNavModeFor(1023, isWeb: true), WebNavMode.rail);
    expect(webNavModeFor(600, isWeb: true), WebNavMode.rail);
    expect(webNavModeFor(599, isWeb: true), WebNavMode.pill);
    expect(webNavModeFor(1920, isWeb: false), WebNavMode.pill);
  });

  test('menu lateral: área selecionada por rota', () {
    expect(sidebarAreaFor('/'), '/');
    expect(sidebarAreaFor('/lancamentos'), '/lancamentos');
    expect(sidebarAreaFor('/ferramentas/personalizar'), '/ferramentas');
    expect(sidebarAreaFor('/relatorios/catalogo'), '/ferramentas');
    expect(sidebarAreaFor('/juros-compostos/retiradas'), '/ferramentas');
    expect(sidebarAreaFor('/a-vista-ou-parcelado'), '/ferramentas');
    expect(sidebarAreaFor('/gestao-de-faturas'), '/ferramentas');
    expect(sidebarAreaFor('/importar/nova'), '/importar');
    expect(sidebarAreaFor('/categorias'), '/categorias');
    expect(sidebarAreaFor('/tema'), '');
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required Size size,
    required bool web,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _Auth();
    final session = SessionController(auth, _NoPending());
    await session.start();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isWebPlatformProvider.overrideWithValue(web),
          authRepositoryProvider.overrideWithValue(auth),
          sessionControllerProvider.overrideWithValue(session),
          ...readyFinanceOverrides(),
          preferencesRepositoryProvider.overrideWith(
            (ref) async => FakePreferencesRepository(),
          ),
        ],
        child: const PorquinhoApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Web larga: menu lateral completo no lugar da pílula', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(1280, 900), web: true);
    expect(find.byKey(const Key('web-sidebar')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('web-sidebar'))).width, 248);
    expect(find.byKey(const Key('nav-home')), findsNothing);
    expect(find.byKey(const Key('nav-adicionar')), findsNothing);
    expect(find.text('Novo lançamento'), findsOneWidget);
    expect(find.text('Organizar'.toUpperCase()), findsOneWidget);
    expect(find.text('Itens de atenção'), findsOneWidget);
    expect(find.text('Importar'), findsOneWidget);
    expect(find.text('Exportar'), findsOneWidget);
    expect(find.text('Dinheiro livre do período'), findsOneWidget);

    await tester.tap(find.byKey(const Key('side-lancamentos')));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum lançamento neste período.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('side-ferramentas')));
    await tester.pumpAndSettle();
    expect(
      find.text('Simulações e análises para decisões financeiras melhores.'),
      findsOneWidget,
    );
  });

  testWidgets('Web média: menu lateral só com ícones', (tester) async {
    await pumpApp(tester, size: const Size(800, 900), web: true);
    expect(tester.getSize(find.byKey(const Key('web-sidebar'))).width, 76);
    expect(find.byKey(const Key('nav-home')), findsNothing);
    expect(find.text('Novo lançamento'), findsNothing);
  });

  testWidgets('Web estreita: continua a pílula, sem menu lateral', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 900), web: true);
    expect(find.byKey(const Key('web-sidebar')), findsNothing);
    expect(find.byKey(const Key('nav-home')), findsOneWidget);
    expect(find.byKey(const Key('nav-adicionar')), findsOneWidget);
  });

  testWidgets('celular: tela larga (tablet) mantém a pílula', (tester) async {
    await pumpApp(tester, size: const Size(1280, 900), web: false);
    expect(find.byKey(const Key('web-sidebar')), findsNothing);
    expect(find.byKey(const Key('nav-home')), findsOneWidget);
  });

  testWidgets('menu "Sua conta" oferece tema, período e sair', (tester) async {
    await pumpApp(tester, size: const Size(1280, 900), web: true);
    await tester.tap(find.byKey(const Key('side-conta')));
    await tester.pumpAndSettle();
    expect(find.text('Tema'), findsOneWidget);
    expect(find.text('Período'), findsOneWidget);
    expect(find.text('Configuração inicial'), findsOneWidget);
    expect(find.text('Apagar todos os lançamentos'), findsOneWidget);
    expect(find.text('Excluir conta'), findsOneWidget);
    expect(find.text('Sair'), findsOneWidget);
  });

  testWidgets(
    'atalhos: N abre o painel, / vai à busca e a ajuda lista os atalhos',
    (tester) async {
      await pumpApp(tester, size: const Size(1280, 900), web: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.slash);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('busca-lancamentos')), findsOneWidget);

      // O "?" não dá para simular no teste; o mesmo diálogo abre pelo menu.
      await tester.tap(find.byKey(const Key('side-conta')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atalhos de teclado (?)'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ajuda-atalhos')), findsOneWidget);
    },
  );
}
