import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/app_lock/app_lock_providers.dart';
import '../features/app_lock/lock_screen.dart';
import '../features/app_lock/security_screen.dart';
import '../features/auth/auth_models.dart';
import '../features/auth/auth_providers.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/new_password_screen.dart';
import '../features/attention/attention_screen.dart';
import '../features/card_bills/screens/card_bills_screen.dart';
import '../features/cash_or_installments/screens/cash_or_installments_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/compound_interest/screens/compound_interest_screen.dart';
import '../features/compound_interest/screens/withdrawal_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/more/more_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/reports/report_routes.dart';
import '../features/periods/period_gate.dart';
import '../features/preferences/preferences_providers.dart';
import '../features/preferences/theme_screen.dart';
import '../features/periods/period_settings_screen.dart';
import '../features/export/export_screen.dart';
import '../features/import/screens/import_batch_screen.dart';
import '../features/import/screens/import_home_screen.dart';
import '../features/import/screens/import_guide_screen.dart';
import '../features/import/screens/import_wizard_screen.dart';
import '../features/recurrence/recurrences_screen.dart';
import 'theme/norte_theme.dart';
import '../features/tools/screens/manage_tools_screen.dart';
import '../features/tools/screens/tools_screen.dart';
import '../features/transactions/transactions_screen.dart';
import '../features/sync/sync_indicator.dart';
import '../shared/main_shell.dart';
import '../shared/web/web_frame.dart';

/// Rotas: `/login` sem sessão; `/nova-senha` após o link de recuperação;
/// com sessão, as quatro abas `/` (Dashboard), `/ferramentas`, `/lancamentos`
/// e `/mais`. `/relatorios` (+ `/catalogo`, `/personalizar`, `/<id>`),
/// `/juros-compostos` (+ `/retiradas`) e
/// `/a-vista-ou-parcelado` e `/gestao-de-faturas` são ferramentas do
/// catálogo. `/importar` (+ `/como-importar`, `/nova`, `/<id>`) fica em Mais (RF030, só Web).
final routerProvider = Provider<GoRouter>((ref) {
  final controller = ref.watch(sessionControllerProvider);
  final refresh = ValueNotifier<int>(0);
  final sub = controller.states.listen((_) => refresh.value++);
  final lock = ref.watch(appLockControllerProvider);
  final lockSub = lock.changes.listen((_) => refresh.value++);
  ref.onDispose(() {
    sub.cancel();
    lockSub.cancel();
    refresh.dispose();
  });

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final current = controller.state;
      final at = state.matchedLocation;
      // Segurança (PIN/biometria) só existe no celular.
      if (kIsWeb && at == '/seguranca') return '/mais';
      if (current is SessionPasswordRecovery) {
        return at == '/nova-senha' ? null : '/nova-senha';
      }
      if (current is! SessionSignedIn) return at == '/login' ? null : '/login';
      if (lock.locked) return at == '/bloqueio' ? null : '/bloqueio';
      return (at == '/login' || at == '/nova-senha' || at == '/bloqueio')
          ? '/'
          : null;
    },
    routes: [
      GoRoute(path: '/bloqueio', builder: (_, _) => const LockScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/nova-senha',
        builder: (_, _) => const NewPasswordScreen(),
      ),
      // Tudo com sessão fica na moldura: na Web larga ganha o menu lateral;
      // no celular a moldura não muda nada.
      ShellRoute(
        builder: (_, state, child) =>
            WebFrame(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/seguranca',
            builder: (_, _) => const SecurityScreen(),
          ),
          GoRoute(
            path: '/categorias',
            builder: (_, _) => const CategoriesScreen(),
          ),
          GoRoute(path: '/atencao', builder: (_, _) => const AttentionScreen()),
          GoRoute(
            path: '/periodo',
            builder: (_, _) => const PeriodSettingsScreen(),
          ),
          reportsRoute(),
          GoRoute(
            path: CompoundInterestScreen.route,
            builder: (_, _) => const CompoundInterestScreen(),
          ),
          GoRoute(
            path: CompoundInterestScreen.withdrawalsRoute,
            builder: (_, _) => const WithdrawalScreen(),
          ),
          GoRoute(
            path: CashOrInstallmentsScreen.route,
            builder: (_, _) => const CashOrInstallmentsScreen(),
          ),
          GoRoute(
            path: CardBillsScreen.route,
            builder: (_, _) => const CardBillsScreen(),
          ),
          GoRoute(
            path: '/configuracao-inicial',
            builder: (context, _) =>
                OnboardingScreen(onExit: () => context.pop()),
          ),
          GoRoute(path: '/tema', builder: (_, _) => const ThemeScreen()),
          GoRoute(path: '/exportar', builder: (_, _) => const ExportScreen()),
          GoRoute(
            path: ImportHomeScreen.route,
            builder: (_, _) => const ImportHomeScreen(),
            routes: [
              GoRoute(
                path: 'como-importar',
                builder: (_, _) => const ImportGuideScreen(),
              ),
              GoRoute(
                path: 'nova',
                builder: (_, state) => ImportWizardScreen(
                  resume: state.extra is ImportResumeRequest
                      ? state.extra! as ImportResumeRequest
                      : null,
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    ImportBatchScreen(batchId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: '/recorrencias',
            builder: (_, _) => const RecurrencesScreen(),
          ),
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => PeriodGate(
              child: MainShell(
                navigationShell: shell,
                banner: const SyncIndicator(),
              ),
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, _) => const DashboardScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/ferramentas',
                    builder: (_, _) => const ToolsScreen(),
                    routes: [
                      GoRoute(
                        path: 'personalizar',
                        builder: (_, _) => const ManageToolsScreen(),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/lancamentos',
                    builder: (_, _) => const TransactionsScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/mais', builder: (_, _) => const MoreScreen()),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class PorquinhoApp extends ConsumerWidget {
  const PorquinhoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Nordri',
      theme: NorteTheme.light(),
      darkTheme: NorteTheme.dark(),
      themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
