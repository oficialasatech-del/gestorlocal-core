import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';

/// Repositório que gerencia dados para o dashboard do aplicativo.
class DashboardRepository {
  final SupabaseClient _supabase;

  DashboardRepository(this._supabase);

  /// Retorna o total de clientes ativos usando HEAD count (sem trafegar linhas).
  Future<int> totalClientes() async {
    try {
      final count = await _supabase
          .from('clientes')
          .count(CountOption.exact)
          .eq('status', 'ativo');
      return count;
    } catch (e) {
      throw Exception('Erro ao buscar total de clientes: $e');
    }
  }

  /// Retorna o total de vendas vencidas usando HEAD count.
  Future<int> totalVendasVencidas() async {
    try {
      final hoje = DateTime.now().toIso8601String().substring(0, 10);
      final count = await _supabase
          .from('vendas')
          .count(CountOption.exact)
          .lt('data_vencimento', hoje)
          .gt('saldo_devedor', 0);
      return count;
    } catch (e) {
      throw Exception('Erro ao buscar total de vendas vencidas: $e');
    }
  }
}

/// Provedor Riverpod para a instância do DashboardRepository.
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return DashboardRepository(supabase);
});
