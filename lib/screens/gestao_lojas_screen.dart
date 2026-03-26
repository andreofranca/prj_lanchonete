import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../formatters.dart';
import '../models/loja.dart';
import '../repositories/lojas_repository.dart';

class TelaGestaoLojas extends StatefulWidget {
  const TelaGestaoLojas({super.key});

  @override
  State<TelaGestaoLojas> createState() => _TelaGestaoLojasState();
}

class _TelaGestaoLojasState extends State<TelaGestaoLojas> {
  final LojasRepository _repository = LojasRepository();

  String _nomeCampoAmigavel(String coluna) {
    switch (coluna) {
      case 'nome_loja':
        return 'Nome da Loja';
      case 'whatsapp_loja':
        return 'WhatsApp da Loja';
      case 'cnpj':
        return 'CNPJ';
      case 'raio_maximo_km':
        return 'Raio máximo (km)';
      case 'tipo_calculo_frete':
        return 'Tipo de frete';
      default:
        return coluna;
    }
  }

  String _mensagemErroSalvarLoja(Object erro) {
    if (erro is PostgrestException) {
      final codigo = erro.code ?? '';
      final detalhe = (erro.details ?? '').toString().toLowerCase();
      final mensagem = erro.message.toString().toLowerCase();

      if (codigo == '23505') {
        if (mensagem.contains('cnpj') || detalhe.contains('cnpj')) {
          return 'Este CNPJ ja esta cadastrado para outra loja.';
        }
        return 'Ja existe um cadastro com os mesmos dados unicos.';
      }

      if (codigo == '42501' || mensagem.contains('row-level security')) {
        return 'Sem permissao para salvar loja. Entre com um usuario SUPER_ADMIN.';
      }

      if (codigo == '23502') {
        final coluna = RegExp(r'column "([^"]+)"')
            .firstMatch(erro.message.toString())
            ?.group(1);
        if (coluna != null && coluna.isNotEmpty) {
          return 'O campo ${_nomeCampoAmigavel(coluna)} e obrigatorio.';
        }
        return 'Existem campos obrigatorios nao preenchidos.';
      }

      if (codigo == '23514') {
        return 'Algum valor nao atende as regras de cadastro. Revise os campos de frete e raio.';
      }

      if (codigo == '22P02') {
        return 'Ha valor com formato invalido. Revise numeros, CEP e campos de frete.';
      }

      return 'Nao foi possivel salvar a loja agora. Tente novamente em instantes.';
    }

    final textoErro = erro.toString().toLowerCase();
    if (textoErro.contains('socket') || textoErro.contains('timed out')) {
      return 'Falha de conexao. Verifique a internet e tente novamente.';
    }

    return 'Erro inesperado ao salvar loja. Se continuar, acione o suporte.';
  }

  String _mensagemErroCarregarLojas(Object? erro) {
    if (erro is PostgrestException) {
      final codigo = erro.code ?? '';
      final mensagem = erro.message.toLowerCase();
      if (codigo == '42501' || mensagem.contains('row-level security')) {
        return 'Sem permissao para visualizar lojas. Use um usuario SUPER_ADMIN.';
      }
      return 'Nao foi possivel carregar as lojas no momento.';
    }

    if (erro != null) {
      final textoErro = erro.toString().toLowerCase();
      if (textoErro.contains('socket') || textoErro.contains('timed out')) {
        return 'Sem conexao com o servidor. Verifique a internet e tente novamente.';
      }
    }

    return 'Erro ao carregar lojas.';
  }

  Future<void> _abrirDialogCadastro({Loja? loja}) async {
    final formKey = GlobalKey<FormState>();
    final nomeCtrl = TextEditingController(text: loja?.nomeLoja ?? '');
    final cnpjCtrl = TextEditingController(text: loja?.cnpj ?? '');
    final cepCtrl = TextEditingController(text: loja?.cep ?? '');
    final logradouroCtrl = TextEditingController(text: loja?.logradouro ?? '');
    final numeroCtrl = TextEditingController(text: loja?.numero ?? '');
    final complementoCtrl = TextEditingController(text: loja?.complemento ?? '');
    final bairroCtrl = TextEditingController(text: loja?.bairro ?? '');
    final cidadeCtrl = TextEditingController(text: loja?.cidade ?? '');
    final ufCtrl = TextEditingController(text: loja?.uf ?? '');
    final whatsappCtrl = TextEditingController(text: loja?.whatsappLoja ?? '');
    final emailCtrl = TextEditingController(text: loja?.emailLoja ?? '');
    final telefoneCtrl = TextEditingController(text: loja?.telefoneLoja ?? '');
    final raioCtrl = TextEditingController(
      text: (loja?.raioMaximoKm ?? 8.0).toStringAsFixed(1).replaceAll('.', ','),
    );
    final freteFixoCtrl = TextEditingController(
      text: (loja?.valorFreteFixo ?? 0).toStringAsFixed(2).replaceAll('.', ','),
    );
    final freteKmCtrl = TextEditingController(
      text: (loja?.valorFretePorKm ?? 0).toStringAsFixed(2).replaceAll('.', ','),
    );

    var tipoFrete = loja?.tipoCalculoFrete ?? 'POR_KM';
    var isAberta = loja?.isAberta ?? true;
    var buscandoCep = false;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> buscarCep(String cepDigits) async {
              setStateDialog(() => buscandoCep = true);
              try {
                final response = await http.get(
                  Uri.parse('https://viacep.com.br/ws/$cepDigits/json/'),
                );
                if (response.statusCode == 200) {
                  final data = jsonDecode(response.body) as Map<String, dynamic>;
                  if (data.containsKey('logradouro')) {
                    setStateDialog(() {
                      logradouroCtrl.text = (data['logradouro'] as String?) ?? '';
                      bairroCtrl.text = (data['bairro'] as String?) ?? '';
                      cidadeCtrl.text = (data['localidade'] as String?) ?? '';
                      ufCtrl.text = (data['uf'] as String?) ?? '';
                    });
                  }
                }
              } catch (_) {
                // falha de rede — usuário preenche manualmente
              } finally {
                setStateDialog(() => buscandoCep = false);
              }
            }

            const ob = OutlineInputBorder();

            return AlertDialog(
              title: Text(loja == null ? 'Nova Loja' : 'Editar Loja'),
              content: SizedBox(
                width: 720,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // — Nome ——————————————————————————————————————
                        TextFormField(
                          controller: nomeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nome da Loja *',
                            border: ob,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Nome obrigatório';
                            if (v.trim().length < 3) return 'Mínimo 3 caracteres';
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — CNPJ ————————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: cnpjCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'CNPJ',
                                  border: ob,
                                  hintText: '00000000000000',
                                  helperText: '14 dígitos sem formatação',
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(14),
                                ],
                                validator: (v) {
                                  final d = (v ?? '').trim();
                                  if (d.isEmpty) return null;
                                  if (d.length != 14) return 'CNPJ deve ter 14 dígitos';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — WhatsApp ————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: whatsappCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'WhatsApp da Loja *',
                                  border: ob,
                                  hintText: '21999999999',
                                  helperText: 'DDD + número (10 ou 11 dígitos)',
                                ),
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(11),
                                ],
                                validator: (v) {
                                  final d = (v ?? '').trim();
                                  if (d.isEmpty) return 'WhatsApp obrigatório';
                                  if (d.length < 10 || d.length > 11) {
                                    return 'Informe DDD + 8 ou 9 dígitos';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — Telefone ————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: telefoneCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Telefone',
                                  border: ob,
                                  hintText: '21333344444',
                                  helperText: 'DDD + número (10 ou 11 dígitos)',
                                ),
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(11),
                                ],
                                validator: (v) {
                                  final d = (v ?? '').trim();
                                  if (d.isEmpty) return null;
                                  if (d.length < 10 || d.length > 11) {
                                    return 'Informe DDD + 8 ou 9 dígitos';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — E-mail ——————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: emailCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'E-mail',
                                  border: ob,
                                ),
                                keyboardType: TextInputType.emailAddress,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return null;
                                  final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                                  if (!regex.hasMatch(v.trim())) return 'E-mail inválido';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // —— Seção Endereço ————————————————————————
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Endereço da Loja',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — CEP (preenchimento automático) ————
                            Expanded(
                              child: TextFormField(
                                controller: cepCtrl,
                                decoration: InputDecoration(
                                  labelText: 'CEP',
                                  border: ob,
                                  hintText: '00000000',
                                  helperText: '8 dígitos — preenchimento automático',
                                  suffixIcon: buscandoCep
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: Padding(
                                            padding: EdgeInsets.all(12),
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(8),
                                ],
                                onChanged: (v) {
                                  if (v.length == 8) buscarCep(v);
                                },
                                validator: (v) {
                                  final d = (v ?? '').trim();
                                  if (d.isEmpty) return null;
                                  if (d.length != 8) return 'CEP deve ter 8 dígitos';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — Logradouro —————————————————————————
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: logradouroCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Logradouro',
                                  border: ob,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — Número —————————————————————————————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: numeroCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Número',
                                  border: ob,
                                  hintText: 'Ex: 123 ou SN',
                                  helperText: 'Digits ou SN (sem número)',
                                ),
                                textCapitalization: TextCapitalization.characters,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(10),
                                  NumeroEnderecoFormatter(),
                                ],
                                validator: (v) {
                                  final s = (v ?? '').trim().toUpperCase();
                                  if (s.isEmpty) return null;
                                  if (s != 'SN' &&
                                      !RegExp(r'^[0-9]+$').hasMatch(s)) {
                                    return 'Use apenas números ou \'SN\'';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — Complemento ————————————————————————
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: complementoCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Complemento',
                                  border: ob,
                                ),
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(60),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — Bairro —————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: bairroCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Bairro',
                                  border: ob,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — Cidade —————————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: cidadeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Cidade',
                                  border: ob,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — UF ——————————————————————————————————
                            SizedBox(
                              width: 80,
                              child: TextFormField(
                                controller: ufCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'UF',
                                  border: ob,
                                ),
                                textCapitalization: TextCapitalization.characters,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[a-zA-Z]'),
                                  ),
                                  LengthLimitingTextInputFormatter(2),
                                  _UpperCaseFormatter(),
                                ],
                                validator: (v) {
                                  final s = (v ?? '').trim().toUpperCase();
                                  if (s.isEmpty) return null;
                                  const ufs = {
                                    'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF',
                                    'ES', 'GO', 'MA', 'MT', 'MS', 'MG', 'PA',
                                    'PB', 'PR', 'PE', 'PI', 'RJ', 'RN', 'RS',
                                    'RO', 'RR', 'SC', 'SP', 'SE', 'TO',
                                  };
                                  if (!ufs.contains(s)) return 'UF inválida';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // —— Seção Frete ————————————————————————————
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Configuração de Frete',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment<String>(
                                value: 'FIXO',
                                icon: Icon(Icons.paid),
                                label: Text('Frete fixo'),
                              ),
                              ButtonSegment<String>(
                                value: 'POR_KM',
                                icon: Icon(Icons.route),
                                label: Text('Frete por km'),
                              ),
                            ],
                            selected: {tipoFrete},
                            showSelectedIcon: false,
                            onSelectionChanged: (selecionados) {
                              setStateDialog(() => tipoFrete = selecionados.first);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // — Raio máximo ————————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: raioCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Raio máximo (km) *',
                                  border: ob,
                                ),
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                                ],
                                validator: (v) {
                                  final val = double.tryParse(
                                    (v ?? '').replaceAll(',', '.'),
                                  );
                                  if (val == null || val <= 0) return 'Informe raio > 0';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — Valor frete fixo ———————————————————
                            Expanded(
                              child: TextFormField(
                                controller: freteFixoCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Valor frete fixo (R\$)',
                                  border: ob,
                                ),
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                                ],
                                enabled: tipoFrete == 'FIXO',
                                validator: (v) {
                                  if (tipoFrete != 'FIXO') return null;
                                  final val = double.tryParse(
                                    (v ?? '').replaceAll(',', '.'),
                                  );
                                  if (val == null || val < 0) return 'Valor inválido';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            // — Valor por km ———————————————————————
                            Expanded(
                              child: TextFormField(
                                controller: freteKmCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Valor por km (R\$)',
                                  border: ob,
                                ),
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                                ],
                                enabled: tipoFrete == 'POR_KM',
                                validator: (v) {
                                  if (tipoFrete != 'POR_KM') return null;
                                  final val = double.tryParse(
                                    (v ?? '').replaceAll(',', '.'),
                                  );
                                  if (val == null || val < 0) return 'Valor inválido';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          value: isAberta,
                          onChanged: (value) => setStateDialog(() => isAberta = value),
                          title: const Text('Loja aberta para pedidos'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;

                    final raio = double.parse(
                      raioCtrl.text.replaceAll(',', '.'),
                    );
                    final freteFixo =
                        double.tryParse(freteFixoCtrl.text.replaceAll(',', '.')) ?? 0;
                    final freteKm =
                        double.tryParse(freteKmCtrl.text.replaceAll(',', '.')) ?? 0;

                    final payload = Loja(
                      idLoja: loja?.idLoja ?? '',
                      nomeLoja: nomeCtrl.text.trim(),
                      cnpj: cnpjCtrl.text.trim().isEmpty ? null : cnpjCtrl.text.trim(),
                      cep: cepCtrl.text.trim().isEmpty ? null : cepCtrl.text.trim(),
                      logradouro: logradouroCtrl.text.trim().isEmpty
                          ? null
                          : logradouroCtrl.text.trim(),
                      numero:
                          numeroCtrl.text.trim().isEmpty ? null : numeroCtrl.text.trim(),
                      complemento: complementoCtrl.text.trim().isEmpty
                          ? null
                          : complementoCtrl.text.trim(),
                      bairro:
                          bairroCtrl.text.trim().isEmpty ? null : bairroCtrl.text.trim(),
                      cidade:
                          cidadeCtrl.text.trim().isEmpty ? null : cidadeCtrl.text.trim(),
                      uf: ufCtrl.text.trim().isEmpty
                          ? null
                          : ufCtrl.text.trim().toUpperCase(),
                      tipoCalculoFrete: tipoFrete,
                      valorFreteFixo: tipoFrete == 'FIXO' ? freteFixo : null,
                      valorFretePorKm: tipoFrete == 'POR_KM' ? freteKm : null,
                      raioMaximoKm: raio,
                      whatsappLoja: whatsappCtrl.text.trim(),
                      emailLoja:
                          emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                      telefoneLoja: telefoneCtrl.text.trim().isEmpty
                          ? null
                          : telefoneCtrl.text.trim(),
                      isAberta: isAberta,
                    );

                    final messenger = ScaffoldMessenger.of(context);
                    final nav = Navigator.of(context);
                    try {
                      if (loja == null) {
                        await _repository.criarLoja(payload);
                      } else {
                        await _repository.atualizarLoja(payload);
                      }
                      nav.pop();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(loja == null
                              ? 'Loja cadastrada com sucesso.'
                              : 'Loja atualizada com sucesso.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      final mensagemErro = _mensagemErroSalvarLoja(e);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(mensagemErro),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Loja>>(
        stream: _repository.observarLojas(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(_mensagemErroCarregarLojas(snapshot.error)),
            );
          }

          final lojas = snapshot.data ?? const <Loja>[];

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ERP Admin - Cadastro de Lojas',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _abrirDialogCadastro(),
                      icon: const Icon(Icons.add_business),
                      label: const Text('Nova Loja'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Gerencie unidades, endereco, frete e status de funcionamento.',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Card(
                    child: ListView.separated(
                      itemCount: lojas.length,
                      separatorBuilder: (_, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final loja = lojas[index];
                        final freteDescricao = loja.tipoCalculoFrete == 'FIXO'
                            ? 'Frete Fixo: R\$ ${(loja.valorFreteFixo ?? 0).toStringAsFixed(2).replaceAll('.', ',')}'
                            : 'Frete por KM: R\$ ${(loja.valorFretePorKm ?? 0).toStringAsFixed(2).replaceAll('.', ',')}';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                loja.isAberta ? Colors.green.shade100 : Colors.grey.shade300,
                            child: Icon(
                              loja.isAberta ? Icons.storefront : Icons.store_mall_directory,
                              color: loja.isAberta ? Colors.green.shade900 : Colors.grey.shade700,
                            ),
                          ),
                          title: Text(loja.nomeLoja),
                          subtitle: Text(
                            '${loja.cidade ?? '-'} / ${loja.uf ?? '-'} | $freteDescricao | WhatsApp: ${loja.whatsappLoja}',
                          ),
                          trailing: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Switch(
                                value: loja.isAberta,
                                onChanged: (value) async {
                                  try {
                                    await _repository.alterarStatusAbertura(
                                      idLoja: loja.idLoja,
                                      isAberta: value,
                                    );
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Erro ao alterar status: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => _abrirDialogCadastro(loja: loja),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}