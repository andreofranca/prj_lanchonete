# Arquitetura do Sistema - Lanchonete Controle

## 1) Contexto rapido
- Repositorio: prj_lanchonete
- Branch atual: backup/2026-03-25-auth-login-rls
- Branch base: main
- Plataforma: Flutter (web/mobile/desktop) + Supabase (Auth + Postgres + RLS)

## 2) Stack tecnico
- Frontend: Flutter (Material 3)
- Estado: StatefulWidget + StreamBuilder/FutureBuilder (sem provider/bloc)
- Backend: Supabase (Auth, Postgrest RPC, tabelas com RLS)
- Persistencia local no app: tambem existe dominio legado em memoria no main.dart
- Pacotes principais: supabase_flutter, http, url_launcher

## 3) Mapa de camadas

### 3.1 Camada de UI
- Tela de acesso: lib/screens/login_acesso_screen.dart
- Gestao de lojas: lib/screens/gestao_lojas_screen.dart
- Gestao de usuarios: lib/screens/gestao_usuarios_screen.dart
- Auditoria: lib/screens/auditoria_screen.dart
- Estoque de teste: lib/screens/teste_estoque_screen.dart
- Composicao principal e navegacao: lib/main.dart (AuthGate + NavigationBar)

### 3.2 Camada de dominio (models)
- Usuario: lib/models/usuario.dart
- Loja: lib/models/loja.dart
- Ingrediente: lib/models/ingrediente.dart
- AuditLog: lib/models/audit_log.dart
- Produto e outros modelos tambem aparecem no main.dart (dominio legado)

### 3.3 Camada de dados (repositories)
- UsuariosRepository: lib/repositories/usuarios_repository.dart
- LojasRepository: lib/repositories/lojas_repository.dart
- EstoqueRepository: lib/repositories/estoque_repository.dart
- AuditLogRepository: lib/repositories/audit_log_repository.dart
- PasswordResetRepository: lib/repositories/password_reset_repository.dart

### 3.4 Banco/Supabase
- Schema legado aberto: supabase/schema_inicial.sql
- Migrations ERP com RLS hardening: supabase/migrations/*.sql
- Auth via Supabase Auth + RPCs customizadas para sincronismo e login por usuario

## 4) Fluxo de execucao do app

### 4.1 Boot
1. main() inicializa Supabase com SUPABASE_URL e SUPABASE_ANON_KEY.
2. Se nao houver credenciais, sobe AppConfiguracaoInvalida.
3. AppLanchonete usa AuthGate como home.

### 4.2 AuthGate
1. Se LIBERAR_SISTEMA_TESTE=true, abre painel completo sem login.
2. Senao, escuta auth.onAuthStateChange.
3. Sem sessao: abre TelaLoginAcesso.
4. Com sessao: abre PainelTesteCompleto.

### 4.3 Login por usuario
1. Usuario informa login ou email em TelaLoginAcesso.
2. Se login sem @, app chama RPC fn_resolver_email_login.
3. Faz signInWithPassword(email, senha).
4. Em sucesso, tenta RPC fn_sync_usuario_logado.

### 4.4 Cadastro SUPER_ADMIN
1. TelaLoginAcesso faz signUp no Supabase Auth com metadata (cargo, usuario, nome_completo).
2. Se sem sessao, exige confirmacao de email.
3. Se com sessao, chama fn_sync_usuario_logado.

## 5) Arquitetura de dados (estado atual)

## 5.1 Linha moderna (ERP/RLS)
Principais tabelas na migration 20260325_001:
- lojas
- usuarios
- clientes
- produtos
- insumos
- ficha_tecnica
- estoque_insumos_loja
- pedidos
- itens_pedido
- movimentacao_estoque_loja
- fechamentos_diferenca

Complementos:
- audit_log + triggers (migration 20260325_002)
- password_reset_tokens + funcoes de reset (migration 20260325_002)
- login por usuario uppercase/fallback auth.users (20260326_003, 20260326_005, 20260326_006)
- hardening de claims + sync usuario logado (20260326_006)

## 5.2 Linha legada
schema_inicial.sql cria:
- ingredientes
- produtos
- itens_ficha_tecnica
- movimentacoes_estoque
Com politicas abertas para testes.

## 6) Inconsistencias arquiteturais (raiz provavel dos problemas)

1) Dupla arquitetura em paralelo
- main.dart mantem dominio legado em memoria (lista de usuarios, cardapio, pedidos etc).
- Ao mesmo tempo, telas administrativas usam repositorios Supabase.
Impacto: comportamento diferente por modulo e dificuldade de previsibilidade.

2) Divergencia de schema de estoque
- EstoqueRepository usa tabelas ingredientes e movimentacoes_estoque.
- Migration ERP privilegia insumos e movimentacao_estoque_loja.
Impacto: parte do app pode operar em tabela legada enquanto outra parte foi desenhada para schema ERP.

3) Fluxo de senha potencialmente desalinhado
- Login atual usa Supabase Auth (signInWithPassword).
- PasswordResetRepository/funcoes SQL atualizam senha_hash em public.usuarios.
Impacto: redefinir senha em public.usuarios pode nao alterar senha real em auth.users.

4) Dependencia alta de claims metadata para RLS
- Funcoes fn_cargo_atual/fn_id_loja_atual usam app_metadata/user_metadata + fallback auth.users.
Impacto: qualquer divergencia de metadata pode bloquear acesso por RLS.

5) Credenciais default no codigo
- main.dart contem valores default para SUPABASE_URL/SUPABASE_ANON_KEY.
Impacto: risco operacional e de seguranca em ambientes indevidos.

## 7) Evidencias objetivas
- Sem erros de analise estaticos no workspace (get_errors retornou 0).
- Problemas tendem a ser de integracao Auth/RLS/Schema e fluxo funcional, nao sintaxe.

## 8) Plano de correcao em 3 maos

### Frente A - Voce (produto e regra)
- Validar regra oficial: estoque deve usar ingredientes (legado) ou insumos (ERP)?
- Definir regra oficial de identidade: senha somente no Supabase Auth ou tambem em public.usuarios?
- Definir escopo inicial: modulo critico para fechar primeiro (login, usuarios, estoque, lojas).

### Frente B - Gemini-Pro (auditoria arquitetural)
- Revisar consistencia entre SQL migrations e repositorios Dart.
- Propor arquitetura alvo unica (remover legado em memoria e convergir schema).
- Propor estrategia de migracao segura e rollback.

### Frente C - Copilot (execucao tecnica)
- Aplicar refactor incremental no Flutter e SQL.
- Atualizar repositorios para schema alvo unico.
- Ajustar fluxos de login/reset/sync com testes de regressao.

## 9) Backlog tecnico priorizado

P0
- Escolher schema unico de estoque (ingredientes ou insumos) e alinhar repository + SQL.
- Unificar estrategia de senha para Supabase Auth.
- Garantir seed/bootstrap de SUPER_ADMIN sem quebrar RLS.

P1
- Extrair dominio legado do main.dart para models/repositories consistentes.
- Centralizar erros de Postgrest/Auth em camada de servico.
- Cobrir cenarios criticos com testes widget + integracao.

P2
- Revisar naming e convencoes (id/id_insumo/id_usuario etc).
- Endurecer seguranca de secrets por ambiente.

## 10) Perguntas que o Gemini deve responder
1. Qual arquitetura alvo recomendada para convergir legado + ERP com menor risco?
2. Como modelar reset de senha sem conflito entre auth.users e public.usuarios?
3. Qual estrategia de migracao de dados para estoque sem downtime?
4. Quais ajustes minimos de RLS para evitar lockout de admin?
5. Qual ordem ideal de deploy (SQL, app, dados) com rollback seguro?

## 11) Diagrama simplificado
```mermaid
flowchart TD
  A[Flutter App] --> B[AuthGate]
  B -->|Sem sessao| C[TelaLoginAcesso]
  B -->|Com sessao| D[PainelTesteCompleto]

  C --> E[Supabase Auth signIn/signUp]
  C --> F[RPC fn_resolver_email_login]
  C --> G[RPC fn_sync_usuario_logado]

  D --> H[TelaGestaoLojas]
  D --> I[TelaGestaoUsuarios]
  D --> J[TelaAuditoria]
  D --> K[TelaTesteEstoque]

  H --> L[(public.lojas)]
  I --> M[(public.usuarios)]
  I --> N[RPC reset senha]
  J --> O[(public.audit_log)]
  K --> P[(ingredientes/movimentacoes_estoque)]

  Q[(Migrations ERP: insumos/estoque_insumos_loja)] -. divergencia .- K
```

## 12) Como usar este documento com Gemini-Pro
- Enviar junto com o prompt em docs/prompt_gemini_pro_correcao.md.
- Pedir resposta em formato: diagnostico, arquitetura alvo, plano por fases, diff sugerido SQL e Dart.
