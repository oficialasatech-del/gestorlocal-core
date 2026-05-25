/// Representa o modelo de domínio de um Cliente no aplicativo.
/// Mapeado diretamente da tabela `clientes` do Supabase.
class Cliente {
  final String id;
  final String userId; // ID do comerciante dono do registro
  final String nome;
  final String telefone; // Telefone formatado com DDI/DDD para envio de WhatsApp
  final String status; // 'ativo', 'inativo', 'arquivado'
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt; // Soft delete

  Cliente({
    required this.id,
    required this.userId,
    required this.nome,
    required this.telefone,
    this.status = 'ativo',
    required this.createdAt,
    this.updatedAt,
    this.deletedAt,
  });

  /// Converte um JSON do Supabase para o Model de Cliente.
  factory Cliente.fromJson(Map<String, dynamic> json) {
    return Cliente(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      nome: json['nome'] as String,
      telefone: json['telefone'] as String,
      status: json['status'] as String? ?? 'ativo',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : null,
      deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null,
    );
  }

  /// Converte o Model de Cliente para JSON para inserção/atualização no Supabase.
  /// Campos auto-gerados como id e created_at não são incluídos no insert.
  Map<String, dynamic> toJson() {
    return {
      'nome': nome,
      'telefone': telefone,
      'user_id': userId,
      'status': status,
    };
  }

  /// Retorna uma cópia modificada do Cliente para garantir a imutabilidade do estado.
  Cliente copyWith({
    String? id,
    String? userId,
    String? nome,
    String? telefone,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Cliente(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      nome: nome ?? this.nome,
      telefone: telefone ?? this.telefone,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  /// Verifica se o cliente está ativo
  bool get isAtivo => status == 'ativo' && deletedAt == null;

  /// Verifica se o cliente foi arquivado
  bool get isArquivado => status == 'arquivado' || deletedAt != null;
}
