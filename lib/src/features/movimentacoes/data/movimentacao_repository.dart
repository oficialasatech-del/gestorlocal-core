import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';
import '../domain/movimentacao.dart';

/// Busca o histórico de movimentações (pagamentos/abatimentos) das dívidas.
class MovimentacaoRepository {
  final SupabaseClient _supabase;

  MovimentacaoRepository(this._supabase);

  /// Movimentações de um fiado: cada pagamento que abateu esta venda.
  Future<List<Movimentacao>> movimentacoesDaVenda(String vendaId) async {
    try {
      final response = await _supabase
          .from('amortizacoes')
          .select('valor_amortizado, valor_juros, created_at, pagamentos(data_pagamento)')
          .eq('venda_id', vendaId)
          .order('created_at', ascending: false);

      final rows = List<Map<String, dynamic>>.from(response as List);
      return rows.map((r) {
        final abatido = (r['valor_amortizado'] as num?)?.toDouble() ?? 0;
        final juros = (r['valor_juros'] as num?)?.toDouble() ?? 0;
        final pag = r['pagamentos'] as Map<String, dynamic>?;
        final data = pag?['data_pagamento'] != null
            ? DateTime.parse(pag!['data_pagamento'] as String)
            : DateTime.parse(r['created_at'] as String);
        return Movimentacao(
          data: data,
          titulo: 'Pagamento',
          valorEntrou: abatido + juros,
          juros: juros,
        );
      }).toList();
    } catch (e) {
      throw Exception('Erro ao buscar movimentações da venda: $e');
    }
  }

  /// Movimentações de um empréstimo (lançamento, juros, abatimentos, quitação).
  Future<List<Movimentacao>> movimentacoesDoEmprestimo(String emprestimoId) async {
    try {
      final response = await _supabase
          .from('emprestimo_movimentos')
          .select(
              'tipo, valor_juros_pago, valor_principal_abatido, valor_recebido, principal_depois, created_at')
          .eq('emprestimo_id', emprestimoId)
          .order('created_at', ascending: false);

      final rows = List<Map<String, dynamic>>.from(response as List);
      return rows.map((r) {
        return Movimentacao(
          data: DateTime.parse(r['created_at'] as String),
          titulo: _tituloEmprestimo(r['tipo'] as String?),
          valorEntrou: (r['valor_recebido'] as num?)?.toDouble() ?? 0,
          juros: (r['valor_juros_pago'] as num?)?.toDouble() ?? 0,
          saldoApos: (r['principal_depois'] as num?)?.toDouble(),
        );
      }).toList();
    } catch (e) {
      throw Exception('Erro ao buscar movimentações do empréstimo: $e');
    }
  }

  /// Histórico consolidado de recebimentos do cliente (fiado + empréstimos),
  /// usado no extrato em PDF. Ordenado do mais recente para o mais antigo.
  Future<List<Movimentacao>> historicoRecebimentosDoCliente(
      String clienteId) async {
    try {
      final pagsResp = await _supabase
          .from('pagamentos')
          .select('valor_total, data_pagamento')
          .eq('cliente_id', clienteId);

      final empResp = await _supabase
          .from('emprestimo_movimentos')
          .select('valor_recebido, valor_juros_pago, created_at, tipo, emprestimos!inner(cliente_id)')
          .eq('emprestimos.cliente_id', clienteId)
          .gt('valor_recebido', 0);

      final movs = <Movimentacao>[];

      for (final r in List<Map<String, dynamic>>.from(pagsResp as List)) {
        movs.add(Movimentacao(
          data: DateTime.parse(r['data_pagamento'] as String),
          titulo: 'Pagamento de fiado',
          valorEntrou: (r['valor_total'] as num?)?.toDouble() ?? 0,
        ));
      }

      for (final r in List<Map<String, dynamic>>.from(empResp as List)) {
        movs.add(Movimentacao(
          data: DateTime.parse(r['created_at'] as String),
          titulo: _tituloEmprestimo(r['tipo'] as String?),
          valorEntrou: (r['valor_recebido'] as num?)?.toDouble() ?? 0,
          juros: (r['valor_juros_pago'] as num?)?.toDouble() ?? 0,
        ));
      }

      movs.sort((a, b) => b.data.compareTo(a.data));
      return movs;
    } catch (e) {
      throw Exception('Erro ao buscar histórico de recebimentos: $e');
    }
  }

  static String _tituloEmprestimo(String? tipo) {
    switch (tipo) {
      case 'lancamento':
        return 'Empréstimo lançado';
      case 'total':
        return 'Quitação total';
      case 'juros':
        return 'Pagamento de juros';
      case 'juros_abatimento':
        return 'Juros + abatimento';
      default:
        return 'Movimentação';
    }
  }
}

final movimentacaoRepositoryProvider = Provider<MovimentacaoRepository>((ref) {
  return MovimentacaoRepository(ref.watch(supabaseClientProvider));
});

/// Movimentações de um fiado (por id da venda).
final movimentacoesVendaProvider =
    FutureProvider.family<List<Movimentacao>, String>((ref, vendaId) {
  return ref.watch(movimentacaoRepositoryProvider).movimentacoesDaVenda(vendaId);
});

/// Movimentações de um empréstimo (por id).
final movimentacoesEmprestimoProvider =
    FutureProvider.family<List<Movimentacao>, String>((ref, emprestimoId) {
  return ref
      .watch(movimentacaoRepositoryProvider)
      .movimentacoesDoEmprestimo(emprestimoId);
});
