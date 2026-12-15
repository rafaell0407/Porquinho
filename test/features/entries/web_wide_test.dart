@TestOn('vm')
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/core/domain/calendar_date.dart';
import 'package:porquinho/core/domain/period_calendar.dart';
import 'package:porquinho/core/domain/user_clock.dart';
import 'package:porquinho/core/local_database/app_database.dart';
import 'package:porquinho/features/categories/category_providers.dart';
import 'package:porquinho/features/categories/category_service.dart';
import 'package:porquinho/features/categories/local_category_repository.dart';
import 'package:porquinho/features/dashboard/dashboard_screen.dart';
import 'package:porquinho/features/entries/entry_models.dart';
import 'package:porquinho/features/entries/entry_providers.dart';
import 'package:porquinho/features/entries/entry_service.dart';
import 'package:porquinho/features/entries/local_entry_repository.dart';
import 'package:porquinho/features/investments/investment_providers.dart';
import 'package:porquinho/features/investments/investment_service.dart';
import 'package:porquinho/features/investments/local_investment_repository.dart';
import 'package:porquinho/features/periods/local_period_repository.dart';
import 'package:porquinho/features/periods/period_providers.dart';
import 'package:porquinho/features/periods/period_service.dart';
import 'package:porquinho/features/sync/local_change_recorder.dart';
import 'package:porquinho/features/totals/totals_repository.dart';
import 'package:porquinho/features/transactions/transactions_screen.dart';
import 'package:porquinho/shared/web/web_layout.dart';

/// Versão larga da Web (W2 painel, W3 tabela, W4 Home em grade).
void main() {
  late PorquinhoDatabase db;
  late LocalEntryRepository entries;
  late PeriodService periods;
  late EntryService service;
  late CategoryService categories;
  late InvestmentService investments;
  var ids = 0;

  setUp(() async {
    ids = 0;
    db = PorquinhoDatabase(NativeDatabase.memory());
    final recorder = LocalChangeRecorder(db, newId: () => 'a${++ids}');
    periods = PeriodService(LocalPeriodRepository(db, 'u1', recorder));
    final catRepo = LocalCategoryRepository(db, 'u1', recorder);
    categories = CategoryService(catRepo, newId: () => 'c${++ids}');
    entries = LocalEntryRepository(db, 'u1', recorder);
    investments = InvestmentService(
      LocalInvestmentRepository(db, 'u1', recorder),
      newId: () => 'i${++ids}',
    );
    service = EntryService(entries, catRepo, newId: () => 'e${++ids}');
    await periods.setup(PeriodConfig.calendarMonth());
  });

  tearDown(() => db.close());

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(1500, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isWebPlatformProvider.overrideWithValue(true),
          userClockProvider.overrideWithValue(
            UserClock(now: () => DateTime.utc(2026, 11, 10, 15)),
          ),
          periodServiceProvider.overrideWith((ref) async => periods),
          entryServiceProvider.overrideWith((ref) async => service),
          investmentServiceProvider.overrideWith((ref) async => investments),
          categoryServiceProvider.overrideWith((ref) async => categories),
          totalsRepositoryProvider.overrideWith(
            (ref) async => LocalTotalsRepository(db, 'u1'),
          ),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Lançamentos do mês de novembro de 2026.
  Future<List<EntryRecord>> saved() => entries.entriesInPeriod(
    PeriodCalendar.containing(
      PeriodConfig.calendarMonth(),
      CalendarDate(2026, 11, 10),
    ),
  );

  EntryDraft expense(String desc, int day, {int? dueDay, int cents = 1000}) =>
      EntryDraft(
        kind: EntryKind.expense,
        amount: BigInt.from(cents),
        date: CalendarDate(2026, 11, day),
        description: desc,
        dueOn: dueDay == null ? null : CalendarDate(2026, 11, dueDay),
      );

  group('painel de novo lançamento (W2)', () {
    Widget opener() => Consumer(
      builder: (context, ref, _) => Scaffold(
        body: TextButton(
          key: const Key('abrir'),
          onPressed: () => openNewEntry(context, ref),
          child: const Text('Abrir'),
        ),
      ),
    );

    testWidgets('abre como painel lateral, já com o seletor de tipo', (
      tester,
    ) async {
      await pump(tester, opener());
      await tester.tap(find.byKey(const Key('abrir')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('painel-lateral'))).width,
        480,
      );
      expect(find.byKey(const Key('campo-valor')), findsOneWidget);
      expect(find.text('Receita'), findsWidgets);
      expect(find.text('O que você quer registrar?'), findsNothing);
    });

    testWidgets('Esc fecha sem perguntar quando nada foi preenchido', (
      tester,
    ) async {
      await pump(tester, opener());
      await tester.tap(find.byKey(const Key('abrir')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsNothing);
    });

    testWidgets('com alteração, Esc pergunta; continuar mantém e descartar '
        'fecha', (tester) async {
      await pump(tester, opener());
      await tester.tap(find.byKey(const Key('abrir')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('campo-valor')), '50');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Descartar alterações?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('continuar-editando')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsOneWidget);
      expect(find.text('50'), findsOneWidget);

      await tester.tap(find.byKey(const Key('fechar-formulario')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('descartar-alteracoes')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsNothing);
      expect(await saved(), isEmpty);
    });

    testWidgets('Ctrl+Enter salva e fecha o painel', (tester) async {
      await pump(tester, opener());
      await tester.tap(find.byKey(const Key('abrir')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('campo-valor')), '80');
      await tester.enterText(find.byKey(const Key('campo-descricao')), 'Teste');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-lateral')), findsNothing);
      final rows = await saved();
      expect(rows.length, 1);
      expect(rows.single.description, 'Teste');
      expect(rows.single.amount, BigInt.from(8000));
    });
  });

  group('Lançamentos em tabela (W3)', () {
    testWidgets('tabela com colunas, detalhe ao clicar e ações do item', (
      tester,
    ) async {
      await service.create(expense('Aluguel', 2, dueDay: 20, cents: 180000));
      await service.create(expense('Mercado', 5));
      await pump(tester, const TransactionsScreen());
      expect(find.byKey(const Key('tabela-lancamentos')), findsOneWidget);
      for (final h in ['Descrição', 'Categoria', 'Data', 'Vencimento']) {
        expect(find.text(h), findsOneWidget);
      }
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Valor'), findsOneWidget);
      expect(find.text('Aluguel'), findsOneWidget);
      expect(find.text('- R\$ 1.800,00'), findsOneWidget);
      expect(find.text('2 lançamentos'), findsOneWidget);
      expect(find.byKey(const Key('painel-detalhe')), findsNothing);

      await tester.tap(find.text('Aluguel'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('acao-pagar')), findsOneWidget);
      expect(find.byKey(const Key('acao-editar')), findsOneWidget);
      expect(find.byKey(const Key('acao-cancelar')), findsOneWidget);
      expect(find.text('Despesa'), findsWidgets);

      await tester.tap(find.byKey(const Key('fechar-detalhe')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('acao-pagar')), findsNothing);
    });

    testWidgets('apagar pela tabela pede confirmação e a linha some', (
      tester,
    ) async {
      await service.create(expense('Aluguel', 2, dueDay: 20));
      await pump(tester, const TransactionsScreen());
      await tester.tap(find.text('Aluguel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('acao-cancelar')));
      await tester.pumpAndSettle();
      expect(find.text('Apagar este lançamento?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirmar-cancelar')));
      await tester.pumpAndSettle();
      expect(find.text('Nenhum lançamento neste período.'), findsOneWidget);
    });

    testWidgets('clicar em Vencimento ordena por vencimento', (tester) async {
      await service.create(expense('Aluguel', 2, dueDay: 20));
      await service.create(expense('Mercado', 5));
      await service.create(expense('Internet', 8, dueDay: 12));
      await pump(tester, const TransactionsScreen());
      expect(find.text('SEM VENCIMENTO'), findsNothing);
      await tester.tap(find.byKey(const Key('ordenar-vencimento')));
      await tester.pumpAndSettle();
      expect(find.text('SEM VENCIMENTO'), findsOneWidget);
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('Internet'), lessThan(y('Aluguel')));
      expect(y('Aluguel'), lessThan(y('Mercado')));
    });

    testWidgets('com o painel aberto em tela média, a descrição continua '
        'legível', (tester) async {
      await service.create(expense('Aluguel do mês', 2, dueDay: 20));
      await pump(
        tester,
        const TransactionsScreen(),
        size: const Size(1023, 900),
      );
      expect(find.text('Categoria'), findsOneWidget);
      await tester.tap(find.text('Aluguel do mês'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('painel-detalhe')), findsOneWidget);
      expect(find.text('Categoria'), findsOneWidget); // só a do painel
      expect(find.text('02/11/2026 · vence 20/11/2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem espaço para o painel fixo, a linha abre o menu de '
        'ações', (tester) async {
      await service.create(expense('Aluguel', 2, dueDay: 20));
      await pump(
        tester,
        const TransactionsScreen(),
        size: const Size(900, 900),
      );
      expect(find.byKey(const Key('painel-detalhe')), findsNothing);
      await tester.tap(find.text('Aluguel'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('acao-pagar')), findsOneWidget);
    });
  });

  group('Home em grade (W4)', () {
    testWidgets('dinheiro livre, despesas não pagas e por categoria', (
      tester,
    ) async {
      await service.create(
        EntryDraft(
          kind: EntryKind.income,
          amount: BigInt.from(500000),
          date: CalendarDate(2026, 11, 5),
        ),
      );
      await service.create(expense('Aluguel', 2, dueDay: 20, cents: 120000));
      await pump(tester, const DashboardScreen());
      expect(find.text('Dinheiro livre do período'), findsOneWidget);
      expect(find.text('R\$ 3.800,00'), findsOneWidget);
      expect(find.byKey(const Key('card-nao-pagas')), findsOneWidget);
      expect(find.text('Aluguel'), findsOneWidget);
      expect(find.text('vence 20/11/2026'), findsOneWidget);
      expect(find.byKey(const Key('card-por-categoria')), findsOneWidget);
      expect(find.byKey(const Key('abrir-relatorios')), findsOneWidget);
      expect(find.textContaining('Saldo'), findsNothing);
    });

    testWidgets('sem despesas a pagar mostra mensagem', (tester) async {
      await pump(tester, const DashboardScreen());
      expect(
        find.text('Nenhuma despesa a pagar neste período.'),
        findsOneWidget,
      );
    });

    testWidgets('largura média empilha os cartões sem estourar', (
      tester,
    ) async {
      await service.create(expense('Aluguel', 2, dueDay: 20));
      await pump(tester, const DashboardScreen(), size: const Size(800, 900));
      expect(find.byKey(const Key('card-nao-pagas')), findsOneWidget);
    });
  });
}
