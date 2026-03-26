import 'package:flutter/material.dart';
import '../models/audit_log.dart';
import '../repositories/audit_log_repository.dart';

class TelaAuditoria extends StatefulWidget {
  const TelaAuditoria({super.key});

  @override
  State<TelaAuditoria> createState() => _TelaAuditoriaState();
}

class _TelaAuditoriaState extends State<TelaAuditoria> {
  late final AuditLogRepository _repository;
  String? _filtroTabela; // null = todos
  late Future<List<AuditLog>> _future;

  static const _tabelasFiltro = [
    (label: 'Todos', valor: null),
    (label: 'Usuários', valor: 'usuarios'),
    (label: 'Lojas', valor: 'lojas'),
  ];

  @override
  void initState() {
    super.initState();
    _repository = AuditLogRepository();
    _carregar();
  }

  void _carregar() {
    setState(() {
      _future = _repository.buscarLogs(tabela: _filtroTabela);
    });
  }

  Color _corOperacao(String op) {
    return switch (op) {
      'INSERT' => Colors.green,
      'UPDATE' => Colors.orange,
      'DELETE' => Colors.red,
      _ => Colors.grey,
    };
  }

  IconData _iconeOperacao(String op) {
    return switch (op) {
      'INSERT' => Icons.add_circle_outline,
      'UPDATE' => Icons.edit_outlined,
      'DELETE' => Icons.delete_outline,
      _ => Icons.help_outline,
    };
  }

  /// Remove chaves sensíveis antes de exibir
  Map<String, dynamic> _sanitizar(Map<String, dynamic> dados) {
    return Map.of(dados)..remove('senha_hash');
  }

  Widget _jsonContainer(Map<String, dynamic>? dados, Color cor, String titulo) {
    if (dados == null) return const SizedBox.shrink();
    final sanitizado = _sanitizar(dados);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cor.withAlpha(25),
        border: Border.all(color: cor.withAlpha(80)),
        borderRadius: BorderRadius.circular(6),
      ),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: cor,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          ...sanitizado.entries.map(
            (e) => Text(
              '${e.key}: ${e.value}',
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Auditoria'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar',
            onPressed: _carregar,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filtros
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 8,
              children: _tabelasFiltro.map((f) {
                final selecionado = _filtroTabela == f.valor;
                return FilterChip(
                  label: Text(f.label),
                  selected: selecionado,
                  onSelected: (_) {
                    _filtroTabela = f.valor;
                    _carregar();
                  },
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          // Lista
          Expanded(
            child: FutureBuilder<List<AuditLog>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Erro ao carregar registros:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final logs = snapshot.data ?? [];
                if (logs.isEmpty) {
                  return const Center(
                    child: Text('Nenhum registro de auditoria encontrado.'),
                  );
                }
                return ListView.builder(
                  itemCount: logs.length,
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final cor = _corOperacao(log.operacao);
                    final icone = _iconeOperacao(log.operacao);
                    return ExpansionTile(
                      leading: CircleAvatar(
                        backgroundColor: cor.withAlpha(40),
                        child: Icon(icone, color: cor, size: 20),
                      ),
                      title: Text(
                        '${log.tabela} — ${log.operacao}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      subtitle: Text(
                        'ID: ${log.idRegistro.substring(0, 8)}…  '
                        '${_formatarData(log.criadoEm)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _jsonContainer(
                                log.dadosAntigos,
                                Colors.red,
                                'Antes',
                              ),
                              _jsonContainer(
                                log.dadosNovos,
                                Colors.green,
                                'Depois',
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatarData(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}
