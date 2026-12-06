import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'web_layout.dart';

/// Abre [builder] num painel que entra pela direita, por cima da tela atual
/// (Web larga). Esc ou clique fora pedem para fechar (passam por `maybePop`,
/// então um `PopScope` do conteúdo pode perguntar antes de descartar).
Future<T?> showSidePanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String label = 'Painel lateral',
  double width = 480,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: false,
    barrierLabel: label,
    barrierColor: Colors.black.withValues(alpha: 0.38),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) {
      final scheme = Theme.of(ctx).colorScheme;
      final w = math.min(width, MediaQuery.sizeOf(ctx).width);
      // O atalho fica fora do Focus: o evento sobe do foco para os pais.
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(ctx).maybePop(),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('painel-fora'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(ctx).maybePop(),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  key: const Key('painel-lateral'),
                  width: w,
                  height: double.infinity,
                  child: Semantics(
                    scopesRoute: true,
                    explicitChildNodes: true,
                    namesRoute: true,
                    label: label,
                    child: Material(
                      color: scheme.surface,
                      elevation: 16,
                      child: builder(ctx),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
    transitionBuilder: (ctx, animation, _, child) => SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
      child: FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// Abre um formulário: painel lateral na Web larga, tela cheia no celular e
/// na Web estreita. [builder] recebe `true` quando abre como painel.
Future<T?> openFormSurface<T>(
  BuildContext context,
  WidgetRef ref, {
  required Widget Function(bool asPanel) builder,
  String panelLabel = 'Formulário',
}) {
  if (isWebWide(context, ref)) {
    return showSidePanel<T>(
      context,
      label: panelLabel,
      builder: (_) => builder(true),
    );
  }
  return Navigator.of(
    context,
  ).push<T>(MaterialPageRoute(builder: (_) => builder(false)));
}
