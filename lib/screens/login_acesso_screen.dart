import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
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

  String _normalizarUsuario(String value) => value.trim().toUpperCase();
  String? get _emailRedirectTo => kIsWeb ? Uri.base.origin : null;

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

  String _mensagemFalhaCadastro(AuthException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Limite de envio de e-mail atingido. Aguarde alguns minutos e tente novamente.';
    }
    if (msg.contains('already') && msg.contains('registered')) {
      return 'Este e-mail ja esta cadastrado. Tente entrar ou recuperar o acesso.';
    }
    return 'Falha ao registrar: ${e.message}';
  }

  Future<void> _entrar() async {
    if (!_formLogin.currentState!.validate()) return;

    setState(() => _carregando = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final loginInformado = _loginEmailCtrl.text.trim();
      String? emailLogin;

      if (loginInformado.contains('@')) {
        emailLogin = loginInformado.toLowerCase();
      } else {
        final usuarioNormalizado = _normalizarUsuario(loginInformado);
        emailLogin = await _supabase.rpc(
          'fn_resolver_email_login',
          params: {'p_usuario': usuarioNormalizado},
        ) as String?;
      }

      if (emailLogin == null || emailLogin.trim().isEmpty) {
        throw const AuthException(
          'Usuario nao encontrado. Tente entrar com o e-mail cadastrado.',
        );
      }

      await _supabase.auth.signInWithPassword(
        email: emailLogin.trim().toLowerCase(),
        password: _loginSenhaCtrl.text,
      );

      try {
        await _supabase.rpc('fn_sync_usuario_logado');
      } catch (_) {
        // Se a funcao ainda nao estiver aplicada no banco, o login continua.
      }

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
    } on PostgrestException catch (e) {
      final msg = e.code == 'PGRST202'
          ? 'Funcao de login por usuario nao encontrada no banco. Aplique a migration 20260326_003_login_usuario_uppercase.sql.'
          : 'Falha ao consultar usuario de acesso. ${e.message}';
      messenger.showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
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
      final usuarioCadastro = _normalizarUsuario(_cadUsuarioCtrl.text);
      final emailCadastro = _cadEmailCtrl.text.trim().toLowerCase();
      final nomeCadastro = _cadNomeCtrl.text.trim();
      var precisaConfirmarEmail = false;

      final authResponse = await _supabase.auth.signUp(
        email: emailCadastro,
        password: _cadSenhaCtrl.text,
        emailRedirectTo: _emailRedirectTo,
        data: {
          'cargo': 'SUPER_ADMIN',
          'usuario': usuarioCadastro,
          'nome_completo': nomeCadastro,
        },
      );

      if (authResponse.session == null) {
        precisaConfirmarEmail = true;

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Cadastro realizado com sucesso. Verifique o e-mail de confirmacao em $emailCadastro (caixa de entrada e spam).',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 8),
          ),
        );
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            precisaConfirmarEmail
                ? 'Cadastro SUPER_ADMIN concluido. Confirme o e-mail enviado para $emailCadastro para finalizar o primeiro acesso.'
                : 'Cadastro SUPER_ADMIN concluido com sucesso.',
          ),
          backgroundColor: precisaConfirmarEmail ? Colors.orange : Colors.green,
          duration: const Duration(seconds: 8),
        ),
      );
    } on AuthException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(_mensagemFalhaCadastro(e)),
          backgroundColor: Colors.red,
        ),
      );
    } on PostgrestException catch (e) {
      final msg = (e.code == '42501')
          ? 'Sem permissao para concluir o cadastro de acesso.'
          : 'Falha ao registrar acesso. ${e.message}';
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
              labelText: 'Usuario ou e-mail',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [UpperCaseTextFormatter()],
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Informe o usuario ou e-mail';
              }
              if (!v.contains('@') && v.trim().length < 3) {
                return 'Usuario deve ter ao menos 3 caracteres';
              }
              return null;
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
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [UpperCaseTextFormatter()],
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
