import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'features/clientes/presentation/clientes_list_screen.dart';
import 'features/clientes/presentation/cadastrar_cliente_screen.dart';
import 'features/clientes/presentation/clientes_controller.dart';
import 'features/loja/presentation/loja_controller.dart';
import 'features/loja/presentation/loja_screen.dart';
import 'features/whatsapp/presentation/notificar_whatsapp_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/signup_screen.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/change_password_screen.dart';
import 'features/relatorios/presentation/relatorio_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/dashboard/presentation/dashboard_controller.dart';
import 'core/providers/connectivity_provider.dart';

/// O widget raiz do aplicativo.
/// Configura o MaterialApp, gerenciamento de rotas e o tema visual premium do app.
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Caderninho Digital',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark, // Tema escuro por padrão
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A), // Slate 900
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981), // Emerald 500 (Verde Financeiro Premium)
          secondary: Color(0xFF06B6D4), // Cyan 500
          surface: Color(0xFF1E293B), // Slate 800
          error: Color(0xFFEF4444), // Rose 500
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onSurface: Color(0xFFF1F5F9), // Slate 100
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
            color: Color(0xFFF1F5F9),
          ),
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFFF1F5F9),
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            color: Color(0xFF94A3B8), // Slate 400
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            color: Color(0xFF94A3B8),
          ),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF1E293B),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(
              color: Color(0xFF334155), // Slate 700
              width: 1,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1E293B),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF334155)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF334155)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
          ),
          labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      home: const AuthGate(),
      routes: {
        '/home': (context) => const DashboardMockScreen(),
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/change-password': (context) => const ChangePasswordScreen(),
      },
    );
  }
}

/// Widget que controla o acesso às telas baseado no estado de autenticação
/// Se não autenticado: mostra LoginScreen
/// Se autenticado: mostra DashboardMockScreen
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    // Detecta evento de recuperação de senha via deep link e abre a tela de nova senha
    ref.listen<AsyncValue<AuthState>>(authStateStreamProvider, (_, next) {
      next.whenData((state) {
        if (state.event == AuthChangeEvent.passwordRecovery) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
          );
        }
      });
    });

    return authState.when(
      loading: () => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, _) => const LoginScreen(),
      data: (user) {
        if (user != null) {
          return const DashboardMockScreen();
        } else {
          return const LoginScreen();
        }
      },
    );
  }
}

/// Banner exibido no topo das telas quando o dispositivo está sem conexão.
class OfflineBanner extends ConsumerWidget {
  final Widget child;
  const OfflineBanner({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(isOfflineProvider);

    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: offline ? 36 : 0,
          color: const Color(0xFFEF4444),
          child: offline
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.wifi_off_rounded,
                        color: Colors.white, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Sem conexão — verifique sua internet',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// Uma tela inicial temporária e elegante para demonstrar a estrutura do app
class DashboardMockScreen extends ConsumerWidget {
  const DashboardMockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    // Calcular saldo total de todos os clientes
    final totalSaldo = ref.watch(clientesControllerProvider).when(
      loading: () => 0.0,
      error: (_, stackTrace) => 0.0,
      data: (lista) {
        double soma = 0.0;
        for (var cliente in lista) {
          final vendas = cliente['vendas'] as List? ?? [];
          soma += vendas.fold(0.0, (acc, v) => acc + (v['saldo_devedor'] as num).toDouble());
        }
        return soma;
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'Relatório PDF',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RelatorioScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.lock_reset_rounded),
            tooltip: 'Alterar Senha',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sair',
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) {
                Navigator.of(context).pushReplacementNamed('/login');
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: OfflineBanner(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              // Cabeçalho premium com gradiente
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Caderninho Digital',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        ref.watch(lojaProfileProvider).maybeWhen(
                              data: (loja) => loja?.nome ?? 'Caderninho Digital',
                              orElse: () => 'Caderninho Digital',
                            ),
                        style: theme.textTheme.headlineMedium,
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LojaScreen()),
                    ),
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withAlpha((0.1 * 255).round()),
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.storefront_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

               Container(
                 width: double.infinity,
                 padding: const EdgeInsets.all(24),
                 decoration: BoxDecoration(
                   gradient: LinearGradient(
                     colors: [
                       theme.colorScheme.primary,
                       theme.colorScheme.secondary,
                     ],
                     begin: Alignment.topLeft,
                     end: Alignment.bottomRight,
                   ),
                   borderRadius: BorderRadius.circular(24),
                   boxShadow: [
                     BoxShadow(
                       color: theme.colorScheme.primary.withAlpha((0.3 * 255).round()),
                       blurRadius: 20,
                       offset: const Offset(0, 8),
                     )
                   ],
                 ),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       'TOTAL A RECEBER (FIADO)',
                       style: TextStyle(
                         fontSize: 12,
                         fontWeight: FontWeight.w800,
                         color: Colors.white.withAlpha((0.8 * 255).round()),
                         letterSpacing: 1.5,
                       ),
                     ),
                     const SizedBox(height: 8),
                     Text(
                       formatadorMoeda.format(totalSaldo),
                       style: const TextStyle(
                         fontSize: 36,
                         fontWeight: FontWeight.bold,
                         color: Colors.white,
                         letterSpacing: -1.0,
                       ),
                     ),
                     const SizedBox(height: 16),
                     Row(
                       mainAxisAlignment: MainAxisAlignment.spaceBetween,
                       children: [
                         _buildMiniInfoWithProvider(
                           Icons.people_alt_rounded,
                           ref.watch(totalClientesProvider),
                           'Clientes',
                         ),
                         _buildMiniInfoWithProvider(
                           Icons.pending_actions_rounded,
                           ref.watch(totalVendasVencidasProvider),
                           'Vencidos',
                         ),
                       ],
                     )
                   ],
                 ),
               ),
              const SizedBox(height: 32),

              Text(
                'Funcionalidades Core',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),

              // Atalhos rápidos
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
                children: [
                  _buildMenuCard(
                    context,
                    Icons.person_add_rounded,
                    'Novo Cliente',
                    'Cadastrar telefone e nome',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CadastrarClienteScreen())),
                  ),
                  _buildMenuCard(
                    context,
                    Icons.shopping_bag_rounded,
                    'Lançar Venda',
                    'Registrar fiado ou à vista',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClientesListScreen())),
                  ),
                  _buildMenuCard(
                    context,
                    Icons.payments_rounded,
                    'Receber (Cascata)',
                    'Abate das contas antigas',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClientesListScreen())),
                  ),
                  _buildMenuCard(
                    context,
                    Icons.message_rounded,
                    'Notificar WhatsApp',
                    'Enviar lembretes de saldo',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificarWhatsAppScreen())),
                  ),
                  _buildMenuCard(
                    context,
                    Icons.picture_as_pdf_rounded,
                    'Relatório PDF',
                    'Contas a receber em PDF',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RelatorioScreen())),
                  ),
                  _buildMenuCard(
                    context,
                    Icons.storefront_rounded,
                    'Minha Loja',
                    'Dados e configurações',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LojaScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Informação de status da conexão Supabase
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withAlpha((0.05 * 255).round()),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Supabase Serverless Conectado',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildMiniInfoWithProvider(
    IconData icon,
    AsyncValue<int> asyncValue,
    String label,
  ) {
    return Row(
      children: [
        Icon(icon, color: Colors.white.withAlpha((0.9 * 255).round()), size: 16),
        const SizedBox(width: 6),
        asyncValue.when(
          loading: () => const SizedBox(
            width: 13,
            height: 13,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          error: (_, stackTrace) => Text(
            '0 $label',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          data: (count) => Text(
            '$count $label',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: theme.colorScheme.primary,
                size: 28,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFF1F5F9),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Duplicate DashboardMockScreen definition removed
