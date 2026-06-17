import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/emprestimo.dart';

/// Repositório que gerencia as operações de dados de Empréstimos no Supabase.
class EmprestimoRepository {
  final SupabaseClient _supabase;

  EmprestimoRepository(this._supabase);

  /// Lista todos os empréstimos de um cliente, mais recentes primeiro.
  Future<List<Emprestimo>> listarEmprestimosDoCliente(String clienteId) async {
    try {
      final response = await _supabase
          .from('emprestimos')
          .select()
          .eq('cliente_id', clienteId)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => Emprestimo.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Erro ao buscar empréstimos do cliente no Supabase: $e');
    }
  }

  /// Registra um novo empréstimo via stored procedure `registrar_emprestimo`.
  Future<Map<String, dynamic>> registrarEmprestimo({
    required String clienteId,
    required String descricao,
    required double valorPrincipal,
    required double percentualJuros,
    required DateTime dataVencimento,
  }) async {
    try {
      final response = await _supabase.rpc(
        'registrar_emprestimo',
        params: {
          'p_cliente_id': clienteId,
          'p_descricao': descricao,
          'p_valor_principal': valorPrincipal,
          'p_percentual_juros': percentualJuros,
          'p_data_vencimento':
              dataVencimento.toIso8601String().substring(0, 10),
        },
      );

      return Map<String, dynamic>.from(response as Map);
    } on PostgrestException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      throw Exception('Erro ao registrar empréstimo: $e');
    }
  }

  /// Processa o recebimento de um empréstimo via stored procedure `receber_emprestimo`.
  Future<Map<String, dynamic>> receberEmprestimo({
    required String emprestimoId,
    required TipoRecebimentoEmprestimo tipo,
    double valorAbatimentoPrincipal = 0,
  }) async {
    try {
      final response = await _supabase.rpc(
        'receber_emprestimo',
        params: {
          'p_emprestimo_id': emprestimoId,
          'p_tipo': tipo.valorSql,
          'p_valor_abatimento_principal': valorAbatimentoPrincipal,
        },
      );

      return Map<String, dynamic>.from(response as Map);
    } on PostgrestException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      throw Exception('Erro ao processar recebimento do empréstimo: $e');
    }
  }

  /// Cancela (deleta) um empréstimo lançado por engano.
  Future<void> cancelarEmprestimo(String emprestimoId) async {
    try {
      await _supabase.from('emprestimos').delete().eq('id', emprestimoId);
    } catch (e) {
      throw Exception('Erro ao cancelar empréstimo no Supabase: $e');
    }
  }
}

/// Provedor Riverpod para a instância do EmprestimoRepository.
final emprestimoRepositoryProvider = Provider<EmprestimoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return EmprestimoRepository(supabase);
});
