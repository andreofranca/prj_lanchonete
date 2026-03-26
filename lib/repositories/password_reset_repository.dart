import 'package:supabase_flutter/supabase_flutter.dart';

class PasswordResetRepository {
  final SupabaseClient _supabase;

  PasswordResetRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  /// Gera um token de reset e retorna-o (requer SUPER_ADMIN via RLS).
  Future<String> gerarToken(String idUsuario) async {
    final token = await _supabase.rpc(
      'fn_gerar_token_reset',
      params: {'p_id_usuario': idUsuario},
    );
    return token as String;
  }

  /// Aplica reset de senha usando token. Retorna true se sucesso.
  Future<bool> aplicarResetComToken({
    required String token,
    required String novaSenha,
  }) async {
    final resultado = await _supabase.rpc(
      'fn_aplicar_reset_senha',
      params: {
        'p_token': token,
        'p_nova_senha': novaSenha,
      },
    );
    return resultado as bool;
  }

  /// Define senha diretamente (requer SUPER_ADMIN via RLS).
  Future<void> definirSenhaDiretamente({
    required String idUsuario,
    required String novaSenha,
  }) async {
    await _supabase.rpc(
      'fn_definir_senha_usuario',
      params: {
        'p_id_usuario': idUsuario,
        'p_nova_senha': novaSenha,
      },
    );
  }
}
