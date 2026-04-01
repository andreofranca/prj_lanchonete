-- Migration: Ajuste de claims para RLS (app_metadata + user_metadata)
-- Data: 2026-03-26

-- Em alguns fluxos de cadastro (signUp com data), cargo/id_loja ficam em user_metadata.
-- O RLS atual lia apenas app_metadata e bloqueava operacoes de SUPER_ADMIN.

CREATE OR REPLACE FUNCTION public.fn_cargo_atual()
RETURNS TEXT AS $$
  SELECT COALESCE(
    auth.jwt() -> 'app_metadata' ->> 'cargo',
    auth.jwt() -> 'user_metadata' ->> 'cargo',
    ''
  );
$$ LANGUAGE sql STABLE;

CREATE OR REPLACE FUNCTION public.fn_id_loja_atual()
RETURNS UUID AS $$
  SELECT NULLIF(
    COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'id_loja',
      auth.jwt() -> 'user_metadata' ->> 'id_loja',
      ''
    ),
    ''
  )::UUID;
$$ LANGUAGE sql STABLE;
