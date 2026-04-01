class Loja {
  final String idLoja;
  final String nome;
  final String enderecoCompleto;
  final String? cep;
  final String? logradouro;
  final String? numero;
  final String? complemento;
  final String? bairro;
  final String? cidade;
  final String? uf;
  final double? latitude;
  final double? longitude;
  final double raioMaximoKm;
  final String whatsappLoja;
  final bool isAberta;
  final String tipoFrete;
  final double valorFreteBase;

  // Compatibilidade temporaria para telas antigas.
  String get nomeLoja => nome;
  String get tipoCalculoFrete => tipoFrete;
  double? get valorFreteFixo => tipoFrete == 'FIXO' ? valorFreteBase : null;
  double? get valorFretePorKm => tipoFrete == 'POR_KM' ? valorFreteBase : null;

  const Loja({
    required this.idLoja,
    required this.nome,
    required this.enderecoCompleto,
    this.cep,
    this.logradouro,
    this.numero,
    this.complemento,
    this.bairro,
    this.cidade,
    this.uf,
    this.latitude,
    this.longitude,
    required this.raioMaximoKm,
    required this.whatsappLoja,
    required this.isAberta,
    required this.tipoFrete,
    required this.valorFreteBase,
  });

  Loja copyWith({
    String? idLoja,
    String? nome,
    String? enderecoCompleto,
    String? cep,
    String? logradouro,
    String? numero,
    String? complemento,
    String? bairro,
    String? cidade,
    String? uf,
    double? latitude,
    double? longitude,
    double? raioMaximoKm,
    String? whatsappLoja,
    bool? isAberta,
    String? tipoFrete,
    double? valorFreteBase,
  }) {
    return Loja(
      idLoja: idLoja ?? this.idLoja,
      nome: nome ?? this.nome,
      enderecoCompleto: enderecoCompleto ?? this.enderecoCompleto,
      cep: cep ?? this.cep,
      logradouro: logradouro ?? this.logradouro,
      numero: numero ?? this.numero,
      complemento: complemento ?? this.complemento,
      bairro: bairro ?? this.bairro,
      cidade: cidade ?? this.cidade,
      uf: uf ?? this.uf,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      raioMaximoKm: raioMaximoKm ?? this.raioMaximoKm,
      whatsappLoja: whatsappLoja ?? this.whatsappLoja,
      isAberta: isAberta ?? this.isAberta,
      tipoFrete: tipoFrete ?? this.tipoFrete,
      valorFreteBase: valorFreteBase ?? this.valorFreteBase,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_loja': idLoja,
      'nome': nome,
      'endereco_completo': enderecoCompleto,
      'cep': cep,
      'logradouro': logradouro,
      'numero': numero,
      'complemento': complemento,
      'bairro': bairro,
      'cidade': cidade,
      'uf': uf,
      'latitude': latitude,
      'longitude': longitude,
      'raio_maximo_km': raioMaximoKm,
      'whatsapp_loja': whatsappLoja,
      'is_aberta': isAberta,
      'tipo_frete': tipoFrete,
      'valor_frete_base': valorFreteBase,
    };
  }

  factory Loja.fromMap(Map<String, dynamic> map) {
    final nome = (map['nome'] ?? map['nome_loja'] ?? 'Loja Nova').toString();
    
    final tipoFreteRaw = (map['tipo_frete'] ?? map['tipo_calculo_frete'] ?? 'FIXO').toString().toUpperCase();
    final tipoFrete = (tipoFreteRaw == 'FIXO' || tipoFreteRaw == 'POR_KM') ? tipoFreteRaw : 'FIXO';

    final valorFreteBase = (map['valor_frete_base'] as num?)?.toDouble() ??
        (tipoFrete == 'FIXO'
            ? (map['valor_frete_fixo'] as num?)?.toDouble()
            : (map['valor_frete_por_km'] as num?)?.toDouble()) ??
        0.0;

    return Loja(
      idLoja: (map['id_loja'] ?? '').toString(),
      nome: nome,
      enderecoCompleto: (map['endereco_completo'] ?? '').toString(),
      cep: map['cep']?.toString(),
      logradouro: map['logradouro']?.toString(),
      numero: map['numero']?.toString(),
      complemento: map['complemento']?.toString(),
      bairro: map['bairro']?.toString(),
      cidade: map['cidade']?.toString(),
      uf: map['uf']?.toString(),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      raioMaximoKm: (map['raio_maximo_km'] as num? ?? 8).toDouble(),
      whatsappLoja: (map['whatsapp_loja'] ?? '').toString(),
      isAberta: (map['is_aberta'] as bool?) ?? false,
      tipoFrete: tipoFrete,
      valorFreteBase: valorFreteBase,
    );
  }
}