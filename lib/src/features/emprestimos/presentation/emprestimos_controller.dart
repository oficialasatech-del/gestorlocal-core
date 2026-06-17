import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/emprestimo_repository.dart';
import '../domain/emprestimo.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../dashboard/presentation/dashboard_controller.dart';

/// Provedor reativo que busca a lista de empréstimos de um [clienteId].
/// O `.family` isola o cache por cliente, igual ao provider de vendas.
final emprestimosDoClienteProvider =
    FutureProvider.family<List<Emprestimo>, String>((ref, clienteId) async {
  final repository = ref.watch(emprestimoRepositoryProvider);
  return repository.listarEmprestimosDoCliente(clienteId);
});

/// Controlador responsável pelo lançamento e recebimento de empréstimos.
class EmprestimosController extends StateNotifier<AsyncValue<void>> {
  final EmprestimoRepository _repository;
  final Ref _ref;

  EmprestimosController(this._repository, this._ref)
      : super(const AsyncValue.data(null));

  /// Recarrega os dados dependentes após uma operação de empréstimo.
  ///
  /// [invalidarLista] controla se o provider da lista de empréstimos do cliente
  /// é invalidado aqui. No fluxo de *lançamento* passamos `false`: a tela de
  /// detalhe ainda está coberta pela tela de lançamento, e invalidar agora
  /// dispara um refetch que pode resolver durante a animação de pop, causando
  /// "RenderBox was not laid out". Nesse caso a própria ClienteDetalheScreen
  /// invalida a lista após a transição de retorno terminar.
  void _recarregarDependentes(String clienteId, {bool invalidarLista = true}) {
    if (invalidarLista) {
      _ref.invalidate(emprestimosDoClienteProvider(clienteId));
    }
    _ref.read(clientesControllerProvider.notifier).carregarClientes();
    _ref.read(totalVendasVencidasProvider.notifier).recarregar();
  }

  /// Lança um novo empréstimo. Retorna o resumo da SP em caso de sucesso.
  Future<Map<String, dynamic>?> lancarEmprestimo({
    required String clienteId,
    required String descricao,
    required double valorPrincipal,
    required double percentualJuros,
    required DateTime dataVencimento,
  }) async {
    state = const AsyncValue.loading();
    try {
      final resultado = await _repository.registrarEmprestimo(
        clienteId: clienteId,
        descricao: descricao,
        valorPrincipal: valorPrincipal,
        percentualJuros: percentualJuros,
        dataVencimento: dataVencimento,
      );
      // Não invalida a lista aqui: a ClienteDetalheScreen invalida após a
      // transição de retorno da tela de lançamento (evita relayout no meio do pop).
      _recarregarDependentes(clienteId, invalidarLista: false);
      state = const AsyncValue.data(null);
      return resultado;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  /// Processa o recebimento de um empréstimo (total / juros / juros + abatimento).
  /// Retorna o resumo da SP em caso de sucesso.
  Future<Map<String, dynamic>?> receberEmprestimo({
    required String emprestimoId,
    required String clienteId,
    required TipoRecebimentoEmprestimo tipo,
    double valorAbatimentoPrincipal = 0,
  }) async {
    state = const AsyncValue.loading();
    try {
      final resultado = await _repository.receberEmprestimo(
        emprestimoId: emprestimoId,
        tipo: tipo,
        valorAbatimentoPrincipal: valorAbatimentoPrincipal,
      );
      _recarregarDependentes(clienteId);
      state = const AsyncValue.data(null);
      return resultado;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  /// Cancela (deleta) um empréstimo lançado por engano.
  Future<bool> cancelarEmprestimo({
    required String emprestimoId,
    required String clienteId,
  }) async {
    state = const AsyncValue.loading();
    try {
      await _repository.cancelarEmprestimo(emprestimoId);
      _recarregarDependentes(clienteId);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      return false;
    }
  }
}

/// Provedor do controlador de empréstimos.
final emprestimosControllerProvider =
    StateNotifierProvider<EmprestimosController, AsyncValue<void>>((ref) {
  final repository = ref.watch(emprestimoRepositoryProvider);
  return EmprestimosController(repository, ref);
});
