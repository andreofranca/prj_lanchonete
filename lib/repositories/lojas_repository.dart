import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/loja.dart';

class LojasRepository {
  final SupabaseClient _supabase;

  LojasRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  static const _selectLojas =
      'id_loja, nome, endereco_completo, cep, logradouro, numero, complemento, bairro, cidade, uf, latitude, longitude, raio_maximo_km, whatsapp_loja, is_aberta, tipo_frete, valor_frete_base';

  Stream<List<Loja>> observarLojas() {
    return _supabase
        .from('lojas')
        .stream(primaryKey: ['id_loja'])
        .map((rows) {
      final lojas = rows.map((row) => Loja.fromMap(row)).toList();
      lojas.sort((a, b) => a.nome.compareTo(b.nome));
      return lojas;
    });
  }

  Future<void> criarLoja(Loja loja) async {
    await _supabase.from('lojas').insert({
      'nome': loja.nome,
      'nome_loja': loja.nome,
      'endereco_completo': loja.enderecoCompleto,
      'cep': loja.cep,
      'logradouro': loja.logradouro,
      'numero': loja.numero,
      'complemento': loja.complemento,
      'bairro': loja.bairro,
      'cidade': loja.cidade,
      'uf': loja.uf,
      'latitude': loja.latitude,
      'longitude': loja.longitude,
      'raio_maximo_km': loja.raioMaximoKm,
      'whatsapp_loja': loja.whatsappLoja,
      'is_aberta': loja.isAberta,
      'tipo_frete': loja.tipoFrete,
      'tipo_calculo_frete': loja.tipoFrete,
      'valor_frete_base': loja.valorFreteBase,
      'valor_frete_fixo': loja.valorFreteBase,
      'valor_frete_por_km': loja.valorFreteBase,
    });
  }

  Future<void> atualizarLoja(Loja loja) async {
    await _supabase
        .from('lojas')
        .update({
          'nome': loja.nome,
          'nome_loja': loja.nome,
          'endereco_completo': loja.enderecoCompleto,
          'cep': loja.cep,
          'logradouro': loja.logradouro,
          'numero': loja.numero,
          'complemento': loja.complemento,
          'bairro': loja.bairro,
          'cidade': loja.cidade,
          'uf': loja.uf,
          'latitude': loja.latitude,
          'longitude': loja.longitude,
          'raio_maximo_km': loja.raioMaximoKm,
          'whatsapp_loja': loja.whatsappLoja,
          'is_aberta': loja.isAberta,
          'tipo_frete': loja.tipoFrete,
          'tipo_calculo_frete': loja.tipoFrete,
          'valor_frete_base': loja.valorFreteBase,
          'valor_frete_fixo': loja.valorFreteBase,
          'valor_frete_por_km': loja.valorFreteBase,
        })
        .eq('id_loja', loja.idLoja);
  }

  Future<void> alterarStatusAbertura({
    required String idLoja,
    required bool isAberta,
  }) async {
    await _supabase
        .from('lojas')
        .update({'is_aberta': isAberta})
        .eq('id_loja', idLoja);
  }

  Future<Loja?> buscarPorId(String idLoja) async {
    final row = await _supabase
        .from('lojas')
        .select(_selectLojas)
        .eq('id_loja', idLoja)
        .maybeSingle();

    if (row == null) return null;
    return Loja.fromMap(row);
  }
}
