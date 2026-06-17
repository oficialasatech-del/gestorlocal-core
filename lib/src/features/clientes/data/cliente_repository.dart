import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/cliente.dart';

/// Repositório que gerencia as operações de dados de Clientes no Supabase.
class ClienteRepository {
  final SupabaseClient _supabase;

  ClienteRepository(this._supabase);

  static const int tamanhoPagina = 20;

  /// Retorna uma página de clientes ativos com seus saldos devedores.
  Future<List<Map<String, dynamic>>> listarClientesComSaldo({
    int pagina = 0,
  }) async {
    try {
      final from = pagina * tamanhoPagina;
      final to = from + tamanhoPagina - 1;
      final response = await _supabase
          .from('clientes')
          .select(
              '*, vendas(saldo_devedor, data_vencimento), emprestimos(valor_principal_atual, juros_ciclo_atual, data_vencimento, status)')
          .eq('status', 'ativo')
          .order('nome', ascending: true)
          .range(from, to);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      throw Exception('Erro ao buscar clientes no Supabase: $e');
    }
  }

  /// Salva um novo cliente na tabela do Supabase.
  Future<Cliente> cadastrarCliente(Cliente cliente) async {
    try {
      final response = await _supabase
          .from('clientes')
          .insert(cliente.toJson())
          .select()
          .single();

      return Cliente.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao cadastrar cliente no Supabase: $e');
    }
  }

  /// Atualiza um cliente existente.
  Future<Cliente> atualizarCliente(Cliente cliente) async {
    try {
      final response = await _supabase
          .from('clientes')
          .update({
            'nome': cliente.nome,
            'telefone': cliente.telefone,
            'telefone_secundario': cliente.telefoneAlternativo,
            'email': cliente.email,
            'endereco': cliente.endereco,
            'status': cliente.status,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', cliente.id)
          .select()
          .single();

      return Cliente.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao atualizar cliente no Supabase: $e');
    }
  }

  /// Deleta um cliente permanentemente (hard delete).
  Future<void> deletarClientePermanentemente(String clienteId) async {
    try {
      await _supabase
          .from('clientes')
          .delete()
          .eq('id', clienteId);
    } catch (e) {
      throw Exception('Erro ao deletar cliente no Supabase: $e');
    }
  }

  /// Arquiva um cliente (soft delete) mantendo o histórico.
  Future<Cliente> arquivarCliente(String clienteId) async {
    try {
      final response = await _supabase
          .from('clientes')
          .update({
            'status': 'arquivado',
            'deleted_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', clienteId)
          .select()
          .single();

      return Cliente.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao arquivar cliente no Supabase: $e');
    }
  }

  /// Recupera um cliente arquivado.
  Future<Cliente> recuperarClienteArquivado(String clienteId) async {
    try {
      final response = await _supabase
          .from('clientes')
          .update({
            'status': 'ativo',
            'deleted_at': null,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', clienteId)
          .select()
          .single();

      return Cliente.fromJson(response);
    } catch (e) {
      throw Exception('Erro ao recuperar cliente no Supabase: $e');
    }
  }

  Future<void> atualizarSaldoCredito({
    required String clienteId,
    required double saldoCredito,
  }) async {
    try {
      await _supabase
          .from('clientes')
          .update({
            'saldo_credito': saldoCredito,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', clienteId);
    } catch (e) {
      throw Exception('Erro ao atualizar saldo de crédito do cliente no Supabase: $e');
    }
  }

  Future<List<Map<String, dynamic>>> listarClientesArquivados() async {
    try {
      final response = await _supabase
          .from('clientes')
          .select('id, nome, telefone, telefone_secundario, email, endereco, saldo_credito, status, deleted_at, vendas(saldo_devedor)')
          .eq('status', 'arquivado')
          .order('nome', ascending: true);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      throw Exception('Erro ao buscar clientes arquivados: $e');
    }
  }

  Future<List<Cliente>> listarTodosClientes() async {
    try {
      final response = await _supabase
          .from('clientes')
          .select()
          .order('nome', ascending: true);

      return (response as List).map((json) => Cliente.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Erro ao buscar todos os clientes: $e');
    }
  }
}

/// Provedor Riverpod para a instância do ClienteRepository.
final clienteRepositoryProvider = Provider<ClienteRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return ClienteRepository(supabase);
});
