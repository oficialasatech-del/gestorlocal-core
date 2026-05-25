import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'clientes_controller.dart';
import 'cadastrar_cliente_screen.dart';
import '../../vendas/presentation/cliente_detalhe_screen.dart';

class ClientesListScreen extends ConsumerStatefulWidget {
  const ClientesListScreen({super.key});

  @override
  ConsumerState<ClientesListScreen> createState() => _ClientesListScreenState();
}

class _ClientesListScreenState extends ConsumerState<ClientesListScreen> {
  final _searchController = TextEditingController();
  String _filtroNome = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const CadastrarClienteScreen(),
            ),
          );
        },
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

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: listaFiltrada.length,
                    itemBuilder: (context, index) {
                      final cliente = listaFiltrada[index];
                      final clienteId = cliente['id'] as String;
                      final nome = cliente['nome'] as String;
                      final telefone = cliente['telefone'] as String;

                      // Somar o saldo devedor das vendas associadas recebidas do join do Supabase
                      final vendas = cliente['vendas'] as List? ?? [];
                      final saldoDevedor = vendas.fold<double>(
                        0.0,
                        (soma, v) => soma + (v['saldo_devedor'] as num).toDouble(),
                      );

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
                                  const SizedBox(width: 16),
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
