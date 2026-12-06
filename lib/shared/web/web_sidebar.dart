import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/delete_account_flow.dart';
import '../../features/auth/logout_flow.dart';
import '../../features/sync/sync_providers.dart';
import '../../features/transactions/transactions_screen.dart';
import '../../features/wipe_entries/wipe_entries_flow.dart';
import 'web_layout.dart';
import 'web_shortcuts.dart';

/// Item do menu lateral.
class _Dest {
  const _Dest(this.key, this.label, this.icon, this.selectedIcon, this.route);
  final String key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

const _main = [
  _Dest('home', 'Home', Icons.home_outlined, Icons.home, '/'),
  _Dest(
    'lancamentos',
    'Lançamentos',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    '/lancamentos',
  ),
  _Dest(
    'ferramentas',
    'Ferramentas',
    Icons.home_repair_service_outlined,
    Icons.home_repair_service,
    '/ferramentas',
  ),
];

const _organize = [
  _Dest(
    'categorias',
    'Categorias',
    Icons.category_outlined,
    Icons.category,
    '/categorias',
  ),
  _Dest(
    'recorrencias',
    'Recorrências',
    Icons.repeat,
    Icons.repeat,
    '/recorrencias',
  ),
];

const _attention = _Dest(
  'atencao',
  'Itens de atenção',
  Icons.error_outline,
  Icons.error,
  '/atencao',
);

const _data = [
  _Dest(
    'importar',
    'Importar',
    Icons.upload_file_outlined,
    Icons.upload_file,
    '/importar',
  ),
  _Dest(
    'exportar',
    'Exportar',
    Icons.download_outlined,
    Icons.download,
    '/exportar',
  ),
];

/// Rota da área do menu a que [location] pertence (ferramentas abertas por
/// cima mantêm "Ferramentas" selecionada).
String sidebarAreaFor(String location) {
  if (location == '/') return '/';
  const toolRoots = [
    '/ferramentas',
    '/relatorios',
    '/juros-compostos',
    '/a-vista-ou-parcelado',
    '/gestao-de-faturas',
  ];
  for (final root in toolRoots) {
    if (location == root || location.startsWith('$root/')) {
      return '/ferramentas';
    }
  }
  for (final d in [..._main, ..._organize, _attention, ..._data]) {
    if (d.route != '/' &&
        (location == d.route || location.startsWith('${d.route}/'))) {
      return d.route;
    }
  }
  return '';
}

/// Menu lateral da Web: marca, "Novo lançamento", áreas principais,
/// organização, dados e conta. Em [WebNavMode.rail] mostra só ícones.
class WebSidebar extends ConsumerWidget {
  const WebSidebar({required this.location, required this.compact, super.key});

  final String location;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final area = sidebarAreaFor(location);
    final attention = ref.watch(syncStatusProvider).attentionCount;
    final width = compact ? 76.0 : 248.0;

    Widget item(_Dest d, {int badge = 0}) => _SideItem(
      key: Key('side-${d.key}'),
      dest: d,
      selected: area == d.route,
      compact: compact,
      badge: badge,
      onTap: () => context.go(d.route),
    );

    return Container(
      key: const Key('web-sidebar'),
      width: width,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        child: FocusTraversalGroup(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                _Brand(compact: compact),
                const SizedBox(height: 18),
                _NewEntryButton(compact: compact),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final d in _main) item(d),
                      _SectionLabel('Organizar', compact: compact),
                      for (final d in _organize) item(d),
                      item(_attention, badge: attention),
                      _SectionLabel('Dados', compact: compact),
                      for (final d in _data) item(d),
                    ],
                  ),
                ),
                _AccountButton(compact: compact),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(Icons.navigation, size: 18, color: scheme.onPrimary),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisAlignment: compact
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          mark,
          if (!compact) ...[
            const SizedBox(width: 10),
            Text(
              'Nordri',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NewEntryButton extends ConsumerWidget {
  const _NewEntryButton({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Novo lançamento',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Novo lançamento (N)',
        child: Material(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: const Key('side-novo-lancamento'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => openNewEntry(context, ref),
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: compact
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  if (!compact) const SizedBox(width: 14),
                  Icon(Icons.add, size: 20, color: scheme.onPrimary),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Novo lançamento',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.onPrimary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        'N',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.compact});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Divider(height: 1, color: scheme.outlineVariant),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 6),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.dest,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.badge = 0,
    super.key,
  });

  final _Dest dest;
  final bool selected;
  final bool compact;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    final icon = Icon(selected ? dest.selectedIcon : dest.icon, color: fg);
    Widget content;
    if (compact) {
      content = Center(
        child: badge > 0 ? Badge(label: Text('$badge'), child: icon) : icon,
      );
    } else {
      content = Row(
        children: [
          const SizedBox(width: 12),
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              dest.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
          if (badge > 0)
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$badge',
                style: TextStyle(
                  color: scheme.onErrorContainer,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: dest.label,
        excludeSemantics: true,
        child: Tooltip(
          message: dest.label,
          waitDuration: const Duration(milliseconds: 500),
          child: Material(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              hoverColor: scheme.surfaceContainerHigh,
              onTap: onTap,
              child: SizedBox(height: 40, child: content),
            ),
          ),
        ),
      ),
    );
  }
}

enum _AccountAction {
  theme,
  period,
  onboarding,
  shortcuts,
  wipe,
  deleteAccount,
  signOut,
}

/// Botão "Sua conta" no pé do menu: Tema, Período, Configuração inicial,
/// Apagar todos os lançamentos, Excluir conta e Sair.
class _AccountButton extends ConsumerWidget {
  const _AccountButton({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final danger = scheme.error;
    PopupMenuItem<_AccountAction> entry(
      _AccountAction a,
      IconData icon,
      String text, {
      Color? color,
    }) => PopupMenuItem(
      value: a,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Flexible(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );

    return PopupMenuButton<_AccountAction>(
      key: const Key('side-conta'),
      tooltip: 'Sua conta',
      position: PopupMenuPosition.over,
      offset: const Offset(0, -8),
      onSelected: (a) {
        switch (a) {
          case _AccountAction.theme:
            context.push('/tema');
          case _AccountAction.period:
            context.push('/periodo');
          case _AccountAction.onboarding:
            context.push('/configuracao-inicial');
          case _AccountAction.shortcuts:
            showShortcutsHelp(context);
          case _AccountAction.wipe:
            wipeEntriesFlow(context, ref);
          case _AccountAction.deleteAccount:
            deleteAccountFlow(context, ref);
          case _AccountAction.signOut:
            signOutWithPendingCheck(context, ref);
        }
      },
      itemBuilder: (_) => [
        entry(_AccountAction.theme, Icons.brightness_6_outlined, 'Tema'),
        entry(_AccountAction.period, Icons.date_range_outlined, 'Período'),
        entry(
          _AccountAction.onboarding,
          Icons.checklist_outlined,
          'Configuração inicial',
        ),
        entry(
          _AccountAction.shortcuts,
          Icons.keyboard_outlined,
          'Atalhos de teclado (?)',
        ),
        const PopupMenuDivider(),
        entry(
          _AccountAction.wipe,
          Icons.delete_sweep_outlined,
          'Apagar todos os lançamentos',
          color: danger,
        ),
        entry(
          _AccountAction.deleteAccount,
          Icons.delete_forever_outlined,
          'Excluir conta',
          color: danger,
        ),
        const PopupMenuDivider(),
        entry(_AccountAction.signOut, Icons.logout, 'Sair'),
      ],
      child: Container(
        padding: EdgeInsets.all(compact ? 6 : 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: compact
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              child: const Icon(Icons.person_outline, size: 20),
            ),
            if (!compact) ...[
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sua conta',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Tema, período, sair',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.unfold_more, size: 18, color: scheme.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
  }
}
