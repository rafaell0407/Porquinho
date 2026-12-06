part of 'dashboard_screen.dart';

/// Home na Web larga: dinheiro livre em destaque, atenção e "a receber" ao
/// lado, despesas não pagas e despesas por categoria embaixo. Abaixo de
/// [_stackBelow] de largura, os cartões empilham.
const double _stackBelow = 900;

class _WideDashboard extends ConsumerWidget {
  const _WideDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(selectedPeriodProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          if (view.value != null)
            SizedBox(width: 400, child: PeriodHeader(view: view.value!)),
          const SizedBox(width: 20),
        ],
      ),
      body: view.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar o período.'),
              TextButton(
                onPressed: () => ref.invalidate(selectedPeriodProvider),
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
        data: (v) => v == null
            ? const Center(child: Text('Nenhum período ainda.'))
            : _WideBody(view: v),
      ),
    );
  }
}

class _WideBody extends ConsumerWidget {
  const _WideBody({required this.view});

  final PeriodView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attention = ref.watch(syncStatusProvider).attentionCount;
    final entries = ref.watch(periodEntriesProvider).value ?? const [];
    final receivable = entries.where((e) => e.isPendingIncome).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final unpaid =
        entries
            .where(
              (e) => !e.isCancelled && e.isPendingExpense && e.amount != null,
            )
            .toList()
          ..sort((a, b) {
            final da = a.dueOn;
            final db = b.dueOn;
            if (da == null && db == null) return a.date.compareTo(b.date);
            if (da == null) return 1;
            if (db == null) return -1;
            return da.compareTo(db);
          });

    final money = _Panel(child: _WideMoney(view: view));
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attention > 0) ...[
          _AttentionCard(count: attention),
          const SizedBox(height: 20),
        ],
        if (receivable.isNotEmpty) _ReceivableSection(items: receivable),
      ],
    );
    final hasSide = attention > 0 || receivable.isNotEmpty;
    final unpaidCard = _Panel(child: _UnpaidExpenses(items: unpaid));
    final byCategory = _Panel(child: _ExpensesByCategory(view: view));

    return RefreshIndicator(
      onRefresh: () async => refreshFinanceData(ref),
      child: LayoutBuilder(
        builder: (context, c) {
          final stacked = c.maxWidth < _stackBelow;
          Widget grid;
          if (stacked) {
            grid = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                money,
                if (hasSide) ...[const SizedBox(height: 20), side],
                const SizedBox(height: 20),
                unpaidCard,
                const SizedBox(height: 20),
                byCategory,
              ],
            );
          } else {
            grid = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: hasSide ? 8 : 12, child: money),
                      if (hasSide) ...[
                        const SizedBox(width: 24),
                        Expanded(flex: 4, child: side),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 7, child: unpaidCard),
                      const SizedBox(width: 24),
                      Expanded(flex: 5, child: byCategory),
                    ],
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
            children: [grid],
          );
        },
      ),
    );
  }
}

/// Cartão de seção com borda suave.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

/// Dinheiro livre do período (mesmo cálculo da versão do celular), barra de
/// composição e as três parcelas.
class _WideMoney extends ConsumerWidget {
  const _WideMoney({required this.view});

  final PeriodView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(periodTotalsProvider);
    final theme = Theme.of(context);
    final colors = NorteColors.of(context);
    return totals.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) =>
          const Text('Não foi possível calcular o dinheiro livre.'),
      data: (t) {
        final value = t?.surplus ?? BigInt.zero;
        final income = t?.income ?? BigInt.zero;
        final expense = t?.expense ?? BigInt.zero;
        final investment = t?.investment ?? BigInt.zero;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dinheiro livre do período',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            _BigAmount(
              value: value,
              color: value.isNegative
                  ? colors.expense
                  : theme.colorScheme.onSurface,
            ),
            const SizedBox(height: 4),
            Text(
              '${_periodLabel(view.range)} · receitas − despesas − investimentos',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            _SplitBar(income: income, expense: expense, investment: investment),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegendItem(
                  label: 'Receitas',
                  valueKey: const Key('valor-receitas'),
                  value: income,
                  dot: colors.income,
                ),
                _LegendItem(
                  label: 'Despesas',
                  valueKey: const Key('valor-despesas'),
                  value: expense,
                  dot: colors.expense,
                ),
                _LegendItem(
                  label: 'Investimentos',
                  valueKey: const Key('valor-investimentos'),
                  value: investment,
                  dot: colors.investment,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Despesas ainda não pagas do período, pelo vencimento, com "Pagar".
class _UnpaidExpenses extends ConsumerWidget {
  const _UnpaidExpenses({required this.items});

  final List<EntryRecord> items;

  static const _limit = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = NorteColors.of(context);
    final cats = ref.watch(categoryDataProvider).value;
    final shown = items.take(_limit).toList();
    return Column(
      key: const Key('card-nao-pagas'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Despesas não pagas',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              key: const Key('ver-todas-lancamentos'),
              onPressed: () => context.go('/lancamentos'),
              child: const Text('Ver todas'),
            ),
          ],
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Nenhuma despesa a pagar neste período.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final e in shown)
          Container(
            key: Key('nao-paga-${e.id}'),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    e.dueOn == null ? '—' : '${e.dueOn!.day}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _expenseTitle(e, cats),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        e.dueOn == null
                            ? 'sem vencimento'
                            : 'vence ${e.dueOn!.toBr()}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '- ${formatBrl(e.amount!)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.expense,
                    fontFeatures: _tabular,
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  key: Key('pagar-${e.id}'),
                  onPressed: () => payEntry(context, ref, e),
                  child: const Text('Pagar'),
                ),
              ],
            ),
          ),
        if (items.length > _limit)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '+ ${items.length - _limit} em Lançamentos',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  static String _expenseTitle(EntryRecord e, CategoryData? cats) {
    if (e.description?.trim().isNotEmpty == true) return e.description!;
    final name = cats?.categories
        .where((c) => c.id == e.categoryId)
        .firstOrNull
        ?.name;
    return name ?? 'Despesa';
  }
}

/// Despesas do período por categoria: os mesmos números do relatório por
/// categoria (somam o total de despesas).
class _ExpensesByCategory extends ConsumerWidget {
  const _ExpensesByCategory({required this.view});

  final PeriodView view;

  static const _limit = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = ref.watch(selectedPeriodReportProvider).value;
    final looks = ref.watch(categoryLooksProvider).value ?? const {};
    final breakdown = report?.expenseOf(view.range);
    final items = breakdown?.items.take(_limit).toList() ?? const [];
    final maxAmount = items.isEmpty
        ? BigInt.one
        : items.first.amount > BigInt.zero
        ? items.first.amount
        : BigInt.one;
    return Column(
      key: const Key('card-por-categoria'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Despesas por categoria',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          Text(
            'Sem despesas neste período.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        for (final item in items) ...[
          Builder(
            builder: (context) {
              final look = item.categoryId == null
                  ? null
                  : looks[item.categoryId];
              final color = categoryColorFor(
                look?.colorKey ?? defaultCategoryColorKey,
                theme.brightness,
              );
              final flex = ((item.amount * BigInt.from(1000)) ~/ maxAmount)
                  .toInt()
                  .clamp(1, 1000);
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            look?.name ?? 'Sem categoria',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          formatBrl(item.amount),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: _tabular,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: flex,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        if (flex < 1000) Spacer(flex: 1000 - flex),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 4),
        TextButton(
          key: const Key('abrir-relatorios'),
          onPressed: () => context.go('/relatorios'),
          child: const Text('Abrir relatórios →'),
        ),
      ],
    );
  }
}
