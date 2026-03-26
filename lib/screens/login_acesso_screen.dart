import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../formatters.dart';

class TelaLoginAcesso extends StatefulWidget {
  const TelaLoginAcesso({super.key});

  @override
  State<TelaLoginAcesso> createState() => _TelaLoginAcessoState();
}

class _TelaLoginAcessoState extends State<TelaLoginAcesso> {
  final _formLogin = GlobalKey<FormState>();
  final _formCadastro = GlobalKey<FormState>();

  final _loginEmailCtrl = TextEditingController();
  final _loginSenhaCtrl = TextEditingController();

  final _cadNomeCtrl = TextEditingController();
  final _cadUsuarioCtrl = TextEditingController();
  final _cadEmailCtrl = TextEditingController();
  final _cadSenhaCtrl = TextEditingController();
  final _cadConfirmarCtrl = TextEditingController();

  bool _carregando = false;
  bool _ocultarLogin = true;
  bool _ocultarCadastro = true;
  bool _ocultarConfirmacao = true;

  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginSenhaCtrl.dispose();
    _cadNomeCtrl.dispose();
    _cadUsuarioCtrl.dispose();
    _cadEmailCtrl.dispose();
    _cadSenhaCtrl.dispose();
    _cadConfirmarCtrl.dispose();
    super.dispose();
  }

  String? _validarSenhaForte(String? value) {
    final erroBasico = InputValidator.validatePassword(value);
    if (erroBasico != null) return erroBasico;

    final senha = value!.trim();
    final temMaiuscula = RegExp(r'[A-Z]').hasMatch(senha);
    final temMinuscula = RegExp(r'[a-z]').hasMatch(senha);
    final temNumero = RegExp(r'[0-9]').hasMatch(senha);

    if (!temMaiuscula || !temMinuscula || !temNumero) {
      return 'Use ao menos 1 maiuscula, 1 minuscula e 1 numero';
    }
    return null;
  }

  Future<void> _entrar() async {
    if (!_formLogin.currentState!.validate()) return;

    setState(() => _carregando = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await _supabase.auth.signInWithPassword(
        email: _loginEmailCtrl.text.trim(),
        password: _loginSenhaCtrl.text,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Login realizado com sucesso.'),
          backgroundColor: Colors.green,
        ),
      );
    } on AuthException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Falha no login: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Erro inesperado ao entrar. Tente novamente.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _registrarSuperAdmin() async {
    if (!_formCadastro.currentState!.validate()) return;

    setState(() => _carregando = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final authResponse = await _supabase.auth.signUp(
        email: _cadEmailCtrl.text.trim(),
        password: _cadSenhaCtrl.text,
        data: {
          'cargo': 'SUPER_ADMIN',
          'usuario': _cadUsuarioCtrl.text.trim(),
          'nome_completo': _cadNomeCtrl.text.trim(),
        },
      );

      if (authResponse.session == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Conta criada. Confirme o e-mail para concluir o acesso.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final usuarioUpsert = await _supabase
          .from('usuarios')
          .upsert({
            'usuario': _cadUsuarioCtrl.text.trim(),
            'nome_completo': _cadNomeCtrl.text.trim(),
            'cargo': 'SUPER_ADMIN',
            'id_loja': null,
            'email': _cadEmailCtrl.text.trim(),
            'is_ativo': true,
          }, onConflict: 'usuario')
          .select('id_usuario')
          .single();

      await _supabase.rpc(
        'fn_definir_senha_usuario',
        params: {
          'p_id_usuario': usuarioUpsert['id_usuario'],
          'p_nova_senha': _cadSenhaCtrl.text,
        },
      );

      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Acesso SUPER_ADMIN criado com sucesso.'),
          backgroundColor: Colors.green,
        ),
      );
    } on AuthException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Falha ao registrar: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } on PostgrestException catch (e) {
      final msg = (e.code == '42501')
          ? 'Sem permissao para concluir o perfil. Faca login com SUPER_ADMIN.'
          : 'Falha ao salvar perfil de acesso. ${e.message}';
      messenger.showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Erro inesperado ao registrar acesso.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Widget _buildLoginTab() {
    return Form(
      key: _formLogin,
      child: Column(
        children: [
          const SizedBox(height: 12),
          TextFormField(
            controller: _loginEmailCtrl,
            decoration: const InputDecoration(
              labelText: 'E-mail',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Informe o e-mail';
              return InputValidator.validateEmail(v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _loginSenhaCtrl,
            decoration: InputDecoration(
              labelText: 'Senha',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _ocultarLogin = !_ocultarLogin;
                  });
                },
                icon: Icon(
                  _ocultarLogin ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            obscureText: _ocultarLogin,
            validator: InputValidator.validateRequired,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _carregando ? null : _entrar,
              child: const Text('Entrar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCadastroTab() {
    return Form(
      key: _formCadastro,
      child: Column(
        children: [
          const SizedBox(height: 12),
          TextFormField(
            controller: _cadNomeCtrl,
            decoration: const InputDecoration(
              labelText: 'Nome completo',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Informe o nome completo';
              if (v.trim().length < 3) return 'Nome deve ter ao menos 3 caracteres';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cadUsuarioCtrl,
            decoration: const InputDecoration(
              labelText: 'Usuario (login interno)',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Informe o usuario';
              if (v.trim().length < 3) return 'Usuario deve ter ao menos 3 caracteres';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cadEmailCtrl,
            decoration: const InputDecoration(
              labelText: 'E-mail',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Informe o e-mail';
              return InputValidator.validateEmail(v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cadSenhaCtrl,
            decoration: InputDecoration(
              labelText: 'Senha forte',
              border: const OutlineInputBorder(),
              helperText: 'Minimo 8, com maiuscula, minuscula e numero',
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _ocultarCadastro = !_ocultarCadastro;
                  });
                },
                icon: Icon(
                  _ocultarCadastro ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            obscureText: _ocultarCadastro,
            validator: _validarSenhaForte,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cadConfirmarCtrl,
            decoration: InputDecoration(
              labelText: 'Confirmar senha',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _ocultarConfirmacao = !_ocultarConfirmacao;
                  });
                },
                icon: Icon(
                  _ocultarConfirmacao ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            obscureText: _ocultarConfirmacao,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Confirme a senha';
              if (v != _cadSenhaCtrl.text) return 'As senhas nao coincidem';
              return null;
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _carregando ? null : _registrarSuperAdmin,
              child: const Text('Criar acesso SUPER_ADMIN'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DefaultTabController(
                length: 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Controle de Acesso',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Entre com seu usuario para liberar operacoes administrativas.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    const TabBar(
                      tabs: [
                        Tab(text: 'Entrar'),
                        Tab(text: 'Registrar SUPER_ADMIN'),
                      ],
                    ),
                    SizedBox(
                      height: 430,
                      child: TabBarView(
                        children: [
                          _buildLoginTab(),
                          _buildCadastroTab(),
                        ],
                      ),
                    ),
                    if (_carregando)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: CircularProgressIndicator(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
