class Loja {
  final String idLoja;
  final String nomeLoja;
  final String? cnpj;
  final String? cep;
  final String? logradouro;
  final String? numero;
  final String? complemento;
  final String? bairro;
  final String? cidade;
  final String? uf;
  final double? latitude;
  final double? longitude;
  final String tipoCalculoFrete;
  final double? valorFreteFixo;
  final double? valorFretePorKm;
  final double raioMaximoKm;
  final String whatsappLoja;
  final String? emailLoja;
  final String? telefoneLoja;
  final bool isAberta;

  const Loja({
    required this.idLoja,
    required this.nomeLoja,
    this.cnpj,
    this.cep,
    this.logradouro,
    this.numero,
    this.complemento,
    this.bairro,
    this.cidade,
    this.uf,
    this.latitude,
    this.longitude,
    required this.tipoCalculoFrete,
    this.valorFreteFixo,
    this.valorFretePorKm,
    required this.raioMaximoKm,
    required this.whatsappLoja,
    this.emailLoja,
    this.telefoneLoja,
    required this.isAberta,
  }) : assert(nomeLoja != ''),
       assert(tipoCalculoFrete == 'FIXO' || tipoCalculoFrete == 'POR_KM'),
       assert(raioMaximoKm > 0),
       assert(whatsappLoja != '');

  Loja copyWith({
    String? idLoja,
    String? nomeLoja,
    String? cnpj,
    String? cep,
    String? logradouro,
    String? numero,
    String? complemento,
    String? bairro,
    String? cidade,
    String? uf,
    double? latitude,
    double? longitude,
    String? tipoCalculoFrete,
    double? valorFreteFixo,
    double? valorFretePorKm,
    double? raioMaximoKm,
    String? whatsappLoja,
    String? emailLoja,
    String? telefoneLoja,
    bool? isAberta,
  }) {
    return Loja(
      idLoja: idLoja ?? this.idLoja,
      nomeLoja: nomeLoja ?? this.nomeLoja,
      cnpj: cnpj ?? this.cnpj,
      cep: cep ?? this.cep,
      logradouro: logradouro ?? this.logradouro,
      numero: numero ?? this.numero,
      complemento: complemento ?? this.complemento,
      bairro: bairro ?? this.bairro,
      cidade: cidade ?? this.cidade,
      uf: uf ?? this.uf,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      tipoCalculoFrete: tipoCalculoFrete ?? this.tipoCalculoFrete,
      valorFreteFixo: valorFreteFixo ?? this.valorFreteFixo,
      valorFretePorKm: valorFretePorKm ?? this.valorFretePorKm,
      raioMaximoKm: raioMaximoKm ?? this.raioMaximoKm,
      whatsappLoja: whatsappLoja ?? this.whatsappLoja,
      emailLoja: emailLoja ?? this.emailLoja,
      telefoneLoja: telefoneLoja ?? this.telefoneLoja,
      isAberta: isAberta ?? this.isAberta,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_loja': idLoja,
      'nome_loja': nomeLoja,
      'cnpj': cnpj,
      'cep': cep,
      'logradouro': logradouro,
      'numero': numero,
      'complemento': complemento,
      'bairro': bairro,
      'cidade': cidade,
      'uf': uf,
      'latitude': latitude,
      'longitude': longitude,
      'tipo_calculo_frete': tipoCalculoFrete,
      'valor_frete_fixo': valorFreteFixo,
      'valor_frete_por_km': valorFretePorKm,
      'raio_maximo_km': raioMaximoKm,
      'whatsapp_loja': whatsappLoja,
      'email_loja': emailLoja,
      'telefone_loja': telefoneLoja,
      'is_aberta': isAberta,
    };
  }

  factory Loja.fromMap(Map<String, dynamic> map) {
    return Loja(
      idLoja: map['id_loja'].toString(),
      nomeLoja: (map['nome_loja'] ?? '') as String,
      cnpj: map['cnpj'] as String?,
      cep: map['cep'] as String?,
      logradouro: map['logradouro'] as String?,
      numero: map['numero'] as String?,
      complemento: map['complemento'] as String?,
      bairro: map['bairro'] as String?,
      cidade: map['cidade'] as String?,
      uf: map['uf'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      tipoCalculoFrete: (map['tipo_calculo_frete'] ?? 'POR_KM') as String,
      valorFreteFixo: (map['valor_frete_fixo'] as num?)?.toDouble(),
      valorFretePorKm: (map['valor_frete_por_km'] as num?)?.toDouble(),
      raioMaximoKm: (map['raio_maximo_km'] as num? ?? 8).toDouble(),
      whatsappLoja: (map['whatsapp_loja'] ?? '') as String,
      emailLoja: map['email_loja'] as String?,
      telefoneLoja: map['telefone_loja'] as String?,
      isAberta: (map['is_aberta'] as bool?) ?? true,
    );
  }
}
