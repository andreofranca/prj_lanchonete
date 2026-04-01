# Briefing unico para Gemini-Pro

Voce e um arquiteto de software senior, especialista em Flutter + Supabase (Auth, Postgres, RLS).

Quero sua ajuda para diagnosticar e corrigir inconsistencias arquiteturais no projeto.

## Projeto
- Nome: prj_lanchonete (lanchonete_controle)
- Branch atual: backup/2026-03-25-auth-login-rls
- Stack: Flutter + Supabase
- Objetivo: fechar arquitetura unica, corrigir Auth/RLS/Schema e reduzir regressao

## Resumo tecnico atual

### Aplicacao
- Flutter Material 3.
- Inicializacao do Supabase no main.
- AuthGate decide entre tela de login e painel principal.
- Existe modo de bypass via LIBERAR_SISTEMA_TESTE.

### UI principal
- login_acesso_screen.dart: login por usuario/email, signUp SUPER_ADMIN, RPC de sync.
- gestao_lojas_screen.dart: CRUD de lojas.
- gestao_usuarios_screen.dart: CRUD de usuarios + reset senha.
- auditoria_screen.dart: leitura de audit_log.
- teste_estoque_screen.dart: estoque com streams.

### Dados e repositorios
- usuarios_repository.dart -> tabela usuarios.
- lojas_repository.dart -> tabela lojas.
- audit_log_repository.dart -> tabela audit_log.
- estoque_repository.dart -> usa ingredientes e movimentacoes_estoque.
- password_reset_repository.dart -> RPCs fn_gerar_token_reset, fn_aplicar_reset_senha, fn_definir_senha_usuario.

### SQL migrations relevantes
- 20260325_001_franquia_profissional_erp_admin.sql:
  cria modelo ERP multi-loja com insumos, estoque_insumos_loja, movimentacao_estoque_loja, pedidos, RLS forte.
- 20260325_002_auditoria_reset_senha.sql:
  audit_log, password_reset_tokens, funcoes de reset de senha.
- 20260326_003/005/006:
  login por usuario uppercase, fallback auth.users, sync do usuario autenticado, hardening de claims e RLS.

### Inconsistencias detectadas
1) Dupla arquitetura em paralelo:
- dominio legado em memoria no main.dart
- modulos administrativos em Supabase

2) Divergencia de schema de estoque:
- app usando ingredientes/movimentacoes_estoque
- ERP usando insumos/estoque_insumos_loja/movimentacao_estoque_loja

3) Possivel conflito de senha:
- login via Supabase Auth
- reset atualiza senha_hash em public.usuarios

4) Dependencia de metadata/claims para RLS:
- risco de lockout por inconsistencias de claim.

## O que preciso de voce (Gemini)
1. Diagnostico das causas-raiz por severidade (P0/P1/P2).
2. Arquitetura alvo recomendada (camadas, auth, schema, fluxo).
3. Plano de migracao por fases com rollback.
4. Patches SQL sugeridos.
5. Refactors Dart sugeridos por arquivo.
6. Plano de testes (unit, widget, integracao).
7. Checklist de validacao pre-go-live.

## Regras da resposta
- Priorize seguranca e consistencia de dados.
- Nao assuma coexistencia eterna de legado e ERP.
- Trate login por usuario, reset de senha e sincronismo de perfil como critico.
- Se houver alternativas, compare e recomende uma.

## Formato obrigatorio da resposta
- Secao A: Causas-raiz (P0/P1/P2)
- Secao B: Arquitetura alvo
- Secao C: Plano de execucao em 7 dias
- Secao D: Patches SQL sugeridos
- Secao E: Refactors Dart sugeridos
- Secao F: Checklist de validacao e go-live
