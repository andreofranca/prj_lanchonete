import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/usuario.dart';

class UsuariosRepository {
  final SupabaseClient _supabase;

  UsuariosRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  Stream<List<Usuario>> observarUsuarios({String? idLoja}) {
    var query = _supabase.from('usuarios').stream(primaryKey: ['id_usuario']);
    
    return query.map((rows) {
      final usuarios = rows.map((row) => Usuario.fromMap(row)).toList();
      
      // Se idLoja foi fornecido, filtrar apenas usuários dessa loja ou SUPER_ADMIN
      if (idLoja != null) {
        usuarios.removeWhere((u) => u.cargo != 'SUPER_ADMIN' && u.idLoja != idLoja);
      }
      
      usuarios.sort((a, b) => a.nomeCompleto.compareTo(b.nomeCompleto));
      return usuarios;
    });
  }

  Future<Usuario> criarUsuario(Usuario usuario) async {
    final payload = usuario.toMap();
    payload.remove('id_usuario');
    payload.remove('criado_em');
    payload.remove('atualizado_em');

    final row = await _supabase
        .from('usuarios')
        .insert(payload)
        .select()
        .single();
    return Usuario.fromMap(row);
  }

  Future<void> atualizarUsuario(Usuario usuario) async {
    final payload = usuario.toMap();
    payload.remove('id_usuario');
    payload.remove('criado_em');
    payload.remove('atualizado_em');

    await _supabase
        .from('usuarios')
        .update(payload)
        .eq('id_usuario', usuario.idUsuario);
  }

  Future<void> alterarStatusAtivo({
    required String idUsuario,
    required bool isAtivo,
  }) async {
    await _supabase
        .from('usuarios')
        .update({'is_ativo': isAtivo})
        .eq('id_usuario', idUsuario);
  }
}
