import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ingrediente.dart';

class EstoqueRepository {
  final SupabaseClient _supabase;

  EstoqueRepository({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  Future<String?> _resolverIdLojaAtual() async {
    try {
      final idLoja = await _supabase.rpc('fn_id_loja_atual');
      if (idLoja != null && idLoja.toString().trim().isNotEmpty) {
        return idLoja.toString();
      }
    } catch (_) {
      // fallback abaixo
    }

    try {
      final row = await _supabase
          .from('lojas')
          .select('id_loja')
          .order('criado_em', ascending: true)
          .limit(1)
          .maybeSingle();
      if (row != null && row['id_loja'] != null) {
        return row['id_loja'].toString();
      }
    } catch (_) {
      // ambiente sem tabela lojas
    }

    return null;
  }

  Future<Map<String, dynamic>?> _buscarInsumoPorNome(String nome) async {
    final row = await _supabase
        .from('insumos')
        .select('id_insumo, nome_insumo, unidade_medida, custo_unitario')
        .ilike('nome_insumo', nome)
        .maybeSingle();
    return row;
  }

  Future<String> _upsertInsumo(Ingrediente ingrediente) async {
    final existente = await _buscarInsumoPorNome(ingrediente.nome.trim());
    if (existente != null && existente['id_insumo'] != null) {
      await _supabase
          .from('insumos')
          .update({
            'unidade_medida': ingrediente.unidadeMedida.sigla,
            'custo_unitario': ingrediente.custoUnitario,
            'ativo': true,
          })
          .eq('id_insumo', existente['id_insumo']);
      return existente['id_insumo'].toString();
    }

    final criado = await _supabase
        .from('insumos')
        .insert({
          'nome_insumo': ingrediente.nome,
          'unidade_medida': ingrediente.unidadeMedida.sigla,
          'custo_unitario': ingrediente.custoUnitario,
          'ativo': true,
        })
        .select('id_insumo')
        .single();
    return criado['id_insumo'].toString();
  }

  Future<void> _upsertEstoqueInsumo({
    required String idLoja,
    required String idInsumo,
    required double estoqueAtual,
    required double estoqueMinimo,
  }) async {
    await _supabase.from('estoque_insumos_loja').upsert({
      'id_loja': idLoja,
      'id_insumo': idInsumo,
      'quantidade_atual': estoqueAtual,
      'quantidade_minima': estoqueMinimo,
      'atualizado_em': DateTime.now().toIso8601String(),
    }, onConflict: 'id_loja,id_insumo');
  }

  Future<void> _registrarMovimentacaoERP({
    required String idLoja,
    required String idInsumo,
    required String tipo,
    required double quantidade,
    required double saldoAnterior,
    required double saldoPosterior,
    required String observacao,
    DateTime? dataRegistro,
  }) async {
    await _supabase.from('movimentacao_estoque_loja').insert({
      'id_loja': idLoja,
      'id_insumo': idInsumo,
      'tipo_movimento': tipo,
      'quantidade': quantidade,
      'saldo_anterior': saldoAnterior,
      'saldo_posterior': saldoPosterior,
      'observacao': observacao.trim(),
      'criado_em': (dataRegistro ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<void> _adicionarIngredienteLegado(Ingrediente ingrediente) async {
    final payload = <String, dynamic>{
      'nome': ingrediente.nome,
      'unidade_medida': ingrediente.unidadeMedida.sigla,
      'estoque_atual': ingrediente.estoqueAtual,
      'estoque_minimo': ingrediente.estoqueMinimo,
      'custo_unitario': ingrediente.custoUnitario,
    };

    if (ingrediente.id.isNotEmpty) {
      payload['id'] = ingrediente.id;
    }

    await _supabase.from('ingredientes').insert(payload);
  }

  Future<List<Ingrediente>> _buscarIngredientesLegado() async {
    final response = await _supabase.from('ingredientes').select();

    return (response as List<dynamic>)
        .map((data) => Ingrediente(
              id: data['id'].toString(),
              nome: data['nome'] as String,
              unidadeMedida:
                  UnidadeMedida.fromSigla(data['unidade_medida'] as String),
              estoqueAtual: (data['estoque_atual'] as num? ?? 0).toDouble(),
              estoqueMinimo: (data['estoque_minimo'] as num? ?? 0).toDouble(),
              custoUnitario: (data['custo_unitario'] as num? ?? 0).toDouble(),
            ))
        .toList();
  }

  Stream<List<Ingrediente>> _observarIngredientesLegado() {
    return _supabase
        .from('ingredientes')
        .stream(primaryKey: ['id'])
        .map((rows) => rows
            .map((data) => Ingrediente(
                  id: data['id'].toString(),
                  nome: data['nome'] as String,
                  unidadeMedida:
                      UnidadeMedida.fromSigla(data['unidade_medida'] as String),
                  estoqueAtual:
                      (data['estoque_atual'] as num? ?? 0).toDouble(),
                  estoqueMinimo:
                      (data['estoque_minimo'] as num? ?? 0).toDouble(),
                  custoUnitario:
                      (data['custo_unitario'] as num? ?? 0).toDouble(),
                ))
            .toList());
  }

  Future<void> adicionarIngrediente(Ingrediente ingrediente) async {
    try {
      final idLoja = await _resolverIdLojaAtual();
      if (idLoja == null) {
        throw const PostgrestException(
          message: 'Nao foi possivel resolver a loja atual para estoque ERP.',
        );
      }

      final idInsumo = await _upsertInsumo(ingrediente);
      await _upsertEstoqueInsumo(
        idLoja: idLoja,
        idInsumo: idInsumo,
        estoqueAtual: ingrediente.estoqueAtual,
        estoqueMinimo: ingrediente.estoqueMinimo,
      );
    } catch (_) {
      await _adicionarIngredienteLegado(ingrediente);
    }
  }

  Future<void> adicionarIngredientesEmLote(List<Ingrediente> ingredientes) async {
    if (ingredientes.isEmpty) return;
    for (final ingrediente in ingredientes) {
      await adicionarIngrediente(ingrediente);
    }
  }

  Future<List<Ingrediente>> buscarIngredientes() async {
    try {
      final idLoja = await _resolverIdLojaAtual();
      if (idLoja == null) {
        return _buscarIngredientesLegado();
      }

      final response = await _supabase
          .from('estoque_insumos_loja')
          .select(
            'id_estoque, id_insumo, quantidade_atual, quantidade_minima, '
            'insumos!inner(id_insumo, nome_insumo, unidade_medida, custo_unitario)',
          )
          .eq('id_loja', idLoja);

      return (response as List<dynamic>).map((data) {
        final insumo = (data['insumos'] as Map<String, dynamic>);
        return Ingrediente(
          id: insumo['id_insumo'].toString(),
          nome: (insumo['nome_insumo'] ?? '') as String,
          unidadeMedida:
              UnidadeMedida.fromSigla((insumo['unidade_medida'] ?? 'UN') as String),
          estoqueAtual: (data['quantidade_atual'] as num? ?? 0).toDouble(),
          estoqueMinimo: (data['quantidade_minima'] as num? ?? 0).toDouble(),
          custoUnitario: (insumo['custo_unitario'] as num? ?? 0).toDouble(),
        );
      }).toList();
    } catch (_) {
      return _buscarIngredientesLegado();
    }
  }

  Stream<List<Ingrediente>> observarIngredientes() {
    return Stream.fromFuture(_resolverIdLojaAtual()).asyncExpand((idLoja) {
      if (idLoja == null) {
        return _observarIngredientesLegado();
      }

      return _supabase
          .from('estoque_insumos_loja')
          .stream(primaryKey: ['id_estoque'])
          .eq('id_loja', idLoja)
          .asyncMap((rows) async {
        if (rows.isEmpty) return <Ingrediente>[];

        final idsInsumo = rows
            .map((row) => row['id_insumo'])
            .where((id) => id != null)
            .map((id) => id.toString())
            .toSet()
            .toList();

        final insumosResponse = await _supabase
            .from('insumos')
            .select('id_insumo, nome_insumo, unidade_medida, custo_unitario')
            .inFilter('id_insumo', idsInsumo);

        final insumoPorId = {
          for (final item in (insumosResponse as List<dynamic>))
            item['id_insumo'].toString(): item as Map<String, dynamic>,
        };

        return rows.map((row) {
          final idInsumo = row['id_insumo'].toString();
          final insumo = insumoPorId[idInsumo] ?? const <String, dynamic>{};
          return Ingrediente(
            id: idInsumo,
            nome: (insumo['nome_insumo'] ?? '').toString(),
            unidadeMedida: UnidadeMedida.fromSigla(
              (insumo['unidade_medida'] ?? 'UN').toString(),
            ),
            estoqueAtual: (row['quantidade_atual'] as num? ?? 0).toDouble(),
            estoqueMinimo: (row['quantidade_minima'] as num? ?? 0).toDouble(),
            custoUnitario: (insumo['custo_unitario'] as num? ?? 0).toDouble(),
          );
        }).toList();
      }).handleError((_) {
        return _observarIngredientesLegado();
      });
    });
  }

  Future<void> registrarEntradaEstoque({
    required Ingrediente ingrediente,
    required double quantidadeEntrada,
    String observacao = '',
    DateTime? dataRegistro,
  }) async {
    if (quantidadeEntrada <= 0) {
      throw ArgumentError('A quantidade de entrada deve ser maior que zero.');
    }

    try {
      final idLoja = await _resolverIdLojaAtual();
      if (idLoja == null) {
        throw const PostgrestException(
          message: 'Nao foi possivel resolver loja para entrada ERP.',
        );
      }

      final rowAtual = await _supabase
          .from('estoque_insumos_loja')
          .select('quantidade_atual, quantidade_minima')
          .eq('id_loja', idLoja)
          .eq('id_insumo', ingrediente.id)
          .maybeSingle();

      final estoqueAnterior = (rowAtual?['quantidade_atual'] as num? ?? 0).toDouble();
      final estoqueMinimo = (rowAtual?['quantidade_minima'] as num? ?? ingrediente.estoqueMinimo).toDouble();
      final estoqueAtual = estoqueAnterior + quantidadeEntrada;

      await _upsertEstoqueInsumo(
        idLoja: idLoja,
        idInsumo: ingrediente.id,
        estoqueAtual: estoqueAtual,
        estoqueMinimo: estoqueMinimo,
      );

      await _registrarMovimentacaoERP(
        idLoja: idLoja,
        idInsumo: ingrediente.id,
        tipo: 'ENTRADA',
        quantidade: quantidadeEntrada,
        saldoAnterior: estoqueAnterior,
        saldoPosterior: estoqueAtual,
        observacao: observacao,
        dataRegistro: dataRegistro,
      );
    } catch (_) {
      final estoqueAnterior = ingrediente.estoqueAtual;
      final estoqueAtual = estoqueAnterior + quantidadeEntrada;

      await _supabase
          .from('ingredientes')
          .update({'estoque_atual': estoqueAtual}).eq('id', ingrediente.id);

      await _supabase.from('movimentacoes_estoque').insert({
        'ingrediente_id': ingrediente.id,
        'ingrediente_nome': ingrediente.nome,
        'tipo_movimentacao': 'ENTRADA',
        'quantidade_movimentada': quantidadeEntrada,
        'estoque_anterior': estoqueAnterior,
        'estoque_atual': estoqueAtual,
        'observacao': observacao.trim(),
        'registrado_em': (dataRegistro ?? DateTime.now()).toIso8601String(),
      });
    }
  }

  Future<void> registrarSaidaEstoque({
    required Ingrediente ingrediente,
    required double quantidadeSaida,
    String observacao = '',
    DateTime? dataRegistro,
  }) async {
    if (quantidadeSaida <= 0) {
      throw ArgumentError('A quantidade de saida deve ser maior que zero.');
    }

    try {
      final idLoja = await _resolverIdLojaAtual();
      if (idLoja == null) {
        throw const PostgrestException(
          message: 'Nao foi possivel resolver loja para saida ERP.',
        );
      }

      final rowAtual = await _supabase
          .from('estoque_insumos_loja')
          .select('quantidade_atual, quantidade_minima')
          .eq('id_loja', idLoja)
          .eq('id_insumo', ingrediente.id)
          .maybeSingle();

      final estoqueAnterior = (rowAtual?['quantidade_atual'] as num? ?? 0).toDouble();
      if (quantidadeSaida > estoqueAnterior) {
        throw StateError('Saida maior que o estoque disponivel.');
      }

      final estoqueMinimo = (rowAtual?['quantidade_minima'] as num? ?? ingrediente.estoqueMinimo).toDouble();
      final estoqueAtual = estoqueAnterior - quantidadeSaida;

      await _upsertEstoqueInsumo(
        idLoja: idLoja,
        idInsumo: ingrediente.id,
        estoqueAtual: estoqueAtual,
        estoqueMinimo: estoqueMinimo,
      );

      await _registrarMovimentacaoERP(
        idLoja: idLoja,
        idInsumo: ingrediente.id,
        tipo: 'SAIDA',
        quantidade: quantidadeSaida,
        saldoAnterior: estoqueAnterior,
        saldoPosterior: estoqueAtual,
        observacao: observacao,
        dataRegistro: dataRegistro,
      );
    } catch (_) {
      final estoqueAnterior = ingrediente.estoqueAtual;
      if (quantidadeSaida > estoqueAnterior) {
        throw StateError('Saida maior que o estoque disponivel.');
      }

      final estoqueAtual = estoqueAnterior - quantidadeSaida;

      await _supabase
          .from('ingredientes')
          .update({'estoque_atual': estoqueAtual}).eq('id', ingrediente.id);

      await _supabase.from('movimentacoes_estoque').insert({
        'ingrediente_id': ingrediente.id,
        'ingrediente_nome': ingrediente.nome,
        'tipo_movimentacao': 'SAIDA',
        'quantidade_movimentada': quantidadeSaida,
        'estoque_anterior': estoqueAnterior,
        'estoque_atual': estoqueAtual,
        'observacao': observacao.trim(),
        'registrado_em': (dataRegistro ?? DateTime.now()).toIso8601String(),
      });
    }
  }

  Stream<List<Map<String, dynamic>>> observarUltimasMovimentacoes({
    String? tipoMovimentacao,
    int limite = 20,
  }) {
    return Stream.fromFuture(_resolverIdLojaAtual()).asyncExpand((idLoja) {
      if (idLoja == null) {
        return _supabase
            .from('movimentacoes_estoque')
            .stream(primaryKey: ['id'])
            .map((rows) {
          final entradas = rows
              .where((row) {
                if (tipoMovimentacao == null || tipoMovimentacao.isEmpty) {
                  return true;
                }
                return (row['tipo_movimentacao'] as String?) == tipoMovimentacao;
              })
              .map((row) => Map<String, dynamic>.from(row))
              .toList();

          entradas.sort((a, b) {
            final aData = DateTime.tryParse((a['registrado_em'] ?? '').toString()) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final bData = DateTime.tryParse((b['registrado_em'] ?? '').toString()) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return bData.compareTo(aData);
          });

          if (entradas.length > limite) {
            return entradas.sublist(0, limite);
          }
          return entradas;
        });
      }

      return _supabase
          .from('movimentacao_estoque_loja')
          .stream(primaryKey: ['id_movimentacao'])
          .eq('id_loja', idLoja)
          .asyncMap((rows) async {
        final idsInsumo = rows
            .map((row) => row['id_insumo'])
            .where((id) => id != null)
            .map((id) => id.toString())
            .toSet()
            .toList();

        Map<String, String> nomePorInsumo = {};
        if (idsInsumo.isNotEmpty) {
          final insumos = await _supabase
              .from('insumos')
              .select('id_insumo, nome_insumo')
              .inFilter('id_insumo', idsInsumo);

          nomePorInsumo = {
            for (final item in (insumos as List<dynamic>))
              item['id_insumo'].toString(): (item['nome_insumo'] ?? '').toString(),
          };
        }

        final entradas = rows
            .where((row) {
              if (tipoMovimentacao == null || tipoMovimentacao.isEmpty) {
                return true;
              }
              final tipoERP = (row['tipo_movimento'] as String?) ?? '';
              return tipoERP == tipoMovimentacao;
            })
            .map((row) {
              final idInsumo = row['id_insumo']?.toString() ?? '';
              return <String, dynamic>{
                'ingrediente_id': idInsumo,
                'ingrediente_nome': nomePorInsumo[idInsumo] ?? idInsumo,
                'tipo_movimentacao': row['tipo_movimento'],
                'quantidade_movimentada': row['quantidade'],
                'estoque_anterior': row['saldo_anterior'],
                'estoque_atual': row['saldo_posterior'],
                'observacao': row['observacao'],
                'registrado_em': row['criado_em'],
              };
            })
            .toList();

        entradas.sort((a, b) {
          final aData = DateTime.tryParse((a['registrado_em'] ?? '').toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final bData = DateTime.tryParse((b['registrado_em'] ?? '').toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return bData.compareTo(aData);
        });

        if (entradas.length > limite) {
          return entradas.sublist(0, limite);
        }
        return entradas;
      }).handleError((_) {
        return <Map<String, dynamic>>[];
      });
    });
  }

  Stream<List<Map<String, dynamic>>> observarUltimasMovimentacoesEntrada({
    int limite = 20,
  }) {
    return observarUltimasMovimentacoes(
      tipoMovimentacao: 'ENTRADA',
      limite: limite,
    );
  }
}
