import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';

/// Repositório responsável pela comunicação com o Supabase na feature de pagamentos.
class PagamentoRepository {
  final SupabaseClient _supabase;

  PagamentoRepository(this._supabase);

  /// Executa o algoritmo de pagamento em cascata de forma atômica no banco de dados.
  /// 
  /// Dispara a Stored Procedure RPC do Supabase, passando o [clienteId],
  /// o dinheiro recebido e o saldo positivo usado.
  /// Retorna um mapa JSON contendo o ID do pagamento gerado, o saldo restante se houver troco
  /// e o histórico das vendas amortizadas.
  Future<Map<String, dynamic>> registrarPagamentoCascata({
    required String clienteId,
    required double valorDinheiro,
    double valorCredito = 0,
  }) async {
    try {
      final response = await _supabase.rpc(
        'registrar_pagamento_cascata',
        params: {
          'p_cliente_id': clienteId,
          'p_valor_pagamento': valorDinheiro,
          'p_valor_credito': valorCredito,
        },
      );

      return Map<String, dynamic>.from(response as Map);
    } on PostgrestException catch (e) {
      // Mensagem do RAISE EXCEPTION da stored procedure
      throw Exception(e.message);
    } catch (e) {
      throw Exception('Erro inesperado ao processar pagamento: $e');
    }
  }

  /// Busca o histórico de amortizações de uma venda específica
  /// com data de processamento para exibição no histórico
  Future<List<Map<String, dynamic>>> buscarAmortizacoesDaVenda(String vendaId) async {
    try {
      final response = await _supabase
          .from('amortizacoes')
          .select('id, pagamento_id, valor_amortizado, valor_juros, data_processamento, created_at')
          .eq('venda_id', vendaId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      return [];
    }
  }

  /// Calcula o impacto do uso de crédito em uma nova venda
  /// Chama a Stored Procedure usar_credito_na_venda que retorna:
  /// - valor_venda_original: valor original da venda
  /// - credito_utilizado: quanto de crédito foi usado
  /// - saldo_devedor_final: saldo devedor após uso de crédito
  /// - status_venda: 'paga' se crédito cobre tudo, 'aberta' caso contrário
  /// - novo_saldo_credito: saldo de crédito atualizado
  Future<Map<String, dynamic>> usarCreditoNaVenda({
    required String clienteId,
    required double valorVenda,
    required bool usarCredito,
  }) async {
    try {
      final response = await _supabase.rpc(
        'usar_credito_na_venda',
        params: {
          'p_cliente_id': clienteId,
          'p_valor_venda': valorVenda,
          'p_usar_credito': usarCredito,
        },
      );

      return Map<String, dynamic>.from(response as Map);
    } catch (e) {
      throw Exception('Erro ao calcular crédito: $e');
    }
  }
}

/// Provedor Riverpod para instanciar o PagamentoRepository de forma desacoplada.
final pagamentoRepositoryProvider = Provider<PagamentoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return PagamentoRepository(supabase);
});
