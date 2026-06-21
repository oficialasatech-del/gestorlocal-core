class Loja {
  final String id;
  final String userId;
  final String nome;
  final String? telefone;
  final String? endereco;
  final String plano;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Loja({
    required this.id,
    required this.userId,
    required this.nome,
    this.telefone,
    this.endereco,
    this.plano = 'gratis',
    required this.createdAt,
    this.updatedAt,
  });

  /// Indica se a loja tem acesso aos recursos premium.
  bool get isPremium => plano == 'premium';

  factory Loja.fromJson(Map<String, dynamic> json) {
    return Loja(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      nome: json['nome'] as String,
      telefone: json['telefone'] as String?,
      endereco: json['endereco'] as String?,
      plano: (json['plano'] as String?) ?? 'gratis',
      createdAt: json['created_at'] is DateTime
          ? json['created_at'] as DateTime
          : DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? (json['updated_at'] is DateTime
              ? json['updated_at'] as DateTime
              : DateTime.parse(json['updated_at'] as String))
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'nome': nome,
      if (telefone != null) 'telefone': telefone,
      if (endereco != null) 'endereco': endereco,
    };
  }
}
