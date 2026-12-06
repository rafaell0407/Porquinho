import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'web_layout.dart';
import 'web_shortcuts.dart';
import 'web_sidebar.dart';

/// Moldura das telas logadas. No celular e na Web estreita devolve [child]
/// sem mudar nada; na Web larga põe o menu lateral à esquerda e limita a
/// largura do conteúdo.
class WebFrame extends ConsumerWidget {
  const WebFrame({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = webNavModeOf(context, ref);
    if (mode == WebNavMode.pill) return child;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: WebShortcuts(
        location: location,
        child: Row(
          children: [
            WebSidebar(location: location, compact: mode == WebNavMode.rail),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: WebBreakpoints.contentMax,
                  ),
                  // Na Web larga o título da tela fica à esquerda, junto ao
                  // menu.
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      appBarTheme: Theme.of(
                        context,
                      ).appBarTheme.copyWith(centerTitle: false),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
