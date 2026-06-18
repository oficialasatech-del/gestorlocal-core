import 'package:intl/intl.dart';

enum FiltroRelatorio {
  mensal,
  semestral,
  anual;

  String get label {
    switch (this) {
      case FiltroRelatorio.mensal:
        return 'Últimos 30 dias';
      case FiltroRelatorio.semestral:
        return 'Últimos 6 meses';
      case FiltroRelatorio.anual:
        return 'Últimos 12 meses';
    }
  }

  DateTime get dataInicio {
    final now = DateTime.now();
    switch (this) {
      case FiltroRelatorio.mensal:
        return now.subtract(const Duration(days: 30));
      case FiltroRelatorio.semestral:
        return now.subtract(const Duration(days: 180));
      case FiltroRelatorio.anual:
        return now.subtract(const Duration(days: 365));
    }
  }
}

class RelatorioItemFiado {
  final String clienteNome;
  final String descricao;
  final double valorTotal;
  final double saldoDevedor;
  final DateTime dataVencimento;
  final bool estaVencido;

  const RelatorioItemFiado({
    required this.clienteNome,
    required this.descricao,
    required this.valorTotal,
    required this.saldoDevedor,
    required this.dataVencimento,
    required this.estaVencido,
  });

  String get dataVencimentoFormatada =>
      DateFormat('dd/MM/yyyy').format(dataVencimento);
}

class RelatorioItemEmprestimo {
  final String clienteNome;
  final String descricao;
  final double valorPrincipalAtual;
  final double jurosCicloAtual;
  final DateTime dataVencimento;
  final int cicloAtual;
  final bool estaVencido;

  const RelatorioItemEmprestimo({
    required this.clienteNome,
    required this.descricao,
    required this.valorPrincipalAtual,
    required this.jurosCicloAtual,
    required this.dataVencimento,
    required this.cicloAtual,
    required this.estaVencido,
  });

  double get totalAReceber => valorPrincipalAtual + jurosCicloAtual;

  String get dataVencimentoFormatada =>
      DateFormat('dd/MM/yyyy').format(dataVencimento);
}

class RelatorioData {
  final String nomeLoja;
  final FiltroRelatorio filtro;
  final DateTime geradoEm;
  final List<RelatorioItemFiado> fiados;
  final List<RelatorioItemEmprestimo> emprestimos;

  const RelatorioData({
    required this.nomeLoja,
    required this.filtro,
    required this.geradoEm,
    required this.fiados,
    required this.emprestimos,
  });

  double get totalFiados =>
      fiados.fold(0.0, (s, f) => s + f.saldoDevedor);

  double get totalEmprestimos =>
      emprestimos.fold(0.0, (s, e) => s + e.totalAReceber);

  double get totalGeral => totalFiados + totalEmprestimos;

  int get totalVencidos =>
      fiados.where((f) => f.estaVencido).length +
      emprestimos.where((e) => e.estaVencido).length;

  bool get isEmpty => fiados.isEmpty && emprestimos.isEmpty;
}
