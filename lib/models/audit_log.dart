class AuditLog {
  final String id;
  final String tabela;
  final String operacao;
  final String idRegistro;
  final Map<String, dynamic>? dadosAntigos;
  final Map<String, dynamic>? dadosNovos;
  final DateTime criadoEm;

  const AuditLog({
    required this.id,
    required this.tabela,
    required this.operacao,
    required this.idRegistro,
    this.dadosAntigos,
    this.dadosNovos,
    required this.criadoEm,
  });

  factory AuditLog.fromMap(Map<String, dynamic> map) {
    return AuditLog(
      id: map['id'] as String,
      tabela: map['tabela'] as String,
      operacao: map['operacao'] as String,
      idRegistro: map['id_registro'] as String,
      dadosAntigos: map['dados_antigos'] != null
          ? Map<String, dynamic>.from(map['dados_antigos'] as Map)
          : null,
      dadosNovos: map['dados_novos'] != null
          ? Map<String, dynamic>.from(map['dados_novos'] as Map)
          : null,
      criadoEm: DateTime.parse(map['criado_em'] as String),
    );
  }
}
