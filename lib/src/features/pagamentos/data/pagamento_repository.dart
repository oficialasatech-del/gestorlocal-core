import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';

/// Repositório responsável pela comunicação com o Supabase na feature de pagamentos.
class PagamentoRepository {
  final SupabaseClient _supabase;

  PagamentoRepository(this._supabase);

  /// Executa o algoritmo de pagamento em cascata de forma atômica no banco de dados.
  /// 
  /// Dispara a Stored Procedure RPC do Supabase, passando o [clienteId] e o [valor] pago.
  /// Retorna um mapa JSON contendo o ID do pagamento gerado, o saldo restante se houver troco
  /// e o histórico das vendas amortizadas.
  Future<Map<String, dynamic>> registrarPagamentoCascata({
    required String clienteId,
    required double valor,
  }) async {
    try {
      print('[DEBUG] Iniciando pagamento em cascata - Cliente: $clienteId, Valor: $valor');
      
      final response = await _supabase.rpc(
        'registrar_pagamento_cascata',
        params: {
          'p_cliente_id': clienteId,
          'p_valor_pagamento': valor,
        },
      );
      
      print('[DEBUG] Resposta RPC recebida: $response');
      print('[DEBUG] Tipo da resposta: ${response.runtimeType}');
      
      // Retorna o resultado parseado da Procedure
      final resultado = Map<String, dynamic>.from(response as Map);
      print('[DEBUG] Resultado parseado: $resultado');
      return resultado;
    } catch (e, stackTrace) {
      print('[ERROR] Erro ao processar pagamento: $e');
      print('[ERROR] StackTrace: $stackTrace');
      throw Exception('Erro ao processar pagamento em cascata no servidor: $e');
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
      print('[ERROR] Erro ao buscar amortizações da venda $vendaId: $e');
      return [];
    }
  }
}

/// Provedor Riverpod para instanciar o PagamentoRepository de forma desacoplada.
final pagamentoRepositoryProvider = Provider<PagamentoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return PagamentoRepository(supabase);
});
