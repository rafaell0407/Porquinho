import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:porquinho/core/local_database/stored_database_key_provider.dart';
import 'package:porquinho/features/app_lock/app_lock_controller.dart';
import 'package:porquinho/features/app_lock/app_lock_providers.dart';
import 'package:porquinho/features/app_lock/app_lock_service.dart';
import 'package:porquinho/features/app_lock/biometric_authenticator.dart';
import 'package:porquinho/features/app_lock/biometric_offer.dart';

class _Bio implements BiometricAuthenticator {
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<bool> authenticate(String reason) async => true;
}

/// Regressão: os botões do convite fechavam a única página do go_router (tela
/// preta no celular) por usar o contexto de fora do diálogo.
Future<void> _pumpOffer(WidgetTester tester) async {
  final controller = AppLockController(
    AppLockService(InMemorySecureValueStore(), iterations: 1000),
    _Bio(),
  );
  // O convite fica num navegador interno do go_router, e o diálogo abre no
  // navegador raiz (o MaterialApp de fora): popar pelo contexto errado fecha
  // a única página da pilha.
  final router = GoRouter(
    routes: [
      ShellRoute(
        builder: (_, _, child) => BiometricOffer(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home')),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appLockControllerProvider.overrideWithValue(controller)],
      child: MaterialApp(home: MaterialApp.router(routerConfig: router)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"Agora não" fecha só o convite e mantém a tela', (tester) async {
    await _pumpOffer(tester);
    expect(find.byKey(const Key('oferta-biometria')), findsOneWidget);

    await tester.tap(find.byKey(const Key('oferta-biometria-nao')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('oferta-biometria')), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('"Ativar" abre a criação do PIN sem fechar a tela', (
    tester,
  ) async {
    await _pumpOffer(tester);

    await tester.tap(find.byKey(const Key('oferta-biometria-sim')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Criar PIN'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
  });
}
