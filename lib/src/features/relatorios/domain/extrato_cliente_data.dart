import '../../vendas/domain/venda.dart';
import '../../emprestimos/domain/emprestimo.dart';
import '../../movimentacoes/domain/movimentacao.dart';

/// Dados para o "Extrato do Cliente" em PDF: dívidas em aberto + histórico de
/// recebimentos de um único cliente.
class ExtratoClienteData {
  final String nomeLoja;
  final String clienteNome;
  final String clienteTelefone;
  final double saldoCredito;
  final List<Venda> fiados; // fiados em aberto
  final List<Emprestimo> emprestimos; // empréstimos em aberto
  final List<Movimentacao> recebimentos; // histórico (mais recente primeiro)
  final DateTime geradoEm;

  ExtratoClienteData({
    required this.nomeLoja,
    required this.clienteNome,
    required this.clienteTelefone,
    required this.saldoCredito,
    required this.fiados,
    required this.emprestimos,
    required this.recebimentos,
    required this.geradoEm,
  });

  double get totalFiados =>
      fiados.fold(0.0, (s, v) => s + v.saldoDevedor);

  double get totalEmprestimos =>
      emprestimos.fold(0.0, (s, e) => s + e.totalAReceber);

  double get totalGeral => totalFiados + totalEmprestimos;

  bool get semDividas => totalGeral <= 0;
}
