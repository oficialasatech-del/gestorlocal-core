import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/pagamento_repository.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../vendas/presentation/vendas_controller.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Controlador responsável pelo processamento de pagamentos em cascata.
/// 
/// O estado armazena um [AsyncValue] contendo o mapa de resposta da Stored Procedure
/// do Supabase com os detalhes do abatimento (IDs das vendas amortizadas, valores, etc.).
class PagamentosController extends StateNotifier<AsyncValue<Map<String, dynamic>?>> {
  final PagamentoRepository _repository;
  final Ref _ref;

  PagamentosController(this._repository, this._ref) : super(const AsyncValue.data(null));

  /// Dispara a amortização em cascata no banco de dados.
  /// 
  /// Ao concluir, invalida os provedores de estado de vendas do cliente e
  /// recarrega a lista de clientes para manter o dashboard 100% atualizado.
  Future<Map<String, dynamic>?> registrarPagamentoCascata({
    required String clienteId,
    required double valor,
  }) async {
    state = const AsyncValue.loading();
    try {
      print('[PagamentosController] Iniciando pagamento em cascata');
      print('[PagamentosController] clienteId: $clienteId, valor: $valor');
      
      final resultado = await _repository.registrarPagamentoCascata(
        clienteId: clienteId,
        valor: valor,
      );

      print('[PagamentosController] Pagamento processado com sucesso: $resultado');

      // Invalida e força o recarregamento das vendas do cliente afetado
      _ref.invalidate(vendasDoClienteProvider(clienteId));
      
      // Recarrega a lista geral de clientes para recalcular o painel
      _ref.read(clientesControllerProvider.notifier).carregarClientes();
      
      // Recarrega as estatísticas do dashboard (total de vendas vencidas pode ter diminuído)
      _ref.read(totalVendasVencidasProvider.notifier).recarregar();

      state = AsyncValue.data(resultado);
      return resultado;
    } catch (e, stack) {
      print('[PagamentosController] ERRO ao processar pagamento:');
      print('[PagamentosController] Error: $e');
      print('[PagamentosController] Stack: $stack');
      state = AsyncValue.error(e, stack);
      return null;
    }
  }

  /// Limpa o estado após exibir o comprovante/relatório na tela.
  void resetarEstado() {
    state = const AsyncValue.data(null);
  }
}

/// Provedor do controlador de pagamentos.
final pagamentosControllerProvider =
    StateNotifierProvider<PagamentosController, AsyncValue<Map<String, dynamic>?>>((ref) {
  final repository = ref.watch(pagamentoRepositoryProvider);
  return PagamentosController(repository, ref);
});
