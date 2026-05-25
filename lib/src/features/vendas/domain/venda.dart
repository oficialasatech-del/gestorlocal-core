enum TipoPagamento { aVista, fiado }
enum StatusVenda { aberta, parcial, paga }

/// Representa o modelo de domínio de uma Venda no aplicativo.
/// Mapeado diretamente da tabela `vendas` do Supabase.
class Venda {
  final String id;
  final String clienteId;
  final String descricao;
  final int quantidade;
  final double valorTotal;
  final double saldoDevedor; // Saldo pendente a ser amortizado em cascata
  final double percentualJuros; // Juros simples opcional (0-100)
  final int numeroParcela; // Número da parcela atual (default 1)
  final int totalParcelas; // Total de parcelas (default 1)
  final String? vendaParceladaId; // ID para vincular parcelas
  final double creditoUtilizado; // Quanto de crédito do cliente foi usado nesta venda
  final TipoPagamento tipoPagamento;
  final StatusVenda status;
  final DateTime dataVencimento;
  final DateTime createdAt;

  Venda({
    required this.id,
    required this.clienteId,
    required this.descricao,
    required this.quantidade,
    required this.valorTotal,
    required this.saldoDevedor,
    this.percentualJuros = 0,
    this.numeroParcela = 1,
    this.totalParcelas = 1,
    this.vendaParceladaId,
    this.creditoUtilizado = 0.0,
    required this.tipoPagamento,
    required this.status,
    required this.dataVencimento,
    required this.createdAt,
  });

  /// Calcula o valor total com juros
  double get valorComJuros {
    if (percentualJuros == 0) return valorTotal;
    return valorTotal * (1 + (percentualJuros / 100));
  }

  /// Retorna string formatada da parcela (ex: "Parcela 1/3")
  String get labelParcela {
    if (totalParcelas == 1) return 'Venda Única';
    return 'Parcela $numeroParcela/$totalParcelas';
  }

  /// Converte um JSON do Supabase para o Model de Venda.
  factory Venda.fromJson(Map<String, dynamic> json) {
    return Venda(
      id: json['id'] as String,
      clienteId: json['cliente_id'] as String,
      descricao: json['descricao'] as String,
      quantidade: json['quantidade'] as int,
      valorTotal: (json['valor_total'] as num).toDouble(),
      saldoDevedor: (json['saldo_devedor'] as num).toDouble(),
      percentualJuros: json['percentual_juros'] != null 
          ? (json['percentual_juros'] as num).toDouble() 
          : 0,
      numeroParcela: json['numero_parcela'] as int? ?? 1,
      totalParcelas: json['total_parcelas'] as int? ?? 1,
      vendaParceladaId: json['venda_parcelada_id'] as String?,
      creditoUtilizado: json['credito_utilizado'] != null
          ? (json['credito_utilizado'] as num).toDouble()
          : 0.0,
      tipoPagamento: json['tipo_pagamento'] == 'a_vista' 
          ? TipoPagamento.aVista 
          : TipoPagamento.fiado,
      status: _parseStatus(json['status'] as String),
      dataVencimento: DateTime.parse(json['data_vencimento'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Converte o Model de Venda para JSON para inserção/atualização no Supabase.
  Map<String, dynamic> toJson() {
    return {
      'cliente_id': clienteId,
      'descricao': descricao,
      'quantidade': quantidade,
      'valor_total': valorTotal,
      'saldo_devedor': saldoDevedor,
      'percentual_juros': percentualJuros,
      'numero_parcela': numeroParcela,
      'total_parcelas': totalParcelas,
      'venda_parcelada_id': vendaParceladaId,
      'credito_utilizado': creditoUtilizado,
      'tipo_pagamento': tipoPagamento == TipoPagamento.aVista ? 'a_vista' : 'fiado',
      'status': status.name,
      'data_vencimento': dataVencimento.toIso8601String().substring(0, 10), // Apenas a data YYYY-MM-DD
    };
  }

  static StatusVenda _parseStatus(String statusStr) {
    switch (statusStr) {
      case 'paga':
        return StatusVenda.paga;
      case 'parcial':
        return StatusVenda.parcial;
      case 'aberta':
      default:
        return StatusVenda.aberta;
    }
  }

  /// Retorna uma cópia modificada da Venda para garantir a imutabilidade do estado.
  Venda copyWith({
    String? id,
    String? clienteId,
    String? descricao,
    int? quantidade,
    double? valorTotal,
    double? saldoDevedor,
    double? percentualJuros,
    int? numeroParcela,
    int? totalParcelas,
    String? vendaParceladaId,
    double? creditoUtilizado,
    TipoPagamento? tipoPagamento,
    StatusVenda? status,
    DateTime? dataVencimento,
    DateTime? createdAt,
  }) {
    return Venda(
      id: id ?? this.id,
      clienteId: clienteId ?? this.clienteId,
      descricao: descricao ?? this.descricao,
      quantidade: quantidade ?? this.quantidade,
      valorTotal: valorTotal ?? this.valorTotal,
      saldoDevedor: saldoDevedor ?? this.saldoDevedor,
      percentualJuros: percentualJuros ?? this.percentualJuros,
      numeroParcela: numeroParcela ?? this.numeroParcela,
      totalParcelas: totalParcelas ?? this.totalParcelas,
      vendaParceladaId: vendaParceladaId ?? this.vendaParceladaId,      creditoUtilizado: creditoUtilizado ?? this.creditoUtilizado,      tipoPagamento: tipoPagamento ?? this.tipoPagamento,
      status: status ?? this.status,
      dataVencimento: dataVencimento ?? this.dataVencimento,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
