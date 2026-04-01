import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../formatters.dart';
import '../models/loja.dart';
import '../models/usuario.dart';
import '../repositories/lojas_repository.dart';
import '../repositories/password_reset_repository.dart';
import '../repositories/usuarios_repository.dart';

class TelaGestaoUsuarios extends StatefulWidget {
  const TelaGestaoUsuarios({super.key});

  @override
  State<TelaGestaoUsuarios> createState() => _TelaGestaoUsuariosState();
}

class _TelaGestaoUsuariosState extends State<TelaGestaoUsuarios> {
  late final UsuariosRepository _usuariosRepository;
  late final LojasRepository _lojasRepository;
  late final PasswordResetRepository _passwordResetRepository;

  @override
  void initState() {
    super.initState();
    _usuariosRepository = UsuariosRepository();
    _lojasRepository = LojasRepository();
    _passwordResetRepository = PasswordResetRepository();
  }

  String _mensagemErroUsuario(Object erro) {
    if (erro is PostgrestException) {
      final codigo = erro.code ?? '';
      final mensagem = erro.message.toString().toLowerCase();

      if (codigo == '42501' || mensagem.contains('row-level security')) {
        return 'Sem permissao para gerenciar usuarios. Entre com SUPER_ADMIN.';
      }
      if (codigo == '23505') {
        return 'Ja existe usuario com este login.';
      }
      if (codigo == '23514') {
        return 'Cargo e loja invalidos. SUPER_ADMIN nao pode ter loja vinculada.';
      }
      return 'Falha ao salvar usuario. Revise os dados e tente novamente.';
    }
    return 'Erro inesperado ao salvar usuario.';
  }

  String? _validarSenhaForte(String? value) {
    final erroBase = InputValidator.validatePassword(value);
    if (erroBase != null) return erroBase;

    final senha = (value ?? '').trim();
    final regex = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$');
    if (!regex.hasMatch(senha)) {
      return 'Senha fraca: use ao menos 1 maiuscula, 1 minuscula e 1 numero';
    }
    return null;
  }

  void _abrirDialogCadastro(Usuario? usuario) {
    final formKey = GlobalKey<FormState>();
    final usuarioCtrl = TextEditingController(text: usuario?.usuario ?? '');
    final nomeCtrl = TextEditingController(text: usuario?.nomeCompleto ?? '');
    final cpfCtrl = TextEditingController(text: usuario?.cpf ?? '');
    final telefoneCtrl = TextEditingController(text: usuario?.telefone ?? '');
    final emailCtrl = TextEditingController(text: usuario?.email ?? '');
    final senhaCtrl = TextEditingController();
    final confirmarSenhaCtrl = TextEditingController();

    String cargoSelecionado = usuario?.cargo ?? 'FUNCIONARIO';
    String? idLojaSelecionada = usuario?.idLoja;
    bool ocultarSenha = true;
    bool ocultarConfirmacao = true;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          return AlertDialog(
            title: Text(usuario == null ? 'Novo Usuario' : 'Editar Usuario'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: usuarioCtrl,
                      enabled: usuario == null,
                      decoration: const InputDecoration(
                        labelText: 'Usuario (login) *',
                        border: OutlineInputBorder(),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9._-]'),
                        ),
                        UpperCaseTextFormatter(),
                      ],
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Usuario obrigatorio';
                        }
                        if (v.trim().length < 3) {
                          return 'Usuario deve ter ao menos 3 caracteres';
                        }
                        return null;
                      },
                    ),
                    if (usuario == null) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: senhaCtrl,
                        obscureText: ocultarSenha,
                        decoration: InputDecoration(
                          labelText: 'Senha inicial *',
                          border: const OutlineInputBorder(),
                          helperText: 'Minimo 8, com maiuscula, minuscula e numero',
                          suffixIcon: IconButton(
                            onPressed: () {
                              setStateDialog(() {
                                ocultarSenha = !ocultarSenha;
                              });
                            },
                            icon: Icon(
                              ocultarSenha ? Icons.visibility : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: _validarSenhaForte,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmarSenhaCtrl,
                        obscureText: ocultarConfirmacao,
                        decoration: InputDecoration(
                          labelText: 'Confirmar senha *',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setStateDialog(() {
                                ocultarConfirmacao = !ocultarConfirmacao;
                              });
                            },
                            icon: Icon(
                              ocultarConfirmacao
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Confirme a senha';
                          if (v != senhaCtrl.text) return 'As senhas nao coincidem';
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nomeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nome completo *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Nome obrigatorio';
                        }
                        if (v.trim().length < 3) {
                          return 'Nome deve ter ao menos 3 caracteres';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Cargo',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'SUPER_ADMIN',
                          label: Text('Super Admin'),
                        ),
                        ButtonSegment(
                          value: 'ADMIN',
                          label: Text('Admin'),
                        ),
                        ButtonSegment(
                          value: 'FUNCIONARIO',
                          label: Text('Funcionario'),
                        ),
                      ],
                      selected: {cargoSelecionado},
                      onSelectionChanged: (Set<String> novosCargos) {
                        setStateDialog(() {
                          cargoSelecionado = novosCargos.first;
                          if (cargoSelecionado == 'SUPER_ADMIN') {
                            idLojaSelecionada = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (cargoSelecionado != 'SUPER_ADMIN')
                      StreamBuilder<List<Loja>>(
                        stream: _lojasRepository.observarLojas(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final lojas = snapshot.data ?? [];
                          return DropdownButtonFormField<String>(
                            initialValue: idLojaSelecionada,
                            items: lojas
                                .map(
                                  (loja) => DropdownMenuItem(
                                    value: loja.idLoja,
                                    child: Text(loja.nomeLoja),
                                  ),
                                )
                                .toList(),
                            onChanged: (valor) {
                              setStateDialog(() {
                                idLojaSelecionada = valor;
                              });
                            },
                            decoration: const InputDecoration(
                              labelText: 'Loja *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (cargoSelecionado != 'SUPER_ADMIN' && v == null) {
                                return 'Selecione uma loja';
                              }
                              return null;
                            },
                          );
                        },
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Super Admin - sem restricao de loja',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: cpfCtrl,
                      decoration: const InputDecoration(
                        labelText: 'CPF (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.-]')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: telefoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Telefone (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9-() ]')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Email (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: InputValidator.validateEmail,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final messenger = ScaffoldMessenger.of(context);

                  final novoUsuario = Usuario(
                    idUsuario: usuario?.idUsuario ?? '',
                    usuario: usuarioCtrl.text.trim().toUpperCase(),
                    nomeCompleto: nomeCtrl.text.trim(),
                    cargo: cargoSelecionado,
                    idLoja:
                        cargoSelecionado == 'SUPER_ADMIN' ? null : idLojaSelecionada,
                    cpf: cpfCtrl.text.trim().isEmpty ? null : cpfCtrl.text.trim(),
                    telefone: telefoneCtrl.text.trim().isEmpty
                        ? null
                        : telefoneCtrl.text.trim(),
                    email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                    isAtivo: usuario?.isAtivo ?? true,
                    criadoEm: usuario?.criadoEm ?? DateTime.now(),
                    atualizadoEm: DateTime.now(),
                  );

                  try {
                    if (usuario == null) {
                      final criado = await _usuariosRepository.criarUsuario(novoUsuario);
                      await _passwordResetRepository.definirSenhaDiretamente(
                        idUsuario: criado.idUsuario,
                        novaSenha: senhaCtrl.text,
                      );
                    } else {
                      await _usuariosRepository.atualizarUsuario(novoUsuario);
                    }

                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          usuario == null
                              ? 'Usuario criado com sucesso'
                              : 'Usuario atualizado com sucesso',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } catch (e) {
                    if (!dialogContext.mounted) return;
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text(_mensagemErroUsuario(e)),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                child: Text(usuario == null ? 'Criar' : 'Atualizar'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _abrirDialogResetSenha(Usuario usuario) {
    final senhaCtrl = TextEditingController();
    final confirmarCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Redefinir senha - ${usuario.usuario}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: senhaCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nova senha',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmarCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmar senha',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (senhaCtrl.text.isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Informe a nova senha')),
                );
                return;
              }
              if (_validarSenhaForte(senhaCtrl.text) != null) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(_validarSenhaForte(senhaCtrl.text)!)),
                );
                return;
              }
              if (senhaCtrl.text != confirmarCtrl.text) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('As senhas nao coincidem')),
                );
                return;
              }
              try {
                await _passwordResetRepository.definirSenhaDiretamente(
                  idUsuario: usuario.idUsuario,
                  novaSenha: senhaCtrl.text,
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Senha redefinida com sucesso'),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(_mensagemErroUsuario(e)),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Redefinir'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Usuario>>(
      stream: _usuariosRepository.observarUsuarios(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(_mensagemErroUsuario(snapshot.error!)),
              ],
            ),
          );
        }

        final usuarios = snapshot.data ?? [];

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Usuarios (${usuarios.length})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  FloatingActionButton.extended(
                    onPressed: () => _abrirDialogCadastro(null),
                    icon: const Icon(Icons.person_add),
                    label: const Text('Novo Usuario'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Card(
                  child: usuarios.isEmpty
                      ? Center(
                          child: Text(
                            'Nenhum usuario cadastrado',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        )
                      : ListView.separated(
                          itemCount: usuarios.length,
                          separatorBuilder: (_, index) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final user = usuarios[index];
                            return ListTile(
                              leading: CircleAvatar(
                                child: Icon(
                                  user.cargo == 'SUPER_ADMIN'
                                      ? Icons.admin_panel_settings
                                      : user.cargo == 'ADMIN'
                                          ? Icons.security
                                          : Icons.person,
                                ),
                              ),
                              title: Text(user.nomeCompleto),
                              subtitle: Text(
                                '${user.usuario} - ${user.cargo}${user.idLoja != null ? ' - Loja: ${user.idLoja}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Wrap(
                                spacing: 8,
                                children: [
                                  Switch(
                                    value: user.isAtivo,
                                    onChanged: (novoValor) async {
                                      try {
                                        await _usuariosRepository.alterarStatusAtivo(
                                          idUsuario: user.idUsuario,
                                          isAtivo: novoValor,
                                        );
                                      } catch (e) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(_mensagemErroUsuario(e)),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => _abrirDialogCadastro(user),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.key),
                                    tooltip: 'Redefinir senha',
                                    onPressed: () => _abrirDialogResetSenha(user),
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
    );
  }
}
