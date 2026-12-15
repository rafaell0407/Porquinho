import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/calendar_date.dart';
import '../../core/domain/period_calendar.dart';
import '../../core/data_access.dart';
import '../alerts/alert_providers.dart';
import '../entries/entry_providers.dart';
import '../investments/investment_providers.dart';
import '../recurrence/recurrence_providers.dart';
import '../sync/sync_providers.dart';
import 'period_providers.dart';

/// Período exibido: sempre calculado pela configuração atual (RN002, RN036);
/// nunca precisa ser criado. [bounds] limita a navegação ao intervalo entre o
/// lançamento mais antigo e o mais distante, sempre incluindo o atual.
class PeriodView {
  const PeriodView({
    required this.range,
    required this.bounds,
    required this.config,
  });

  final PeriodRange range;
  final PeriodBounds bounds;
  final PeriodConfig config;

  bool get hasPrevious => bounds.hasBefore(range);
  bool get hasNext => bounds.hasAfter(range);
}

/// Data que define o período exibido; `null` = hoje. Dashboard e Lançamentos
/// compartilham a escolha.
class PeriodAnchor extends Notifier<CalendarDate?> {
  @override
  CalendarDate? build() => null;

  void set(CalendarDate? date) => state = date;
}

final periodAnchorProvider = NotifierProvider<PeriodAnchor, CalendarDate?>(
  PeriodAnchor.new,
);

/// Período da data escolhida (ou de hoje) pela configuração atual; `null`
/// antes do primeiro acesso.
final selectedPeriodProvider = FutureProvider<PeriodView?>((ref) async {
  // Lançamentos, totais e relatórios dependem deste: relê tudo após baixar.
  reloadAfterSync(ref);
  final today = ref.watch(userClockProvider).today();
  final anchor = ref.watch(periodAnchorProvider) ?? today;
  final service = await ref.watch(periodServiceProvider.future);
  final config = await service.currentConfig();
  if (config == null) return null;
  return PeriodView(
    range: PeriodCalendar.containing(config, anchor),
    bounds: await service.bounds(today),
    config: config,
  );
});

/// Ação da seta "próximo período". Dentro do que já existe, só navega; depois
/// do último, pergunta se o usuário quer gerar o período com as recorrências
/// (RN057). Sem recorrência ativa não há o que gerar: a seta fica desligada.
VoidCallback? nextPeriodAction(
  BuildContext context,
  WidgetRef ref,
  PeriodView view,
) {
  final anchor = ref.read(periodAnchorProvider.notifier);
  if (view.hasNext) return () => anchor.set(view.range.end);
  final recurring =
      (ref.watch(recurringTemplatesProvider).value?.any((t) => t.isActive) ??
          false) ||
      (ref.watch(investmentTemplatesProvider).value?.any((t) => t.isActive) ??
          false);
  if (!recurring) return null;
  return () => _offerNextPeriod(context, ref, view);
}

Future<void> _offerNextPeriod(
  BuildContext context,
  WidgetRef ref,
  PeriodView view,
) async {
  final next = PeriodCalendar.containing(view.config, view.range.end);
  final last = next.end.addDays(-1);
  final messenger = ScaffoldMessenger.of(context);
  // A tela pode ser refeita enquanto o diálogo está aberto.
  final container = ProviderScope.containerOf(context, listen: false);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('gerar-periodo'),
      title: const Text('Gerar o próximo período?'),
      content: Text(
        'O período de ${next.start.toBr()} a ${last.toBr()} ainda não existe. '
        'Ao gerar, as recorrências são lançadas nele: despesas e '
        'investimentos já descontam do dinheiro livre, e as receitas ficam a '
        'confirmar.',
      ),
      actions: [
        TextButton(
          key: const Key('gerar-periodo-nao'),
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Agora não'),
        ),
        FilledButton(
          key: const Key('gerar-periodo-sim'),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Gerar'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    final blocked = await container.read(writeGateProvider).blockedReason();
    if (blocked != null) {
      messenger.showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    final service = await container.read(recurrenceServiceProvider.future);
    await service.generateUntil(last);
    container
      ..invalidate(selectedPeriodProvider)
      ..invalidate(periodEntriesProvider)
      ..invalidate(periodInvestmentsProvider)
      ..invalidate(periodTotalsProvider);
    container.read(periodAnchorProvider.notifier).set(next.start);
    await container.read(alertsRefreshProvider)();
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

/// Barra com anterior/próximo/hoje e o intervalo do período.
class PeriodNavigator extends ConsumerWidget {
  const PeriodNavigator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(selectedPeriodProvider).value;
    if (view == null) return const SizedBox.shrink();
    final anchor = ref.read(periodAnchorProvider.notifier);
    final today = ref.watch(userClockProvider).today();
    final isCurrent = view.range.contains(today);
    final last = view.range.end.addDays(-1);
    return Row(
      children: [
        IconButton.filledTonal(
          key: const Key('periodo-anterior'),
          tooltip: 'Período anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: view.hasPrevious
              ? () => anchor.set(view.range.start.addDays(-1))
              : null,
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                '${view.range.start.toBr()} a ${last.toBr()}',
                key: const Key('periodo-atual'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (!isCurrent)
                TextButton(
                  key: const Key('periodo-hoje'),
                  onPressed: () => anchor.set(null),
                  child: const Text('Voltar para o período atual'),
                ),
            ],
          ),
        ),
        IconButton.filledTonal(
          key: const Key('periodo-proximo'),
          tooltip: 'Próximo período',
          icon: const Icon(Icons.chevron_right),
          onPressed: nextPeriodAction(context, ref, view),
        ),
      ],
    );
  }
}
