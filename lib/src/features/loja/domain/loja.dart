class Loja {
  final String id;
  final String userId;
  final String nome;
  final String? telefone;
  final String? endereco;
  final String plano;

  /// Data de expiração do plano premium.
  /// `null` = sem expiração (vitalício/conta de teste). Se a data já passou,
  /// a loja é tratada como gratuita.
  final DateTime? planoExpiraEm;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Loja({
    required this.id,
    required this.userId,
    required this.nome,
    this.telefone,
    this.endereco,
    this.plano = 'gratis',
    this.planoExpiraEm,
    required this.createdAt,
    this.updatedAt,
  });

  /// Indica se a loja tem acesso aos recursos premium no momento.
  ///
  /// Exige `plano == 'premium'` e que o plano não esteja vencido
  /// (`planoExpiraEm` nulo = sem expiração).
  bool get isPremium {
    if (plano != 'premium') return false;
    if (planoExpiraEm == null) return true;
    final hoje = DateTime.now();
    final hojeData = DateTime(hoje.year, hoje.month, hoje.day);
    return !planoExpiraEm!.isBefore(hojeData);
  }

  factory Loja.fromJson(Map<String, dynamic> json) {
    return Loja(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      nome: json['nome'] as String,
      telefone: json['telefone'] as String?,
      endereco: json['endereco'] as String?,
      plano: (json['plano'] as String?) ?? 'gratis',
      planoExpiraEm: json['plano_expira_em'] != null
          ? (json['plano_expira_em'] is DateTime
              ? json['plano_expira_em'] as DateTime
              : DateTime.parse(json['plano_expira_em'] as String))
          : null,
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
