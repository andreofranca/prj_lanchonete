import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/audit_log.dart';

class AuditLogRepository {
  final SupabaseClient _supabase;

  AuditLogRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  Future<List<AuditLog>> buscarLogs({
    String? tabela,
    int limite = 100,
  }) async {
    final List<dynamic> dados;

    if (tabela != null) {
      dados = await _supabase
          .from('audit_log')
          .select()
          .eq('tabela', tabela)
          .order('criado_em', ascending: false)
          .limit(limite);
    } else {
      dados = await _supabase
          .from('audit_log')
          .select()
          .order('criado_em', ascending: false)
          .limit(limite);
    }

    return dados
        .map((e) => AuditLog.fromMap(e as Map<String, dynamic>))
        .toList();
  }
}
