import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/venda_repository.dart';
import '../domain/venda.dart';
import '../../clientes/presentation/clientes_controller.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import 'package:uuid/uuid.dart';

/// Provedor reativo que busca a lista de vendas associadas a um [clienteId].
/// Graças ao .family, o Riverpod gerencia o cache das vendas de cada cliente de forma isolada.
final vendasDoClienteProvider = FutureProvider.family<List<Venda>, String>((ref, clienteId) async {
  final repository = ref.watch(vendaRepositoryProvider);
  return repository.listarVendasDoCliente(clienteId);
});

/// Controlador responsável pelo estado de lançamento de novas vendas de fiado.
class VendasController extends StateNotifier<AsyncValue<void>> {
  final VendaRepository _repository;
  final Ref _ref;

  VendasController(this._repository, this._ref) : super(const AsyncValue.data(null));

  /// Registra uma nova venda de fiado para um cliente.
  /// 
  /// Ao salvar com sucesso, força a invalidação do cache de vendas daquele cliente
  /// e também recarrega a lista de clientes geral para atualizar os saldos devedores no dashboard.
  /// 
  /// [percentualJuros] é opcional (padrão 0 para sem juros)
  /// [saldoDevedor] deve ser passado com juros já inclusos (se houver)
  Future<bool> lancarNovaVenda({
    required String clienteId,
    required String descricao,
    required int quantidade,
    required double valorTotal,
    required double saldoDevedor,
    required DateTime vencimento,
    double percentualJuros = 0,
  }) async {
    state = const AsyncValue.loading();
    try {
      final novaVenda = Venda(
        id: '', // Auto-gerado
        clienteId: clienteId,
        descricao: descricao,
        quantidade: quantidade,
        valorTotal: valorTotal,
        saldoDevedor: saldoDevedor, // Já com juros inclusos
        percentualJuros: percentualJuros,
        tipoPagamento: TipoPagamento.fiado,
        status: StatusVenda.aberta,
        dataVencimento: vencimento,
        createdAt: DateTime.now(),
      );

      await _repository.registrarVenda(novaVenda);
      
      // Invalida o provedor de vendas do cliente para forçar o recarregamento dos dados na tela de detalhes
      _ref.invalidate(vendasDoClienteProvider(clienteId));
      
      // Força a atualização da lista geral de clientes (para recalcular o saldo acumulado no dashboard)
      _ref.read(clientesControllerProvider.notifier).carregarClientes();
      
      // Recarrega as estatísticas do dashboard (total de vendas vencidas)
      _ref.read(totalVendasVencidasProvider.notifier).recarregar();

      state = const AsyncValue.data(null);
      return true;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      return false;
    }
  }

  /// Registra uma nova venda aplicando crédito do cliente.
  /// 
  /// Similar a [lancarNovaVenda], mas recebe o saldo final já calculado
  /// pela Stored Procedure (que já subtraiu o crédito) e registra o creditoUtilizado.
  Future<bool> lancarNovaVendaComCredito({
    required String clienteId,
    required String descricao,
    required int quantidade,
    required double valorTotal,
    required double saldoDevedorFinal,
    required double creditoUtilizado,
    required String statusVenda,
    required DateTime vencimento,
    double percentualJuros = 0,
  }) async {
    state = const AsyncValue.loading();
    try {
      final status = statusVenda == 'paga' ? StatusVenda.paga : StatusVenda.aberta;
      
      final novaVenda = Venda(
        id: '',
        clienteId: clienteId,
        descricao: descricao,
        quantidade: quantidade,
        valorTotal: valorTotal,
        saldoDevedor: saldoDevedorFinal,
        creditoUtilizado: creditoUtilizado,
        percentualJuros: percentualJuros,
        tipoPagamento: TipoPagamento.fiado,
        status: status,
        dataVencimento: vencimento,
        createdAt: DateTime.now(),
      );

      await _repository.registrarVendaComCredito(
        venda: novaVenda,
        saldoDevedorFinal: saldoDevedorFinal,
        creditoUtilizado: creditoUtilizado,
        statusVenda: statusVenda,
      );
      
      // Invalida os provedores para forçar recarregamento
      _ref.invalidate(vendasDoClienteProvider(clienteId));
      _ref.read(clientesControllerProvider.notifier).carregarClientes();
      _ref.read(totalVendasVencidasProvider.notifier).recarregar();

      state = const AsyncValue.data(null);
      return true;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      return false;
    }
  }

  /// Registra uma venda parcelada.
  /// 
  /// Cria N vendas (uma por parcela) com o mesmo [vendaParceladaId].
  /// Divide o valor igualmente entre as parcelas, colocando a dízima na primeira parcela.
  /// Vencimentos são escalonados a cada 30 dias.
  Future<bool> lancarVendaParcelada({
    required String clienteId,
    required String descricao,
    required int quantidade,
    required double valorTotal,
    required double saldoDevedorComJuros,
    required DateTime vencimento,
    required int totalParcelas,
    double percentualJuros = 0,
  }) async {
    state = const AsyncValue.loading();
    try {
      // Gerar UUID comum para vincular as parcelas
      const uuid = Uuid();
      final vendaParceladaId = uuid.v4();

      // Calcular divisão de parcelas
      final valorBase = (saldoDevedorComJuros ~/ totalParcelas).toDouble();
      final resto = saldoDevedorComJuros - (valorBase * totalParcelas);
      
      final parcelas = List<double>.filled(totalParcelas, valorBase);
      parcelas[0] += resto; // Primeira parcela leva a dízima

      // Criar e registrar cada parcela
      for (int i = 0; i < totalParcelas; i++) {
        final vendaParcela = Venda(
          id: '', // Auto-gerado
          clienteId: clienteId,
          descricao: descricao,
          quantidade: quantidade,
          valorTotal: valorTotal / totalParcelas, // Valor base (sem juros aplicados ainda)
          saldoDevedor: parcelas[i], // Valor com juros, já dividido
          percentualJuros: percentualJuros,
          tipoPagamento: TipoPagamento.fiado,
          status: StatusVenda.aberta,
          dataVencimento: vencimento.add(Duration(days: 30 * i)),
          createdAt: DateTime.now(),
          numeroParcela: i + 1,
          totalParcelas: totalParcelas,
          vendaParceladaId: vendaParceladaId,
        );

        await _repository.registrarVenda(vendaParcela);
      }
      
      // Invalida o provedor de vendas do cliente para forçar o recarregamento dos dados
      _ref.invalidate(vendasDoClienteProvider(clienteId));
      
      // Força a atualização da lista geral de clientes
      _ref.read(clientesControllerProvider.notifier).carregarClientes();
      
      // Recarrega as estatísticas do dashboard
      _ref.read(totalVendasVencidasProvider.notifier).recarregar();

      state = const AsyncValue.data(null);
      return true;
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
      return false;
    }
  }
}

/// Provedor do controlador para a funcionalidade de lançamento de vendas.
final vendasControllerProvider = StateNotifierProvider<VendasController, AsyncValue<void>>((ref) {
  final repository = ref.watch(vendaRepositoryProvider);
  return VendasController(repository, ref);
});
