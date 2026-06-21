import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/config/app_config.dart';
import '../../../core/plano/plano_provider.dart';
import '../../../core/plano/upgrade_dialog.dart';
import 'clientes_controller.dart';

class ClientesArquivadosScreen extends ConsumerWidget {
  const ClientesArquivadosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatadorMoeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
    final arquivadosAsync = ref.watch(clientesArquivadosProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes Arquivados'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: arquivadosAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (erro, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: Colors.red, size: 64),
                  const SizedBox(height: 16),
                  Text('Erro ao carregar: $erro',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => ref.refresh(clientesArquivadosProvider),
                    child: const Text('Tentar Novamente'),
                  ),
                ],
              ),
            ),
          ),
          data: (clientes) {
            if (clientes.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.archive_outlined,
                        color: theme.colorScheme.primary.withValues(alpha: 0.3),
                        size: 72),
                    const SizedBox(height: 16),
                    const Text(
                      'Nenhum cliente arquivado.',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: clientes.length,
              itemBuilder: (context, index) {
                final cliente = clientes[index];
                final vendas = cliente['vendas'] as List? ?? [];
                final saldo = vendas.fold<double>(
                  0.0,
                  (acc, v) => acc + (v['saldo_devedor'] as num).toDouble(),
                );

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Ícone arquivado
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF64748B).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(10),
                            child: const Icon(Icons.archive_rounded,
                                color: Color(0xFF64748B), size: 22),
                          ),
                          const SizedBox(width: 12),

                          // Dados do cliente
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cliente['nome'] as String,
                                  style: theme.textTheme.titleLarge
                                      ?.copyWith(fontSize: 15),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  cliente['telefone'] as String,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                if (saldo > 0) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Saldo pendente: ${formatadorMoeda.format(saldo)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFEF4444)),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Botão recuperar
                          TextButton.icon(
                            icon: const Icon(Icons.restore_rounded, size: 18),
                            label: const Text('Recuperar'),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.primary,
                            ),
                            onPressed: () =>
                                _recuperarCliente(context, ref, cliente),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _recuperarCliente(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> cliente,
  ) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Recuperar cliente'),
        content: Text(
            'Deseja reativar "${cliente['nome']}"? Ele voltará a aparecer na lista principal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Recuperar'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;

    bool sucesso = false;
    try {
      sucesso = await ref
          .read(clientesControllerProvider.notifier)
          .recuperarClienteArquivado(cliente['id'] as String);
    } catch (e) {
      if (!context.mounted) return;
      if (isLimiteClientesError(e)) {
        await mostrarUpgradeDialog(
          context,
          titulo: 'Limite do plano gratuito',
          descricao:
              'Reativar este cliente ultrapassaria o limite de ${AppConfig.limiteClientesGratis} '
              'clientes do plano gratuito. Faça upgrade para clientes ilimitados.',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao recuperar cliente.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
      return;
    }

    if (context.mounted) {
      ref.invalidate(clientesArquivadosProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sucesso
              ? '${cliente['nome']} foi reativado.'
              : 'Erro ao recuperar cliente.'),
          backgroundColor:
              sucesso ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }
}
