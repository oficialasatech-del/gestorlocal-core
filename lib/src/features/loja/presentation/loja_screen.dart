import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/privacidade_screen.dart';
import '../../auth/presentation/termos_uso_screen.dart';
import '../../../core/config/app_config.dart';
import '../../../core/plano/upgrade_dialog.dart';
import '../data/loja_repository.dart';
import '../domain/loja.dart';
import 'loja_controller.dart';

Future<void> confirmarExclusaoConta(
  BuildContext context,
  WidgetRef ref,
) async {
  final confirmController = TextEditingController();
  bool excluindo = false;

  final confirmado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 8),
            Text('Excluir Conta',
                style: TextStyle(color: Color(0xFFEF4444), fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Esta ação é irreversível. Serão excluídos permanentemente:',
              style: TextStyle(color: Color(0xFFF1F5F9)),
            ),
            const SizedBox(height: 12),
            const Text(
              '• Todos os clientes\n'
              '• Todos os fiados e vendas\n'
              '• Todos os pagamentos e empréstimos\n'
              '• Dados da loja\n'
              '• Sua conta de acesso',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
            ),
            const SizedBox(height: 20),
            const Text(
              'Digite EXCLUIR para confirmar:',
              style: TextStyle(
                  color: Color(0xFFF1F5F9), fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: confirmController,
              autofocus: true,
              style: const TextStyle(color: Color(0xFFF1F5F9)),
              decoration: InputDecoration(
                hintText: 'EXCLUIR',
                hintStyle: const TextStyle(color: Color(0xFF475569)),
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF334155)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF334155)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: Color(0xFFEF4444), width: 2),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: excluindo ? null : () => Navigator.pop(ctx, false),
            child: const Text('Cancelar',
                style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              minimumSize: Size.zero,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: (confirmController.text == 'EXCLUIR' && !excluindo)
                ? () async {
                    setState(() => excluindo = true);
                    Navigator.pop(ctx, true);
                  }
                : null,
            child: excluindo
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Excluir tudo'),
          ),
        ],
      ),
    ),
  );

  confirmController.dispose();

  if (confirmado != true || !context.mounted) return;

  final ok = await ref.read(authControllerProvider.notifier).deleteAccount();

  if (!context.mounted) return;

  if (ok) {
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Erro ao excluir conta. Tente novamente.'),
        backgroundColor: Color(0xFFEF4444),
      ),
    );
  }
}

class LojaScreen extends ConsumerStatefulWidget {
  const LojaScreen({super.key});

  @override
  ConsumerState<LojaScreen> createState() => _LojaScreenState();
}

class _LojaScreenState extends ConsumerState<LojaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _enderecoController = TextEditingController();
  bool _camposInicializados = false;
  bool _salvando = false;

  @override
  void dispose() {
    _nomeController.dispose();
    _telefoneController.dispose();
    _enderecoController.dispose();
    super.dispose();
  }

  Future<void> _salvarLoja() async {
    if (!_formKey.currentState!.validate()) return;
    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() => _salvando = true);

    try {
      final repository = ref.read(lojaRepositoryProvider);
      await repository.salvarLoja(
        Loja(
          id: '',
          userId: currentUser.id,
          nome: _nomeController.text.trim(),
          telefone: _telefoneController.text.trim().isEmpty
              ? null
              : _telefoneController.text.trim(),
          endereco: _enderecoController.text.trim().isEmpty
              ? null
              : _enderecoController.text.trim(),
          createdAt: DateTime.now(),
        ),
      );

      final _ = ref.refresh(lojaProfileProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dados da loja salvos com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar loja: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _salvando = false);
      }
    }
  }

  void _inicializarCampos(Loja? loja) {
    if (_camposInicializados) return;
    _camposInicializados = true;
    _nomeController.text = loja?.nome ?? '';
    _telefoneController.text = loja?.telefone ?? '';
    _enderecoController.text = loja?.endereco ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lojaAsync = ref.watch(lojaProfileProvider);

    lojaAsync.whenData((loja) => _inicializarCampos(loja));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dados da Loja'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: lojaAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Text('Erro ao carregar os dados da loja: $error'),
            ),
            data: (loja) => SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cadastro da sua loja',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Informe o nome do estabelecimento que aparecerá nas mensagens e comprovantes.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 24),
                    _cardPlano(theme, loja?.isPremium ?? false),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _nomeController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do Estabelecimento',
                        prefixIcon: Icon(Icons.storefront_rounded),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Informe o nome da sua loja.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _telefoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefone da Loja (opcional)',
                        prefixIcon: Icon(Icons.phone_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _enderecoController,
                      keyboardType: TextInputType.streetAddress,
                      decoration: const InputDecoration(
                        labelText: 'Endereço da Loja (opcional)',
                        prefixIcon: Icon(Icons.location_on_rounded),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _salvando ? null : _salvarLoja,
                      child: _salvando
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text('Salvar Loja'),
                    ),
                    const SizedBox(height: 48),
                    const Divider(color: Color(0xFF334155)),
                    const SizedBox(height: 24),
                    Text(
                      'Informações Legais',
                      style: theme.textTheme.titleLarge?.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    _linkLegal(
                      context,
                      Icons.privacy_tip_outlined,
                      'Política de Privacidade',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const PrivacidadeScreen())),
                    ),
                    const SizedBox(height: 8),
                    _linkLegal(
                      context,
                      Icons.gavel_rounded,
                      'Termos de Uso',
                      () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const TermosUsoScreen())),
                    ),
                    const SizedBox(height: 32),
                    const Divider(color: Color(0xFF334155)),
                    const SizedBox(height: 24),
                    Text(
                      'Zona de Perigo',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: const Color(0xFFEF4444),
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'A exclusão de conta remove permanentemente todos os seus dados, clientes, fiados e empréstimos. Esta ação não pode ser desfeita.',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.delete_forever_rounded,
                          color: Color(0xFFEF4444)),
                      label: const Text('Excluir minha conta',
                          style: TextStyle(color: Color(0xFFEF4444))),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: const BorderSide(color: Color(0xFFEF4444)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => confirmarExclusaoConta(context, ref),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardPlano(ThemeData theme, bool isPremium) {
    final cor = isPremium ? const Color(0xFFF59E0B) : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isPremium
                      ? Icons.workspace_premium_rounded
                      : Icons.card_giftcard_rounded,
                  color: cor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isPremium ? 'Plano Premium' : 'Plano Gratuito',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 16,
                        color: const Color(0xFFF1F5F9),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPremium
                          ? 'Clientes ilimitados e relatórios em PDF liberados.'
                          : 'Até ${AppConfig.limiteClientesGratis} clientes, sem relatórios em PDF.',
                      style: const TextStyle(
                          color: Color(0xFF94A3B8), fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (isPremium)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'ATIVO',
                    style: TextStyle(
                        color: cor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11),
                  ),
                ),
            ],
          ),
          if (!isPremium) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.workspace_premium_rounded, size: 18),
              label: const Text('Conhecer o Premium'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => mostrarUpgradeDialog(
                context,
                titulo: 'Desbloqueie o Premium',
                descricao:
                    'Cadastre clientes ilimitados e gere relatórios em PDF das suas contas a receber.',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linkLegal(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF94A3B8)),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
                decoration: TextDecoration.underline,
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: Color(0xFF475569)),
          ],
        ),
      ),
    );
  }
}
