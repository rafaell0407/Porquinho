part of 'transactions_screen.dart';

/// Linha selecionada na tabela da Web larga: `e:<id>` (receita/despesa) ou
/// `i:<id>` (investimento); `null` = nenhuma.
class SelectedRowNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? key) => state = key;
}

final selectedRowProvider = NotifierProvider<SelectedRowNotifier, String?>(
  SelectedRowNotifier.new,
);

/// Largura mínima da área de conteúdo para abrir o painel de detalhe ao lado
/// da tabela; abaixo disso, tocar na linha abre o menu de ações.
const double _detailMinWidth = 980;
const double _detailWidth = 360;

/// Abaixo desta largura a tabela junta categoria, data e vencimento embaixo
/// da descrição, para o texto não ser esmagado pelas colunas.
const double _fullTableMinWidth = 780;

/// Lançamentos na Web larga: barra de busca e filtros, tabela agrupada por
/// dia e, ao selecionar uma linha (quando cabe), painel de detalhe à direita.
class _WideTransactions extends ConsumerWidget {
  const _WideTransactions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(selectedPeriodProvider);
    final filter = ref.watch(entryFilterProvider);
    final sort = ref.watch(entrySortProvider);
    final scheme = Theme.of(context).colorScheme;
    final selected = ref.watch(selectedRowProvider);
    // O painel só ocupa espaço enquanto o item selecionado existir na lista.
    final hasSelection =
        selected != null &&
        ((ref.watch(periodEntriesProvider).value ?? const []).any(
              (e) => !e.isCancelled && 'e:${e.id}' == selected,
            ) ||
            (ref.watch(periodInvestmentsProvider).value ?? const []).any(
              (i) => !i.cancelled && 'i:${i.id}' == selected,
            ));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lançamentos'),
        actions: [
          if (view.value != null)
            SizedBox(width: 400, child: PeriodHeader(view: view.value!)),
          const SizedBox(width: 20),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, c) {
          final showDetail = c.maxWidth >= _detailMinWidth;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                      child: LayoutBuilder(
                        builder: (context, bar) => Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: bar.maxWidth < 760 ? bar.maxWidth : 300,
                              child: TextField(
                                key: const Key('busca-lancamentos'),
                                focusNode: ref.watch(searchFocusProvider),
                                onChanged: (t) => ref
                                    .read(entrySearchProvider.notifier)
                                    .set(t),
                                decoration: InputDecoration(
                                  hintText: 'Buscar lançamento',
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    size: 20,
                                  ),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: scheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            for (final f in EntryFilter.values)
                              ChoiceChip(
                                key: Key('filtro-${f.name}'),
                                label: Text(f.label),
                                showCheckmark: false,
                                selected: filter == f,
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: filter == f
                                      ? scheme.surface
                                      : scheme.onSurface,
                                ),
                                onSelected: (_) => ref
                                    .read(entryFilterProvider.notifier)
                                    .set(f),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: view.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, _) => const Center(
                          child: Text(
                            'Não foi possível carregar os lançamentos.',
                          ),
                        ),
                        data: (v) {
                          if (v == null) {
                            return const Center(
                              child: Text('Nenhum período ainda.'),
                            );
                          }
                          return _EntryList(
                            filter: filter,
                            sort: sort,
                            wide: true,
                            showDetail: showDetail,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (showDetail && hasSelection)
                SizedBox(width: _detailWidth, child: const _DetailPanel()),
            ],
          );
        },
      ),
    );
  }
}

const double _colDate = 108;
const double _colDue = 140;
const double _colStatus = 132;
const double _colAmount = 132;

/// Tabela: cabeçalho com ordenação (Data/Vencimento), linhas agrupadas por
/// dia e rodapé com a contagem.
class _EntryTable extends ConsumerWidget {
  const _EntryTable({
    required this.items,
    required this.cats,
    required this.sort,
    required this.showDetail,
  });

  final List<Object> items;
  final CategoryData? cats;
  final EntrySort sort;
  final bool showDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final selected = ref.watch(selectedRowProvider);
    final count = items.whereType<_Row>().length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: LayoutBuilder(
        builder: (context, c) {
          final compact = c.maxWidth < _fullTableMinWidth;
          return Column(
            children: [
              Flexible(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Column(
                      children: [
                        _TableHeader(sort: sort, compact: compact),
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            key: const Key('tabela-lancamentos'),
                            itemCount: items.length,
                            itemBuilder: (context, i) {
                              final item = items[i];
                              if (item is String) {
                                return Container(
                                  height: 34,
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  color: scheme.surfaceContainerHigh,
                                  child: Text(
                                    item.toUpperCase(),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                );
                              }
                              final row = item as _Row;
                              final key = row.entry != null
                                  ? 'e:${row.entry!.id}'
                                  : 'i:${row.investment!.id}';
                              return _TableRow(
                                row: row,
                                cats: cats,
                                selected: showDetail && selected == key,
                                showDetail: showDetail,
                                rowKey: key,
                                compact: compact,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    count == 1 ? '1 lançamento' : '$count lançamentos',
                    key: const Key('contagem-lancamentos'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TableHeader extends ConsumerWidget {
  const _TableHeader({required this.sort, required this.compact});

  final EntrySort sort;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );
    Widget sortable(Key key, String label, EntrySort target, double width) {
      final active = sort == target;
      return SizedBox(
        width: width,
        child: InkWell(
          key: key,
          onTap: () => ref.read(entrySortProvider.notifier).set(target),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style?.copyWith(
                      color: active ? scheme.onSurface : null,
                    ),
                  ),
                ),
                if (active) ...[
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_downward, size: 14, color: scheme.onSurface),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Descrição', style: style),
            ),
          ),
          if (!compact)
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Categoria', style: style),
              ),
            ),
          sortable(
            const Key('ordenar-data'),
            'Data',
            EntrySort.byDate,
            compact ? 64 : _colDate,
          ),
          sortable(
            const Key('ordenar-vencimento'),
            'Vencimento',
            EntrySort.byDue,
            compact ? 108 : _colDue,
          ),
          SizedBox(
            width: _colStatus,
            child: Text('Status', style: style),
          ),
          SizedBox(
            width: _colAmount,
            child: Text('Valor', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

/// Dados de uma linha prontos para exibir.
class _RowView {
  const _RowView({
    required this.title,
    required this.leading,
    required this.categoryText,
    required this.dateText,
    required this.dueText,
    required this.statusText,
    required this.statusPending,
    required this.amountText,
    required this.amountColor,
    this.recurring = false,
  });

  final String title;
  final Widget leading;
  final String categoryText;
  final String dateText;
  final String dueText;
  final String? statusText;
  final bool statusPending;
  final String amountText;
  final Color amountColor;
  final bool recurring;
}

_RowView _viewOf(BuildContext context, _Row row, CategoryData? cats) {
  final scheme = Theme.of(context).colorScheme;
  final colors = NorteColors.of(context);
  final inv = row.investment;
  if (inv != null) {
    return _RowView(
      title: 'Investimento',
      leading: _SquareIcon(color: colors.investment, icon: Icons.trending_up),
      categoryText: '—',
      dateText: inv.date.toBr(),
      dueText: '—',
      statusText: null,
      statusPending: false,
      amountText: '- ${formatBrl(inv.amount)}',
      amountColor: colors.investment,
      recurring: inv.isRecurring,
    );
  }
  final e = row.entry!;
  final income = e.kind == EntryKind.income;
  final category = cats?.categories
      .where((c) => c.id == e.categoryId)
      .firstOrNull;
  final sub = e.subcategoryId == null
      ? null
      : cats?.subcategories.where((s) => s.id == e.subcategoryId).firstOrNull;
  final title = e.description?.isNotEmpty == true
      ? e.description!
      : (category?.name ?? e.kind.label);
  final needsAmount = e.amount == null;
  final amountText = e.amount == null
      ? 'Informar valor'
      : (income ? '+ ${formatBrl(e.amount!)}' : '- ${formatBrl(e.amount!)}');
  return _RowView(
    title: title,
    leading: category != null
        ? CategoryBadge(
            iconKey: category.iconKey,
            colorKey: category.colorKey,
            size: 32,
            filled: true,
          )
        : _SquareIcon(
            color: income ? colors.income : colors.expense,
            icon: income ? Icons.south_west : Icons.north_east,
          ),
    categoryText: category == null
        ? '—'
        : (sub == null ? category.name : '${category.name} › ${sub.name}'),
    dateText: e.date.toBr(),
    dueText: e.dueOn?.toBr() ?? '—',
    statusText: entryStatusLabel(e),
    statusPending: income ? e.status == 'pending' : !e.isPaid,
    amountText: amountText,
    amountColor: needsAmount
        ? scheme.onSurfaceVariant
        : (income ? colors.income : colors.expense),
    recurring: e.isRecurring,
  );
}

class _SquareIcon extends StatelessWidget {
  const _SquareIcon({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Icon(icon, size: 17, color: color),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.text, required this.pending});

  final String text;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = NorteColors.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: pending
            ? colors.pendingBackground
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: pending ? colors.pending : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _TableRow extends ConsumerWidget {
  const _TableRow({
    required this.row,
    required this.cats,
    required this.selected,
    required this.showDetail,
    required this.rowKey,
    required this.compact,
  });

  final _Row row;
  final CategoryData? cats;
  final bool selected;
  final bool showDetail;
  final String rowKey;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final v = _viewOf(context, row, cats);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final id = row.entry?.id ?? row.investment!.id;
    final title = Text(
      v.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    );
    // Tabela estreita: o que perdeu a coluna vai para a segunda linha.
    final details = [
      if (v.categoryText != '—' && v.categoryText != v.title) v.categoryText,
      v.dateText,
      if (v.dueText != '—') 'vence ${v.dueText}',
    ].join(' · ');
    return Material(
      color: selected ? scheme.primaryContainer.withValues(alpha: 0.5) : null,
      child: InkWell(
        key: Key(row.entry != null ? 'lancamento-$id' : 'investimento-$id'),
        hoverColor: scheme.surfaceContainerHigh,
        onTap: () {
          if (showDetail) {
            ref.read(selectedRowProvider.notifier).set(rowKey);
          } else if (row.entry != null) {
            showEntryActions(context, ref, row.entry!);
          } else {
            _InvestmentTile(
              investment: row.investment!,
            )._showActions(context, ref);
          }
        },
        child: Container(
          height: compact ? 64 : 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Row(
                  children: [
                    v.leading,
                    const SizedBox(width: 12),
                    Flexible(
                      child: !compact
                          ? title
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                title,
                                const SizedBox(height: 2),
                                Text(
                                  details,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (v.recurring) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.repeat,
                        size: 14,
                        semanticLabel: 'Recorrente',
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ),
              if (!compact) ...[
                Expanded(
                  flex: 4,
                  child: Text(
                    v.categoryText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                SizedBox(width: _colDate, child: Text(v.dateText)),
                SizedBox(
                  width: _colDue,
                  child: Text(v.dueText, style: muted),
                ),
              ],
              SizedBox(
                width: _colStatus,
                child: v.statusText == null
                    ? Text('—', style: muted)
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: _StatusChip(
                          text: v.statusText!,
                          pending: v.statusPending,
                        ),
                      ),
              ),
              SizedBox(
                width: _colAmount,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      v.amountText,
                      maxLines: 1,
                      style: _amountStyle(context, v.amountColor),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Painel à direita: resumo do lançamento selecionado e as mesmas ações do
/// menu do celular (Marcar como paga, Confirmar recebimento, Editar, Apagar…).
class _DetailPanel extends ConsumerWidget {
  const _DetailPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final key = ref.watch(selectedRowProvider);
    final entries = ref.watch(periodEntriesProvider).value ?? const [];
    final investments = ref.watch(periodInvestmentsProvider).value ?? const [];
    final cats = ref.watch(categoryDataProvider).value;

    EntryRecord? entry;
    InvestmentRecord? investment;
    if (key != null && key.startsWith('e:')) {
      entry = entries.where((e) => 'e:${e.id}' == key).firstOrNull;
    } else if (key != null && key.startsWith('i:')) {
      investment = investments.where((i) => 'i:${i.id}' == key).firstOrNull;
    }
    final gone =
        (entry?.isCancelled ?? false) || (investment?.cancelled ?? false);
    // Material próprio: os ListTile das ações pintam nele (não numa caixa
    // com cor de fundo).
    Widget shell(Widget child) => Material(
      key: const Key('painel-detalhe'),
      color: scheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: scheme.outlineVariant)),
        ),
        child: child,
      ),
    );

    if ((entry == null && investment == null) || gone) {
      return const SizedBox.shrink();
    }

    final colors = NorteColors.of(context);
    final _RowView v;
    final List<Widget> actions;
    final String typeLabel;
    final Color typeColor;
    final List<(String, String)> info;
    if (entry != null) {
      final row = _Row.entry(entry);
      v = _viewOf(context, row, cats);
      actions = _EntryTile(entry: entry)._actionTiles(context, ref, () {});
      final income = entry.kind == EntryKind.income;
      typeLabel =
          '${income ? 'Receita' : 'Despesa'}'
          '${entry.isRecurring ? ' recorrente' : ''}';
      typeColor = income ? colors.income : colors.expense;
      info = [
        ('Categoria', v.categoryText),
        (income ? 'Recebimento' : 'Data', v.dateText),
        if (entry.dueOn != null) ('Vencimento', v.dueText),
        if (entry.paidOn != null) ('Pago em', entry.paidOn!.toBr()),
        ('Status', v.statusText ?? '—'),
      ];
    } else {
      final inv = investment!;
      final row = _Row.investment(inv);
      v = _viewOf(context, row, cats);
      actions = _InvestmentTile(
        investment: inv,
      )._actionTiles(context, ref, () {});
      typeLabel = 'Investimento${inv.isRecurring ? ' recorrente' : ''}';
      typeColor = colors.investment;
      info = [('Data', v.dateText)];
    }

    return shell(
      ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  typeLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: typeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                key: const Key('fechar-detalhe'),
                tooltip: 'Fechar detalhe',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () =>
                    ref.read(selectedRowProvider.notifier).set(null),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            v.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            v.amountText,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: v.amountColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          for (final (label, value) in info)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(child: Text(value)),
                ],
              ),
            ),
          const Divider(height: 28),
          ...actions,
        ],
      ),
    );
  }
}
