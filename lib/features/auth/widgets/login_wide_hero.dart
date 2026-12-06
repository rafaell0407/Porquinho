import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'login_hero.dart';
import 'norte_mark.dart';

/// Metade esquerda do login da Web em tela larga: cena (aurora, montanha e
/// arco da bússola) com a marca e o slogan em tamanho grande.
class LoginWideHero extends StatelessWidget {
  const LoginWideHero({super.key});

  static const _imgW = 1024.0;
  static const _imgH = 632.0;

  static Color _ground(bool dark) =>
      dark ? const Color(0xFF030807) : const Color(0xFF1A5245);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        // A cena cobre a largura e, em telas altas, até 80% da altura.
        final scale = math.max(w / _imgW, h * 0.8 / _imgH);
        final imgW = _imgW * scale;
        final imgH = _imgH * scale;
        final padX = math.min(72.0, w * 0.09);
        final big = h >= 700;
        return ColoredBox(
          color: scheme.surface,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: (w - imgW) / 2,
                bottom: 0,
                width: imgW,
                height: imgH,
                child: ExcludeSemantics(
                  child: Image.asset(
                    dark ? LoginHero.darkScene : LoginHero.lightScene,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              if (imgH < h)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: h - imgH * 0.55,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          scheme.surface,
                          scheme.surface,
                          scheme.surface.withValues(alpha: 0),
                        ],
                        stops: [0, (h - imgH) / (h - imgH * 0.55), 1],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: imgH * 0.045,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        _ground(dark).withValues(alpha: 0),
                        _ground(dark),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: padX,
                right: padX,
                top: big ? 64 : 40,
                child: _Brand(big: big),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.big});

  final bool big;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const NorteMark(size: 52),
            const SizedBox(width: 14),
            Semantics(
              header: true,
              child: Text(
                'Nordri',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: big ? 72 : 36),
        Text.rich(
          TextSpan(
            style: TextStyle(
              fontSize: big ? 56 : 44,
              fontWeight: FontWeight.w800,
              height: 1.08,
              letterSpacing: -1.5,
              color: scheme.onSurface,
            ),
            children: [
              const TextSpan(text: 'Suas finanças,\n'),
              TextSpan(
                text: 'na direção certa.',
                style: TextStyle(color: scheme.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Organize. Equilibre. Evolua.',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }
}
