import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Como a navegação principal aparece. Só a Web em tela larga troca a pílula
/// por menu lateral (exceção aprovada em 05/12/2026); o celular nunca muda.
enum WebNavMode {
  /// Pílula na parte de baixo (celular e Web estreita).
  pill,

  /// Menu lateral só com ícones (Web de 600 a 1023 px).
  rail,

  /// Menu lateral completo (Web de 1024 px em diante).
  full,
}

/// Larguras de corte da Web.
abstract final class WebBreakpoints {
  static const double rail = 600;
  static const double full = 1024;

  /// Largura máxima do conteúdo ao lado do menu.
  static const double contentMax = 1240;

  /// Largura mínima do conteúdo para usar a versão larga de uma tela.
  static const double wideContent = 760;
}

/// Plataforma Web? Troca nos testes (no celular/VM `kIsWeb` é sempre falso).
final isWebPlatformProvider = Provider<bool>((ref) => kIsWeb);

/// Modo de navegação para uma largura de tela.
WebNavMode webNavModeFor(double width, {required bool isWeb}) {
  if (!isWeb) return WebNavMode.pill;
  if (width >= WebBreakpoints.full) return WebNavMode.full;
  if (width >= WebBreakpoints.rail) return WebNavMode.rail;
  return WebNavMode.pill;
}

/// Modo de navegação da tela atual.
WebNavMode webNavModeOf(BuildContext context, WidgetRef ref) => webNavModeFor(
  MediaQuery.sizeOf(context).width,
  isWeb: ref.watch(isWebPlatformProvider),
);

/// A Web está em modo de menu lateral (rail ou full)?
bool isWebWide(BuildContext context, WidgetRef ref) =>
    webNavModeOf(context, ref) != WebNavMode.pill;
