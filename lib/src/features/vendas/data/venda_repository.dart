import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/venda.dart';

/// Repositório que gerencia as operações de dados de Vendas no Supabase.
class VendaRepository {
  final SupabaseClient _supabase;

  VendaRepository(this._supabase);

  /// Lista todas as vendas associadas a um determinado [clienteId] ordenadas de forma cronológica.
  Future<List<Venda>> listarVendasDoCliente(String clienteId) async {
    try {
      final response = await _supabase
          .from('vendas')
          .select()
          .eq('cliente_id', clienteId)
          .order('created_at', ascending: false); // Mais recentes primeiro na lista

      return (response as List).map((json) => Venda.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Erro ao buscar vendas do cliente no Supabase: $e');
    }
  }

  /// Registra uma nova venda (fiada ou à vista) para um cliente.
  Future<Venda> registrarVenda(Venda venda) async {
    try {
      final response = await _supabase
          .from('vendas')
          .insert(venda.toJson())
          .select()
          .single();

      return Venda.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao registrar venda no Supabase: $e');
    }
  }

  /// Cancela (deleta) uma venda. Usar apenas para vendas abertas/parciais.
  Future<void> cancelarVenda(String vendaId) async {
    try {
      await _supabase.from('vendas').delete().eq('id', vendaId);
    } catch (e) {
      throw Exception('Erro ao cancelar venda no Supabase: $e');
    }
  }

  /// Edita descrição e/ou data de vencimento de uma venda.
  Future<void> editarVenda({
    required String vendaId,
    required String descricao,
    required DateTime dataVencimento,
  }) async {
    try {
      await _supabase.from('vendas').update({
        'descricao': descricao,
        'data_vencimento': dataVencimento.toIso8601String().substring(0, 10),
      }).eq('id', vendaId);
    } catch (e) {
      throw Exception('Erro ao editar venda no Supabase: $e');
    }
  }

  /// Registra uma nova venda aplicando crédito do cliente se desejado.
  /// 
  /// Recebe os dados calculados pela SP usar_credito_na_venda e cria a venda
  /// com saldo_devedor ajustado e creditoUtilizado registrado.
  Future<Venda> registrarVendaComCredito({
    required Venda venda,
    required double saldoDevedorFinal,
    required double creditoUtilizado,
    required String statusVenda,
  }) async {
    try {
      // Ajustar a venda com os valores calculados
      final vendaAjustada = venda.copyWith(
        saldoDevedor: saldoDevedorFinal,
        creditoUtilizado: creditoUtilizado,
        status: statusVenda == 'paga' ? StatusVenda.paga : StatusVenda.aberta,
      );

      final response = await _supabase
          .from('vendas')
          .insert(vendaAjustada.toJson())
          .select()
          .single();

      return Venda.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao registrar venda com crédito no Supabase: $e');
    }
  }
}

/// Provedor Riverpod para a instância do VendaRepository.
final vendaRepositoryProvider = Provider<VendaRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return VendaRepository(supabase);
});
