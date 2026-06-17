enum StatusEmprestimo { aberto, quitado }

/// Tipo de recebimento de um empréstimo.
/// - [total]: quita principal + juros do ciclo, encerrando o empréstimo.
/// - [juros]: paga apenas os juros; o principal rola por +30 dias com novos juros.
/// - [jurosAbatimento]: paga os juros e abate parte do principal; o restante rola +30 dias.
enum TipoRecebimentoEmprestimo { total, juros, jurosAbatimento }

extension TipoRecebimentoEmprestimoX on TipoRecebimentoEmprestimo {
  /// Valor enviado à stored procedure `receber_emprestimo` (coluna `tipo`).
  String get valorSql {
    switch (this) {
      case TipoRecebimentoEmprestimo.total:
        return 'total';
      case TipoRecebimentoEmprestimo.juros:
        return 'juros';
      case TipoRecebimentoEmprestimo.jurosAbatimento:
        return 'juros_abatimento';
    }
  }
}

/// Modelo de domínio de um Empréstimo.
/// Mapeado diretamente da tabela `emprestimos` do Supabase.
class Emprestimo {
  final String id;
  final String clienteId;
  final String descricao;
  final double valorPrincipalOriginal; // Valor emprestado inicialmente (histórico)
  final double valorPrincipalAtual; // Principal em aberto (reduz com abatimentos)
  final double percentualJuros; // Taxa fixa aplicada a cada ciclo de 30 dias
  final double jurosCicloAtual; // Juros devidos no ciclo corrente
  final DateTime dataVencimento;
  final int cicloAtual;
  final StatusEmprestimo status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Emprestimo({
    required this.id,
    required this.clienteId,
    required this.descricao,
    required this.valorPrincipalOriginal,
    required this.valorPrincipalAtual,
    required this.percentualJuros,
    required this.jurosCicloAtual,
    required this.dataVencimento,
    required this.cicloAtual,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Total a receber agora (principal em aberto + juros do ciclo corrente).
  double get totalAReceber => valorPrincipalAtual + jurosCicloAtual;

  /// Indica se o ciclo atual está vencido (apenas para empréstimos em aberto).
  bool get estaVencido {
    if (status == StatusEmprestimo.quitado) return false;
    final hoje = DateTime.now();
    final hojeData = DateTime(hoje.year, hoje.month, hoje.day);
    final vencData = DateTime(
      dataVencimento.year,
      dataVencimento.month,
      dataVencimento.day,
    );
    return vencData.isBefore(hojeData);
  }

  factory Emprestimo.fromJson(Map<String, dynamic> json) {
    return Emprestimo(
      id: json['id'] as String,
      clienteId: json['cliente_id'] as String,
      descricao: json['descricao'] as String,
      valorPrincipalOriginal: (json['valor_principal_original'] as num).toDouble(),
      valorPrincipalAtual: (json['valor_principal_atual'] as num).toDouble(),
      percentualJuros: (json['percentual_juros'] as num?)?.toDouble() ?? 0,
      jurosCicloAtual: (json['juros_ciclo_atual'] as num?)?.toDouble() ?? 0,
      dataVencimento: DateTime.parse(json['data_vencimento'] as String),
      cicloAtual: json['ciclo_atual'] as int? ?? 1,
      status: _parseStatus(json['status'] as String?),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.parse(json['created_at'] as String),
    );
  }

  static StatusEmprestimo _parseStatus(String? statusStr) {
    switch (statusStr) {
      case 'quitado':
        return StatusEmprestimo.quitado;
      case 'aberto':
      default:
        return StatusEmprestimo.aberto;
    }
  }
}
