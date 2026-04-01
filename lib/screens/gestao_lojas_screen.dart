import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../formatters.dart';
import '../models/loja.dart';
import '../repositories/lojas_repository.dart';

class TelaGestaoLojas extends StatefulWidget {
  final Stream<List<Loja>> Function()? observarLojas;
  final Future<void> Function(Loja loja)? criarLoja;
  final Future<void> Function(Loja loja)? atualizarLoja;
  final Future<Map<String, dynamic>?> Function(String cep)? buscarEnderecoPorCep;
  final Future<LatLng?> Function(String endereco)? geocodificarEndereco;
  final Future<LatLng?> Function()? obterMinhaLocalizacao;

  const TelaGestaoLojas({
    super.key,
    this.observarLojas,
    this.criarLoja,
    this.atualizarLoja,
    this.buscarEnderecoPorCep,
    this.geocodificarEndereco,
    this.obterMinhaLocalizacao,
  });

  @override
  State<TelaGestaoLojas> createState() => _TelaGestaoLojasState();
}

class _TelaGestaoLojasState extends State<TelaGestaoLojas> {
  LojasRepository? _repository;

  LojasRepository get _effectiveRepository {
    return _repository ??= LojasRepository();
  }

  Stream<List<Loja>> _observarLojas() {
    return widget.observarLojas?.call() ?? _effectiveRepository.observarLojas();
  }

  Future<void> _criarLoja(Loja loja) {
    return widget.criarLoja?.call(loja) ?? _effectiveRepository.criarLoja(loja);
  }

  Future<void> _atualizarLoja(Loja loja) {
    return widget.atualizarLoja?.call(loja) ?? _effectiveRepository.atualizarLoja(loja);
  }

  String _nomeCampoAmigavel(String coluna) {
    switch (coluna) {
      case 'nome':
        return 'Nome da Loja';
      case 'endereco_completo':
        return 'Endereco completo';
      case 'whatsapp_loja':
        return 'WhatsApp da Loja';
      case 'tipo_frete':
        return 'Tipo de frete';
      case 'valor_frete_base':
        return 'Valor base do frete';
      case 'raio_maximo_km':
        return 'Raio maximo de entrega';
      default:
        return coluna;
    }
  }

  String _mensagemErroSalvarLoja(Object erro) {
    if (erro is PostgrestException) {
      final codigo = erro.code ?? '';
      final mensagem = erro.message.toString().toLowerCase();

      if (codigo == '54001' || mensagem.contains('stack depth')) {
        return 'Erro do banco [54001]: recursao no RLS da tabela lojas. Rode a migration de correcao de RLS no Supabase antes de tentar salvar.';
      }

      if (codigo == '42703') {
        return 'Erro do banco [42703]: a tabela lojas ainda nao possui todas as colunas novas. Rode a migration 20260401_004_lojas_geo_and_delivery.sql.';
      }

      if (codigo == '42P01') {
        return 'Erro do banco [42P01]: a tabela lojas nao existe no schema esperado. Rode a migration de lojas no Supabase.';
      }

      if (codigo == '23505') {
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
        return 'Ha valor com formato invalido. Revise os campos de frete, endereco e coordenadas.';
      }

      return 'Falha ao salvar loja [$codigo]: ${erro.message}';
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
      if (codigo == '54001' || mensagem.contains('stack depth')) {
        return 'Erro de recursao no RLS do banco (stack depth). Rode a migration de correcao de RLS e tente novamente.';
      }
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

  Future<Map<String, dynamic>?> _buscarEnderecoPorCep(String cep) async {
    final customLookup = widget.buscarEnderecoPorCep;
    if (customLookup != null) {
      return customLookup(cep);
    }

    final cepLimpo = cep.replaceAll(RegExp(r'[^0-9]'), '');
    if (cepLimpo.length != 8) return null;

    final response = await http.get(
      Uri.parse('https://viacep.com.br/ws/$cepLimpo/json/'),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['erro'] == true) return null;
    return data;
  }

  Future<LatLng?> _geocodificarEndereco(String endereco) async {
    final customLookup = widget.geocodificarEndereco;
    if (customLookup != null) {
      return customLookup(endereco);
    }

    final endpoint = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': endereco,
      'format': 'jsonv2',
      'limit': '1',
      'countrycodes': 'br',
      'addressdetails': '1',
    });

    final response = await http.get(
      endpoint,
      headers: const {
        'Accept': 'application/json',
        'User-Agent': 'lanchonete-controle/1.0',
      },
    );

    if (response.statusCode != 200) return null;

    final parsed = jsonDecode(response.body);
    if (parsed is! List || parsed.isEmpty) return null;

    final first = parsed.first as Map<String, dynamic>;
    final lat = double.tryParse((first['lat'] ?? '').toString());
    final lon = double.tryParse((first['lon'] ?? '').toString());
    if (lat == null || lon == null) return null;

    return LatLng(lat, lon);
  }

  Future<LatLng?> _obterMinhaLocalizacao() async {
    final customProvider = widget.obterMinhaLocalizacao;
    if (customProvider != null) {
      return customProvider();
    }

    var serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );

    return LatLng(pos.latitude, pos.longitude);
  }

  String _montarEnderecoCompleto({
    required String logradouro,
    required String numero,
    required String complemento,
    required String bairro,
    required String cidade,
    required String uf,
    required String cep,
  }) {
    final partes = <String>[
      if (logradouro.trim().isNotEmpty) logradouro.trim(),
      if (numero.trim().isNotEmpty) numero.trim(),
      if (complemento.trim().isNotEmpty) complemento.trim(),
      if (bairro.trim().isNotEmpty) bairro.trim(),
      if (cidade.trim().isNotEmpty) cidade.trim(),
      if (uf.trim().isNotEmpty) uf.trim().toUpperCase(),
      if (cep.trim().isNotEmpty) 'CEP ${cep.trim()}',
    ];
    return partes.join(', ');
  }

  Future<void> _abrirDialogCadastro({Loja? loja}) async {
    final formKey = GlobalKey<FormState>();

    final nomeCtrl = TextEditingController(text: loja?.nome ?? '');
    final cepCtrl = TextEditingController(text: loja?.cep ?? '');
    final logradouroCtrl = TextEditingController(text: loja?.logradouro ?? '');
    final numeroCtrl = TextEditingController(text: loja?.numero ?? '');
    final complementoCtrl = TextEditingController(text: loja?.complemento ?? '');
    final bairroCtrl = TextEditingController(text: loja?.bairro ?? '');
    final cidadeCtrl = TextEditingController(text: loja?.cidade ?? '');
    final ufCtrl = TextEditingController(text: loja?.uf ?? '');
    final whatsappCtrl = TextEditingController(text: loja?.whatsappLoja ?? '');
    final valorFreteCtrl = TextEditingController(
      text: loja == null
          ? ''
          : loja.valorFreteBase.toStringAsFixed(2).replaceAll('.', ','),
    );

    var tipoFrete = loja?.tipoFrete ?? 'POR_KM';
    var isAberta = loja?.isAberta ?? true;
    var raioMaximoKm = loja?.raioMaximoKm ?? 8.0;
    var coordenada = (loja?.latitude != null && loja?.longitude != null)
        ? LatLng(loja!.latitude!, loja.longitude!)
        : const LatLng(-22.9068, -43.1729);
    var carregandoCep = false;
    var carregandoMapa = false;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            const ob = OutlineInputBorder();

            Future<void> preencherPorCep() async {
              setStateDialog(() => carregandoCep = true);
              try {
                final data = await _buscarEnderecoPorCep(cepCtrl.text);
                if (data == null) return;
                logradouroCtrl.text = (data['logradouro'] ?? '').toString();
                bairroCtrl.text = (data['bairro'] ?? '').toString();
                cidadeCtrl.text = (data['localidade'] ?? '').toString();
                ufCtrl.text = (data['uf'] ?? '').toString().toUpperCase();
                if (logradouroCtrl.text.trim().isNotEmpty &&
                    cidadeCtrl.text.trim().isNotEmpty &&
                    ufCtrl.text.trim().isNotEmpty) {
                  final endereco = _montarEnderecoCompleto(
                    logradouro: logradouroCtrl.text,
                    numero: numeroCtrl.text,
                    complemento: complementoCtrl.text,
                    bairro: bairroCtrl.text,
                    cidade: cidadeCtrl.text,
                    uf: ufCtrl.text,
                    cep: cepCtrl.text,
                  );
                  final geo = await _geocodificarEndereco(endereco);
                  if (geo != null) {
                    setStateDialog(() => coordenada = geo);
                  }
                }
              } finally {
                setStateDialog(() => carregandoCep = false);
              }
            }

            Future<void> localizarNoMapa() async {
              setStateDialog(() => carregandoMapa = true);
              try {
                final endereco = _montarEnderecoCompleto(
                  logradouro: logradouroCtrl.text,
                  numero: numeroCtrl.text,
                  complemento: complementoCtrl.text,
                  bairro: bairroCtrl.text,
                  cidade: cidadeCtrl.text,
                  uf: ufCtrl.text,
                  cep: cepCtrl.text,
                );
                final geo = await _geocodificarEndereco(endereco);
                if (geo != null) {
                  setStateDialog(() => coordenada = geo);
                }
              } finally {
                setStateDialog(() => carregandoMapa = false);
              }
            }

            Future<void> usarMinhaLocalizacao() async {
              setStateDialog(() => carregandoMapa = true);
              try {
                final minha = await _obterMinhaLocalizacao();
                if (minha != null) {
                  setStateDialog(() => coordenada = minha);
                }
              } finally {
                setStateDialog(() => carregandoMapa = false);
              }
            }

            return AlertDialog(
              title: Text(loja == null ? 'Nova Loja' : 'Editar Loja'),
              content: SizedBox(
                width: 860,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: nomeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nome da Loja *',
                            border: ob,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Nome obrigatorio';
                            }
                            if (v.trim().length < 3) return 'Minimo 3 caracteres';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: cepCtrl,
                                decoration: InputDecoration(
                                  labelText: 'CEP *',
                                  border: ob,
                                  suffixIcon: carregandoCep
                                      ? const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          ),
                                        )
                                      : IconButton(
                                          tooltip: 'Buscar endereco por CEP',
                                          onPressed: preencherPorCep,
                                          icon: const Icon(Icons.search),
                                        ),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(8),
                                  CepInputFormatter(),
                                ],
                                onChanged: (value) {
                                  final cepLimpo = value.replaceAll(RegExp(r'[^0-9]'), '');
                                  if (cepLimpo.length == 8 && !carregandoCep) {
                                    preencherPorCep();
                                  }
                                },
                                validator: (v) {
                                  final d = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                                  if (d.length != 8) return 'CEP deve ter 8 digitos';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: numeroCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Numero *',
                                  border: ob,
                                ),
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(10),
                                  NumeroEnderecoFormatter(),
                                ],
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Informe o numero';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: logradouroCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Logradouro *',
                            border: ob,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Logradouro obrigatorio';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: complementoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Complemento',
                            border: ob,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: bairroCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Bairro *',
                                  border: ob,
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Bairro obrigatorio';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: cidadeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Cidade *',
                                  border: ob,
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Cidade obrigatoria';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 88,
                              child: TextFormField(
                                controller: ufCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'UF *',
                                  border: ob,
                                ),
                                textCapitalization: TextCapitalization.characters,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
                                  LengthLimitingTextInputFormatter(2),
                                  UpperCaseTextFormatter(),
                                ],
                                validator: (v) {
                                  if (v == null || v.trim().length != 2) {
                                    return 'UF';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: whatsappCtrl,
                          decoration: const InputDecoration(
                            labelText: 'WhatsApp da Loja *',
                            border: ob,
                            hintText: '21999999999',
                          ),
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(11),
                          ],
                          validator: (v) {
                            final d = (v ?? '').trim();
                            if (d.length < 10 || d.length > 11) {
                              return 'Informe DDD + numero valido';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Configuracao de Frete e Entrega',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment<String>(
                              value: 'FIXO',
                              icon: Icon(Icons.attach_money),
                              label: Text('Frete fixo'),
                            ),
                            ButtonSegment<String>(
                              value: 'POR_KM',
                              icon: Icon(Icons.route),
                              label: Text('Frete por KM'),
                            ),
                          ],
                          selected: {tipoFrete},
                          onSelectionChanged: (selecionados) {
                            setStateDialog(() => tipoFrete = selecionados.first);
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: valorFreteCtrl,
                          decoration: InputDecoration(
                            labelText: tipoFrete == 'FIXO'
                                ? 'Valor fixo de entrega (R\$) *'
                                : 'Valor por KM (R\$) *',
                            border: ob,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                          ],
                          validator: (v) {
                            final val = double.tryParse((v ?? '').replaceAll(',', '.'));
                            if (val == null || val < 0) return 'Valor invalido';
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        Text('Raio maximo de entrega: ${raioMaximoKm.toStringAsFixed(1)} km'),
                        Slider(
                          value: raioMaximoKm,
                          min: 1,
                          max: 50,
                          divisions: 98,
                          label: '${raioMaximoKm.toStringAsFixed(1)} km',
                          onChanged: (v) => setStateDialog(() => raioMaximoKm = v),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: carregandoMapa ? null : localizarNoMapa,
                              icon: const Icon(Icons.map),
                              label: const Text('Validar endereco no mapa'),
                            ),
                            OutlinedButton.icon(
                              onPressed: carregandoMapa ? null : usarMinhaLocalizacao,
                              icon: const Icon(Icons.my_location),
                              label: const Text('Usar minha localizacao'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            height: 250,
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: coordenada,
                                initialZoom: 13,
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.lanchonete.controle',
                                ),
                                CircleLayer(
                                  circles: [
                                    CircleMarker(
                                      point: coordenada,
                                      radius: raioMaximoKm * 30,
                                      color: Colors.orange.withAlpha(60),
                                      borderColor: Colors.deepOrange,
                                      borderStrokeWidth: 2,
                                      useRadiusInMeter: true,
                                    ),
                                  ],
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: coordenada,
                                      width: 44,
                                      height: 44,
                                      child: const Icon(
                                        Icons.location_on,
                                        color: Colors.red,
                                        size: 40,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Coordenadas: ${coordenada.latitude.toStringAsFixed(6)}, ${coordenada.longitude.toStringAsFixed(6)}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        SwitchListTile(
                          value: isAberta,
                          onChanged: (value) => setStateDialog(() => isAberta = value),
                          title: const Text('Loja aberta para pedidos'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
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

                    final valorFreteBase =
                        double.parse(valorFreteCtrl.text.replaceAll(',', '.'));

                    final payload = Loja(
                      idLoja: loja?.idLoja ?? '',
                      nome: nomeCtrl.text.trim(),
                      enderecoCompleto: _montarEnderecoCompleto(
                        logradouro: logradouroCtrl.text,
                        numero: numeroCtrl.text,
                        complemento: complementoCtrl.text,
                        bairro: bairroCtrl.text,
                        cidade: cidadeCtrl.text,
                        uf: ufCtrl.text,
                        cep: cepCtrl.text,
                      ),
                      cep: cepCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                      logradouro: logradouroCtrl.text.trim(),
                      numero: numeroCtrl.text.trim(),
                      complemento: complementoCtrl.text.trim().isEmpty
                          ? null
                          : complementoCtrl.text.trim(),
                      bairro: bairroCtrl.text.trim(),
                      cidade: cidadeCtrl.text.trim(),
                      uf: ufCtrl.text.trim().toUpperCase(),
                      latitude: coordenada.latitude,
                      longitude: coordenada.longitude,
                      raioMaximoKm: raioMaximoKm,
                      whatsappLoja: whatsappCtrl.text.trim(),
                      isAberta: isAberta,
                      tipoFrete: tipoFrete,
                      valorFreteBase: valorFreteBase,
                    );

                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      if (loja == null) {
                        await _criarLoja(payload);
                      } else {
                        await _atualizarLoja(payload);
                      }
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            loja == null
                                ? 'Loja cadastrada com sucesso.'
                                : 'Loja atualizada com sucesso.',
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(_mensagemErroSalvarLoja(e)),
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
        stream: _observarLojas(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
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
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_mensagemErroCarregarLojas(snapshot.error)),
                    ),
                  ),
                ],
              ),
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
                  'Cadastro profissional com CEP automatico, mapa e raio de entrega parametrizavel.',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Card(
                    child: ListView.separated(
                      itemCount: lojas.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final loja = lojas[index];
                        final freteDescricao = loja.tipoFrete == 'FIXO'
                            ? 'Frete Fixo: R\$ ${loja.valorFreteBase.toStringAsFixed(2).replaceAll('.', ',')}'
                            : 'Frete por KM: R\$ ${loja.valorFreteBase.toStringAsFixed(2).replaceAll('.', ',')}';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                loja.isAberta ? Colors.green.shade100 : Colors.grey.shade300,
                            child: Icon(
                              loja.isAberta ? Icons.storefront : Icons.store_mall_directory,
                              color: loja.isAberta
                                  ? Colors.green.shade900
                                  : Colors.grey.shade700,
                            ),
                          ),
                          title: Text(loja.nome),
                          subtitle: Text(
                            '${loja.enderecoCompleto} | $freteDescricao | Raio: ${loja.raioMaximoKm.toStringAsFixed(1)} km',
                          ),
                          trailing: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Switch(
                                value: loja.isAberta,
                                onChanged: (value) async {
                                  try {
                                    await _effectiveRepository.alterarStatusAbertura(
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
