/// Representa o modelo de domínio de um Cliente no aplicativo.
/// Mapeado diretamente da tabela `clientes` do Supabase.
class Cliente {
  final String id;
  final String userId; // ID do comerciante dono do registro
  final String nome;
  final String telefone; // Telefone formatado com DDI/DDD para envio de WhatsApp
  final String? telefoneAlternativo;
  final String? email;
  final String? endereco;
  final String status; // 'ativo', 'inativo', 'arquivado'
  final double saldoCredito; // Saldo positivo disponível para usar em novas compras
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt; // Soft delete

  Cliente({
    required this.id,
    required this.userId,
    required this.nome,
    required this.telefone,
    this.telefoneAlternativo,
    this.email,
    this.endereco,
    this.status = 'ativo',
    this.saldoCredito = 0.0,
    required this.createdAt,
    this.updatedAt,
    this.deletedAt,
  });

  /// Converte um JSON do Supabase para o Model de Cliente.
  factory Cliente.fromJson(Map<String, dynamic> json) {
    return Cliente(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      nome: (json['nome'] as String?) ?? '',
      telefone: (json['telefone'] as String?) ?? '',
      telefoneAlternativo: json['telefone_secundario'] as String?,
      email: json['email'] as String?,
      endereco: json['endereco'] as String?,
      status: json['status'] as String? ?? 'ativo',
      saldoCredito: json['saldo_credito'] != null 
          ? (json['saldo_credito'] as num).toDouble()
          : 0.0,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: json['updated_at'] != null ? _parseDateTime(json['updated_at']) : null,
      deletedAt: json['deleted_at'] != null ? _parseDateTime(json['deleted_at']) : null,
    );
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.parse(value);
    }
    throw FormatException('Formato de data inválido: $value');
  }

  /// Converte o Model de Cliente para JSON para inserção/atualização no Supabase.
  /// Campos auto-gerados como id e created_at não são incluídos no insert.
  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{
      'nome': nome,
      'telefone': telefone,
      'user_id': userId,
      'status': status,
      'saldo_credito': saldoCredito,
    };

    if (telefoneAlternativo != null) {
      data['telefone_secundario'] = telefoneAlternativo;
    }
    if (email != null) {
      data['email'] = email;
    }
    if (endereco != null) {
      data['endereco'] = endereco;
    }

    return data;
  }

  /// Retorna uma cópia modificada do Cliente para garantir a imutabilidade do estado.
  Cliente copyWith({
    String? id,
    String? userId,
    String? nome,
    String? telefone,
    String? telefoneAlternativo,
    String? email,
    String? endereco,
    String? status,
    double? saldoCredito,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Cliente(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      nome: nome ?? this.nome,
      telefone: telefone ?? this.telefone,
      telefoneAlternativo: telefoneAlternativo ?? this.telefoneAlternativo,
      email: email ?? this.email,
      endereco: endereco ?? this.endereco,
      status: status ?? this.status,
      saldoCredito: saldoCredito ?? this.saldoCredito,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  /// Verifica se o cliente está ativo
  bool get isAtivo => status == 'ativo' && deletedAt == null;

  /// Verifica se o cliente foi arquivado
  bool get isArquivado => status == 'arquivado' || deletedAt != null;

  /// Verifica se o cliente possui crédito disponível
  bool get temCredito => saldoCredito > 0;
}
