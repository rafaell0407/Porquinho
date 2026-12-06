import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/transactions/transactions_screen.dart';

/// Foco da busca de Lançamentos, para o atalho "/".
final searchFocusProvider = Provider<FocusNode>((ref) {
  final node = FocusNode(debugLabel: 'busca-lancamentos');
  ref.onDispose(node.dispose);
  return node;
});

/// Atalhos de teclado da Web larga: N (novo lançamento), / (buscar) e ?
/// (ajuda). Não atuam enquanto se digita num campo, com Ctrl/Alt/Cmd
/// apertado ou com um painel/diálogo aberto por cima.
class WebShortcuts extends ConsumerWidget {
  const WebShortcuts({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  static bool _typing() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return false;
    return focused.widget is EditableText ||
        focused.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Focus(
      autofocus: true,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final keys = HardwareKeyboard.instance;
        if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed) {
          return KeyEventResult.ignored;
        }
        if (_typing()) return KeyEventResult.ignored;
        if (ModalRoute.of(context)?.isCurrent == false) {
          return KeyEventResult.ignored;
        }
        final ch = event.character;
        if (ch == 'n' || ch == 'N') {
          openNewEntry(context, ref);
          return KeyEventResult.handled;
        }
        if (ch == '/') {
          final search = ref.read(searchFocusProvider);
          if (location == '/lancamentos' && search.context != null) {
            search.requestFocus();
          } else {
            context.go('/lancamentos');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (search.context != null) search.requestFocus();
            });
          }
          return KeyEventResult.handled;
        }
        if (ch == '?') {
          showShortcutsHelp(context);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

/// Lista dos atalhos de teclado.
Future<void> showShortcutsHelp(BuildContext context) => showDialog<void>(
  context: context,
  builder: (dialog) {
    final scheme = Theme.of(dialog).colorScheme;
    Widget row(String keys, String what) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 96),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              keys,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(what)),
        ],
      ),
    );
    return AlertDialog(
      key: const Key('ajuda-atalhos'),
      title: const Text('Atalhos de teclado'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('N', 'Novo lançamento'),
          row('/', 'Buscar nos lançamentos'),
          row('?', 'Mostrar esta ajuda'),
          row('Esc', 'Fechar painel ou janela'),
          row('Ctrl + Enter', 'Salvar o lançamento aberto'),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Fechar'),
        ),
      ],
    );
  },
);
