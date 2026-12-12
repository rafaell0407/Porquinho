import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_lock_providers.dart';
import 'security_screen.dart';

/// No primeiro login do aparelho, pergunta uma única vez se o usuário quer
/// entrar com biometria (RF003). A biometria é atalho do PIN, então ativar
/// também cria o PIN de 6 dígitos. Só no celular; o convite não se repete,
/// e a opção continua em Mais → Segurança.
class BiometricOffer extends ConsumerStatefulWidget {
  const BiometricOffer({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<BiometricOffer> createState() => _BiometricOfferState();
}

class _BiometricOfferState extends ConsumerState<BiometricOffer> {
  @override
  void initState() {
    super.initState();
    if (!kIsWeb) WidgetsBinding.instance.addPostFrameCallback((_) => _offer());
  }

  Future<void> _offer() async {
    final lock = ref.read(appLockControllerProvider);
    try {
      if (!await lock.shouldOfferBiometric() || !mounted) return;
      final accept = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          key: const Key('oferta-biometria'),
          title: const Text('Entrar com biometria?'),
          content: const Text(
            'Você pode abrir o Nordri com sua digital ou rosto. Para isso, '
            'será criado um PIN de 6 dígitos, que fica como alternativa. '
            'Você pode mudar isso depois em Mais → Segurança.',
          ),
          actions: [
            TextButton(
              key: const Key('oferta-biometria-nao'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Agora não'),
            ),
            FilledButton(
              key: const Key('oferta-biometria-sim'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Ativar'),
            ),
          ],
        ),
      );
      if (accept != true || !mounted) {
        await lock.service.markOfferAnswered();
        return;
      }
      final pins = await showDialog<List<String>>(
        context: context,
        builder: (_) => const PinDialog(
          title: 'Criar PIN',
          fields: ['Novo PIN (6 dígitos)', 'Repita o PIN'],
          mustMatch: true,
        ),
      );
      await lock.service.markOfferAnswered();
      if (pins == null || !mounted) return;
      final ok = await lock.enableWithBiometric(pins[0]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Biometria ativada. O PIN continua como alternativa.'
                : 'Não foi possível confirmar a biometria. Tente em Mais → '
                      'Segurança.',
          ),
        ),
      );
    } on Object {
      // Sem armazenamento seguro ou biometria indisponível: segue sem convite.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
