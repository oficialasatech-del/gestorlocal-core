/// Representa o modelo de domínio de um Pagamento no aplicativo.
/// Mapeado diretamente da tabela `pagamentos` do Supabase.
class Pagamento {
  final String id;
  final String clienteId;
  final double valorTotal;
  final double? valorAmortizado;
  final double? valorTrocoCredito;
  final DateTime dataPagamento;
  final DateTime? dataProcessamento;
  final DateTime createdAt;

  Pagamento({
    required this.id,
    required this.clienteId,
    required this.valorTotal,
    this.valorAmortizado,
    this.valorTrocoCredito,
    required this.dataPagamento,
    this.dataProcessamento,
    required this.createdAt,
  });

  /// Converte um JSON do Supabase para o Model de Pagamento.
  factory Pagamento.fromJson(Map<String, dynamic> json) {
    return Pagamento(
      id: json['id'] as String,
      clienteId: json['cliente_id'] as String,
      valorTotal: (json['valor_total'] as num).toDouble(),
      valorAmortizado: json['valor_amortizado'] != null 
          ? (json['valor_amortizado'] as num).toDouble() 
          : null,
      valorTrocoCredito: json['valor_troco_credito'] != null 
          ? (json['valor_troco_credito'] as num).toDouble() 
          : null,
      dataPagamento: DateTime.parse(json['data_pagamento'] as String),
      dataProcessamento: json['data_processamento'] != null 
          ? DateTime.parse(json['data_processamento'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Converte o Model de Pagamento para JSON para inserção no Supabase.
  Map<String, dynamic> toJson() {
    return {
      'cliente_id': clienteId,
      'valor_total': valorTotal,
    };
  }
}

/// Representa a amortização individual resultante da divisão do pagamento em cascata.
/// Mapeia o abatimento de uma venda por um pagamento específico.
class Amortizacao {
  final String id;
  final String pagamentoId;
  final String vendaId;
  final double valorAmortizado;
  final double? valorJuros;
  final DateTime? dataProcessamento;
  final DateTime createdAt;

  Amortizacao({
    required this.id,
    required this.pagamentoId,
    required this.vendaId,
    required this.valorAmortizado,
    this.valorJuros,
    this.dataProcessamento,
    required this.createdAt,
  });

  factory Amortizacao.fromJson(Map<String, dynamic> json) {
    return Amortizacao(
      id: json['id'] as String,
      pagamentoId: json['pagamento_id'] as String,
      vendaId: json['venda_id'] as String,
      valorAmortizado: (json['valor_amortizado'] as num).toDouble(),
      valorJuros: json['valor_juros'] != null 
          ? (json['valor_juros'] as num).toDouble() 
          : null,
      dataProcessamento: json['data_processamento'] != null 
          ? DateTime.parse(json['data_processamento'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
