# ERP Lanchonete Pro

Sistema de gestão para lanchonetes e delivery, em **Flutter + Supabase (PostgreSQL)** — projeto pessoal de André de Oliveira França, nascido da experiência de quem passou 18 anos construindo ERP corporativo em Oracle e quis aplicar o mesmo rigor de regra de negócio num produto próprio.

> Este repositório é a base histórica do projeto. A evolução estrutural para comida caseira/quentinhas vive em [quentinhas-pro](https://github.com/andreofranca/quentinhas-pro).

## O que o sistema cobre

- **Produtos e ingredientes** — cadastro e edição com ficha técnica (ingredientes por produto)
- **Controle de estoque** — saldo atual, custo unitário e histórico de movimentações com auditoria
- **Ponto de venda (protótipo)** — fluxo cozinha → caixa → concluídos/cancelados
- **Funcionários (protótipo)** — cadastro com ativação/desativação e validação de administrador

## Arquitetura

- **Flutter** (Android, iOS, web e desktop a partir da mesma base) — telas em `lib/screens`, modelos em `lib/models`, acesso a dados em `lib/repositories`
- **Supabase/PostgreSQL** — schema e migrações em `supabase/`, com a regra de negócio pesada no banco (constraints, transições de estado e idempotência), do jeito que um DBA Oracle faria
- **Documentação de engenharia** em `docs/` — domínio, regras de negócio, invariantes, decisões e dívida técnica registrados

## Como rodar

```bash
flutter pub get
flutter run
```

As credenciais do Supabase vão em arquivo local de defines (veja `dart_defines.local.example.json`) — nunca no repositório.

## Autor

André de Oliveira França — Especialista Oracle | Desenvolvedor Back-end Sênior
[LinkedIn](https://www.linkedin.com/in/andre-o-franca) · [GitHub](https://github.com/andreofranca)
