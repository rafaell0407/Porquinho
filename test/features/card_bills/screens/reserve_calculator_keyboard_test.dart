import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/features/card_bills/application/card_bills_providers.dart';
import 'package:porquinho/features/card_bills/application/card_bills_service.dart';
import 'package:porquinho/features/card_bills/screens/reserve_calculator_sheet.dart';

/// Conta as confirmações sem gravar nada.
class _FakeController extends CardBillsController {
  int confirmations = 0;

  @override
  Future<String?> run(Future<void> Function(CardBillsService s) action) async {
    confirmations++;
    return null;
  }
}

Future<_FakeController> _open(WidgetTester tester) async {
  final controller = _FakeController();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [cardBillsControllerProvider.overrideWith(() => controller)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showReserveCalculator(context, BigInt.from(2506316)),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _send(
  WidgetTester tester,
  LogicalKeyboardKey key, [
  String? character,
]) async {
  await tester.sendKeyEvent(key, character: character);
  await tester.pumpAndSettle();
}

String? _visor(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('cb-calc-visor'))).data;

void main() {
  testWidgets('teclado físico: digita, calcula com Enter e confirma', (
    tester,
  ) async {
    final controller = await _open(tester);
    expect(_visor(tester), '25.063,16');

    await _send(tester, LogicalKeyboardKey.delete);
    expect(_visor(tester), '0');
    await _send(tester, LogicalKeyboardKey.digit1, '1');
    // Ponto é separador de milhar: não vira vírgula.
    await _send(tester, LogicalKeyboardKey.period, '.');
    await _send(tester, LogicalKeyboardKey.digit5, '5');
    await _send(tester, LogicalKeyboardKey.numpad0, '0');
    await _send(tester, LogicalKeyboardKey.numpad0, '0');
    expect(_visor(tester), '1.500');
    await _send(tester, LogicalKeyboardKey.comma, ',');
    await _send(tester, LogicalKeyboardKey.digit7, '7');
    await _send(tester, LogicalKeyboardKey.backspace);
    await _send(tester, LogicalKeyboardKey.backspace);
    await _send(tester, LogicalKeyboardKey.numpadAdd, '+');

    // Clicar numa tecla da tela não tira o teclado físico.
    await tester.tap(find.byKey(const Key('cb-calc-2')));
    await tester.pumpAndSettle();
    await _send(tester, LogicalKeyboardKey.digit0, '0');
    expect(_visor(tester), '1.500 + 20');

    await _send(tester, LogicalKeyboardKey.enter);
    expect(_visor(tester), '1.500 + 20 = 1.520,00');
    expect(controller.confirmations, 0);
    await _send(tester, LogicalKeyboardKey.enter);
    expect(controller.confirmations, 1);
    expect(find.byKey(const Key('cb-calc-visor')), findsNothing);
  });

  testWidgets('Enter não confirma conta com erro; Esc fecha sem gravar', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _send(tester, LogicalKeyboardKey.numpadDivide, '/');
    await _send(tester, LogicalKeyboardKey.digit0, '0');
    await _send(tester, LogicalKeyboardKey.enter);
    await _send(tester, LogicalKeyboardKey.enter);
    expect(find.text('Não é possível dividir por zero.'), findsOneWidget);
    await _send(tester, LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('cb-calc-visor')), findsNothing);
    expect(controller.confirmations, 0);
  });
}
