import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/features/sync/sync_providers.dart';
import 'package:porquinho/features/sync/sync_status.dart';

class _Probe implements ConnectivityProbe {
  bool online = true;
  @override
  Future<bool> isOnline() async => online;
}

/// Achado da Entrega 78/T4: o que vinha de outro aparelho ficava gravado no
/// banco local, mas a tela só mostrava ao gravar algo ou reabrir o app.
void main() {
  late _Probe probe;
  late bool downloadComplete;
  late int builds;
  late int localValue;

  // Imita um provedor de tela (lançamentos, totais) que lê o banco local.
  final screenData = FutureProvider<int>((ref) async {
    reloadAfterSync(ref);
    builds++;
    return localValue;
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [
        connectivityProbeProvider.overrideWithValue(probe),
        fullSyncProvider.overrideWithValue((_) async => downloadComplete),
        syncCountsProvider.overrideWithValue(
          (_) async => const SyncCounts(pending: 0, failed: 0, attention: 0),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    probe = _Probe();
    downloadComplete = true;
    builds = 0;
    localValue = 1;
  });

  test('rodada completa relê os dados da tela', () async {
    final container = makeContainer();
    final sub = container.listen(screenData, (_, _) {});
    addTearDown(sub.close);
    expect(await container.read(screenData.future), 1);
    expect(builds, 1);

    // O download gravou um valor novo no banco local.
    localValue = 2;
    await container.read(syncStatusProvider.notifier).run('u1');
    expect(await container.read(screenData.future), 2);
    expect(builds, 2);
  });

  test('enquanto relê, a tela mantém o valor atual (sem piscar)', () async {
    final container = makeContainer();
    final states = <AsyncValue<int>>[];
    final sub = container.listen(screenData, (_, next) => states.add(next));
    addTearDown(sub.close);
    await container.read(screenData.future);

    localValue = 2;
    await container.read(syncStatusProvider.notifier).run('u1');
    await container.read(screenData.future);
    expect(states, isNotEmpty);
    // Toda emissão durante a releitura ainda tem um valor para mostrar.
    expect(states.every((s) => s.hasValue), isTrue);
    expect(states.last.value, 2);
  });

  test('sem conexão ou download incompleto não relê', () async {
    final container = makeContainer();
    final sub = container.listen(screenData, (_, _) {});
    addTearDown(sub.close);
    await container.read(screenData.future);

    probe.online = false;
    await container.read(syncStatusProvider.notifier).run('u1');
    probe.online = true;
    downloadComplete = false;
    await container.read(syncStatusProvider.notifier).run('u1');
    await container.read(screenData.future);
    expect(builds, 1);
  });
}
