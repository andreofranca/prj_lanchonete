# Prompt pronto para Gemini-Pro

Voce e um arquiteto de software senior, especialista em Flutter + Supabase (Auth, Postgres, RLS).

Quero sua ajuda para diagnosticar e corrigir inconsistencias arquiteturais no projeto.
Analise o documento de arquitetura anexado e responda de forma objetiva e tecnica.

## Contexto
- Projeto: lanchonete_controle
- Stack: Flutter + Supabase
- Documento base: docs/arquitetura_sistema_gemini.md
- Objetivo: fechar uma arquitetura unica, corrigir Auth/RLS/Schema e reduzir risco de regressao.

## O que voce deve entregar
1. Diagnostico das causas-raiz (prioridade por severidade).
2. Arquitetura alvo recomendada (camadas, fluxos, schema, auth).
3. Plano de migracao em fases com rollback.
4. Lista de mudancas SQL (migrations novas ou ajustes nas atuais).
5. Lista de mudancas Dart (arquivos e responsabilidades).
6. Riscos e validacoes obrigatorias antes de producao.
7. Plano de testes (unitario, widget, integracao).

## Regras de resposta
- Priorize seguranca e consistencia de dados.
- Nao assuma que schema legado e ERP podem coexistir para sempre.
- Trate login por usuario, reset de senha e sincronismo de perfil como fluxo critico.
- Se houver alternativas, compare prós/contras e recomende uma.

## Foco especial
- Divergencia entre tabelas de estoque (ingredientes vs insumos/estoque_insumos_loja).
- Conflito potencial entre senha em auth.users e senha_hash em public.usuarios.
- Dependencia de claims metadata para RLS.

## Formato da resposta (obrigatorio)
- Secao A: Causas-raiz (P0/P1/P2)
- Secao B: Arquitetura alvo (com diagrama textual)
- Secao C: Plano de execucao em 7 dias
- Secao D: Patches SQL sugeridos
- Secao E: Refactors Dart sugeridos
- Secao F: Checklist de validacao e go-live

Se for necessario, pode sugerir pseudo-codigo e SQL exemplificativo.