import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/loja.dart';

class LojasRepository {
  final SupabaseClient _supabase;

  LojasRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  Stream<List<Loja>> observarLojas() {
    return _supabase.from('lojas').stream(primaryKey: ['id_loja']).map((rows) {
      final lojas = rows.map((row) => Loja.fromMap(row)).toList();
      lojas.sort((a, b) => a.nomeLoja.compareTo(b.nomeLoja));
      return lojas;
    });
  }

  Future<void> criarLoja(Loja loja) async {
    final payload = loja.toMap();
    payload.remove('id_loja');
    await _supabase.from('lojas').insert(payload);
  }

  Future<void> atualizarLoja(Loja loja) async {
    final payload = loja.toMap();
    payload.remove('id_loja');

    await _supabase
        .from('lojas')
        .update(payload)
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
}
