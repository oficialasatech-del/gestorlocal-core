import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../../core/config/app_config.dart';
import '../../../core/plano/plano_provider.dart';
import '../../../core/plano/upgrade_dialog.dart';
import 'clientes_controller.dart';
import 'cadastrar_cliente_screen.dart';
import 'editar_cliente_screen.dart';
import 'clientes_arquivados_screen.dart';
import '../../vendas/presentation/cliente_detalhe_screen.dart';

class ClientesListScreen extends ConsumerStatefulWidget {
  const ClientesListScreen({super.key});

  @override
  ConsumerState<ClientesListScreen> createState() => _ClientesListScreenState();
}

class _ClientesListScreenState extends ConsumerState<ClientesListScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _filtroNome = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final controller = ref.read(clientesControllerProvider.notifier);
      if (controller.temMais && !controller.carregandoMais) {
        controller.carregarMais();
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<bool?> _mostrarConfirmacao({
    required String titulo,
    required String mensagem,
    required String acaoPositivo,
  }) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: Text(mensagem),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(acaoPositivo),
          ),
        ],
      ),
    );
  }

  /// Abre o cadastro de cliente, aplicando o limite do plano gratuito.
  Future<void> _adicionarCliente() async {
    final isPremium = ref.read(isPremiumProvider);
    if (!isPremium) {
      int total;
      try {
        total = await ref.read(dashboardRepositoryProvider).totalClientes();
      } catch (_) {
        // Falha ao contar: não bloqueia aqui — o trigger no banco é a rede de segurança.
        total = 0;
      }
      if (total >= AppConfig.limiteClientesGratis && mounted) {
        await mostrarUpgradeDialog(
          context,
          titulo: 'Limite do plano gratuito',
          descricao:
              'Você atingiu o limite de ${AppConfig.limiteClientesGratis} clientes do plano gratuito. '
              'Faça upgrade para cadastrar clientes ilimitados.',
        );
        return;
      }
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const CadastrarClienteScreen(),
      ),
    );
  }

  Future<void> _editarCliente(Map<String, dynamic> cliente) async {
    final resultado = await Navigator.of(context).push<bool?>(
      MaterialPageRoute(
        builder: (context) => EditarClienteScreen(
          clienteId: cliente['id'] as String,
          nomeInicial: cliente['nome'] as String,
          telefoneInicial: cliente['telefone'] as String,
          telefoneAlternativoInicial: cliente['telefone_secundario'] as String?,
          emailInicial: cliente['email'] as String?,
          enderecoInicial: cliente['endereco'] as String?,
        ),
      ),
    );

    if (resultado == true) {
      ref.read(clientesControllerProvider.notifier).carregarClientes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cliente atualizado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    }
  }

  Future<void> _arquivarCliente(String clienteId) async {
    final confirmado = await _mostrarConfirmacao(
      titulo: 'Arquivar cliente',
      mensagem: 'Deseja arquivar este cliente? Ele ficará inativo e o histórico será mantido.',
      acaoPositivo: 'Arquivar',
    );

    if (confirmado != true) return;

    final sucesso = await ref.read(clientesControllerProvider.notifier).arquivarCliente(clienteId);
    if (sucesso) {
      await ref.read(clientesControllerProvider.notifier).carregarClientes();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso ? 'Cliente arquivado.' : 'Falha ao arquivar cliente.'),
          backgroundColor: sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _deletarCliente(String clienteId) async {
    final confirmado = await _mostrarConfirmacao(
      titulo: 'Deletar cliente',
      mensagem: 'Esta ação é irreversível. Deseja deletar este cliente permanentemente?',
      acaoPositivo: 'Deletar',
    );

    if (confirmado != true) return;

    final sucesso = await ref.read(clientesControllerProvider.notifier).deletarClientePermanentemente(clienteId);
    if (sucesso) {
      await ref.read(clientesControllerProvider.notifier).carregarClientes();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso ? 'Cliente deletado.' : 'Falha ao deletar cliente.'),
          backgroundColor: sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final estadoClientes = ref.watch(clientesControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus Clientes'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.archive_rounded),
            tooltip: 'Clientes arquivados',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ClientesArquivadosScreen(),
              ),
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
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                ref.read(clientesControllerProvider.notifier).carregarClientes(),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_rounded),
        onPressed: _adicionarCliente,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Barra de Busca
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() => _filtroNome = val.trim().toLowerCase());
                },
                decoration: InputDecoration(
                  hintText: 'Pesquisar cliente pelo nome...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _filtroNome.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _filtroNome = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Lista ou Estados de Carregamento
            Expanded(
              child: estadoClientes.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
                error: (erro, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: Colors.red, size: 64),
                        const SizedBox(height: 16),
                        Text(
                          'Erro de conexão com o banco de dados:\n$erro',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: () => ref
                              .read(clientesControllerProvider.notifier)
                              .carregarClientes(),
                          child: const Text('Tentar Novamente'),
                        )
                      ],
                    ),
                  ),
                ),
                data: (listaClientes) {
                  // Filtrar lista localmente com base na busca
                  final listaFiltrada = listaClientes.where((c) {
                    final nome = (c['nome'] as String).toLowerCase();
                    return nome.contains(_filtroNome);
                  }).toList();

                  if (listaFiltrada.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline_rounded,
                              color: theme.colorScheme.primary.withOpacity(0.3),
                              size: 72),
                          const SizedBox(height: 16),
                          const Text(
                            'Nenhum cliente cadastrado.',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  final notifier = ref.read(clientesControllerProvider.notifier);
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: listaFiltrada.length +
                        (_filtroNome.isEmpty && notifier.temMais ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == listaFiltrada.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final cliente = listaFiltrada[index];
                      final clienteId = cliente['id'] as String;
                      final nome = cliente['nome'] as String;
                      final telefone = cliente['telefone'] as String;

                      // Somar o saldo devedor das vendas associadas recebidas do join do Supabase
                      final vendas = cliente['vendas'] as List? ?? [];
                      final saldoVendas = vendas.fold<double>(
                        0.0,
                        (soma, v) => soma + (v['saldo_devedor'] as num).toDouble(),
                      );

                      // Somar a exposição dos empréstimos em aberto (principal + juros do ciclo)
                      final emprestimos = cliente['emprestimos'] as List? ?? [];
                      final saldoEmprestimos = emprestimos
                          .where((e) => e['status'] == 'aberto')
                          .fold<double>(
                            0.0,
                            (soma, e) =>
                                soma +
                                ((e['valor_principal_atual'] as num?)?.toDouble() ?? 0.0) +
                                ((e['juros_ciclo_atual'] as num?)?.toDouble() ?? 0.0),
                          );

                      final saldoDevedor = saldoVendas + saldoEmprestimos;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => ClienteDetalheScreen(
                                    clienteId: clienteId,
                                    nome: nome,
                                    telefone: telefone,
                                    telefoneAlternativo: cliente['telefone_secundario'] as String?,
                                    email: cliente['email'] as String?,
                                    endereco: cliente['endereco'] as String?,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          nome,
                                          style: theme.textTheme.titleLarge?.copyWith(
                                            fontSize: 16,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          telefone,
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert_rounded),
                                    onSelected: (value) {
                                      switch (value) {
                                        case 'editar':
                                          _editarCliente(cliente);
                                          break;
                                        case 'arquivar':
                                          _arquivarCliente(clienteId);
                                          break;
                                        case 'deletar':
                                          _deletarCliente(clienteId);
                                          break;
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'editar',
                                        child: Text('Editar'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'arquivar',
                                        child: Text('Arquivar'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'deletar',
                                        child: Text('Deletar'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 8),
                                  // Badge de Saldo
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: saldoDevedor > 0
                                          ? theme.colorScheme.error.withOpacity(0.1)
                                          : theme.colorScheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: saldoDevedor > 0
                                            ? theme.colorScheme.error.withOpacity(0.3)
                                            : theme.colorScheme.primary.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      saldoDevedor > 0
                                          ? formatadorMoeda.format(saldoDevedor)
                                          : 'Sem Dívidas',
                                      style: TextStyle(
                                        color: saldoDevedor > 0
                                            ? theme.colorScheme.error
                                            : theme.colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
