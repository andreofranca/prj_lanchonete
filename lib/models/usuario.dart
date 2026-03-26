class Usuario {
  final String idUsuario;
  final String? authUserId;
  final String usuario;
  final String nomeCompleto;
  final String cargo;
  final String? idLoja;
  final String? cpf;
  final String? telefone;
  final String? email;
  final bool isAtivo;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  const Usuario({
    required this.idUsuario,
    this.authUserId,
    required this.usuario,
    required this.nomeCompleto,
    required this.cargo,
    this.idLoja,
    this.cpf,
    this.telefone,
    this.email,
    required this.isAtivo,
    required this.criadoEm,
    required this.atualizadoEm,
  })  : assert(usuario != ''),
        assert(nomeCompleto != ''),
        assert(cargo == 'SUPER_ADMIN' || cargo == 'ADMIN' || cargo == 'FUNCIONARIO');

  Usuario copyWith({
    String? idUsuario,
    String? authUserId,
    String? usuario,
    String? nomeCompleto,
    String? cargo,
    String? idLoja,
    String? cpf,
    String? telefone,
    String? email,
    bool? isAtivo,
    DateTime? criadoEm,
    DateTime? atualizadoEm,
  }) {
    return Usuario(
      idUsuario: idUsuario ?? this.idUsuario,
      authUserId: authUserId ?? this.authUserId,
      usuario: usuario ?? this.usuario,
      nomeCompleto: nomeCompleto ?? this.nomeCompleto,
      cargo: cargo ?? this.cargo,
      idLoja: idLoja ?? this.idLoja,
      cpf: cpf ?? this.cpf,
      telefone: telefone ?? this.telefone,
      email: email ?? this.email,
      isAtivo: isAtivo ?? this.isAtivo,
      criadoEm: criadoEm ?? this.criadoEm,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_usuario': idUsuario,
      'auth_user_id': authUserId,
      'usuario': usuario,
      'nome_completo': nomeCompleto,
      'cargo': cargo,
      'id_loja': idLoja,
      'cpf': cpf,
      'telefone': telefone,
      'email': email,
      'is_ativo': isAtivo,
      'criado_em': criadoEm.toIso8601String(),
      'atualizado_em': atualizadoEm.toIso8601String(),
    };
  }

  factory Usuario.fromMap(Map<String, dynamic> map) {
    return Usuario(
      idUsuario: map['id_usuario'] ?? '',
      authUserId: map['auth_user_id'],
      usuario: map['usuario'] ?? '',
      nomeCompleto: map['nome_completo'] ?? '',
      cargo: map['cargo'] ?? 'FUNCIONARIO',
      idLoja: map['id_loja'],
      cpf: map['cpf'],
      telefone: map['telefone'],
      email: map['email'],
      isAtivo: map['is_ativo'] ?? true,
      criadoEm: map['criado_em'] != null
          ? DateTime.parse(map['criado_em'])
          : DateTime.now(),
      atualizadoEm: map['atualizado_em'] != null
          ? DateTime.parse(map['atualizado_em'])
          : DateTime.now(),
    );
  }
}
