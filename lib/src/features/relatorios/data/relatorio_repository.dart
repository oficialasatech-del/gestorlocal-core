import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/relatorio_data.dart';

class RelatorioRepository {
  final SupabaseClient _supabase;

  RelatorioRepository(this._supabase);

  Future<RelatorioData> gerarRelatorio({
    required String nomeLoja,
    required FiltroRelatorio filtro,
  }) async {
    final desde = filtro.dataInicio.toIso8601String();
    final hoje = DateTime.now();
    final hojeStr =
        '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}-${hoje.day.toString().padLeft(2, '0')}';

    final vendasResp = await _supabase
        .from('vendas')
        .select(
            'saldo_devedor, valor_total, descricao, data_vencimento, clientes(nome)')
        .neq('status', 'paga')
        .gt('saldo_devedor', 0)
        .eq('tipo_pagamento', 'fiado')
        .gte('created_at', desde)
        .order('data_vencimento', ascending: true);

    final emprestimosResp = await _supabase
        .from('emprestimos')
        .select(
            'valor_principal_atual, juros_ciclo_atual, descricao, data_vencimento, ciclo_atual, clientes(nome)')
        .eq('status', 'aberto')
        .gte('created_at', desde)
        .order('data_vencimento', ascending: true);

    final fiados = (vendasResp as List).map((v) {
      final vencStr = v['data_vencimento'] as String;
      return RelatorioItemFiado(
        clienteNome:
            (v['clientes'] as Map<String, dynamic>?)?['nome'] as String? ?? '-',
        descricao: v['descricao'] as String,
        valorTotal: (v['valor_total'] as num).toDouble(),
        saldoDevedor: (v['saldo_devedor'] as num).toDouble(),
        dataVencimento: DateTime.parse(vencStr),
        estaVencido: vencStr.compareTo(hojeStr) < 0,
      );
    }).toList();

    final emprestimos = (emprestimosResp as List).map((e) {
      final vencStr = e['data_vencimento'] as String;
      return RelatorioItemEmprestimo(
        clienteNome:
            (e['clientes'] as Map<String, dynamic>?)?['nome'] as String? ?? '-',
        descricao: e['descricao'] as String,
        valorPrincipalAtual: (e['valor_principal_atual'] as num).toDouble(),
        jurosCicloAtual: (e['juros_ciclo_atual'] as num).toDouble(),
        dataVencimento: DateTime.parse(vencStr),
        cicloAtual: e['ciclo_atual'] as int? ?? 1,
        estaVencido: vencStr.compareTo(hojeStr) < 0,
      );
    }).toList();

    return RelatorioData(
      nomeLoja: nomeLoja,
      filtro: filtro,
      geradoEm: DateTime.now(),
      fiados: fiados,
      emprestimos: emprestimos,
    );
  }
}

final relatorioRepositoryProvider = Provider<RelatorioRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return RelatorioRepository(supabase);
});
