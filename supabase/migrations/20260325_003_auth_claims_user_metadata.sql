-- Migration: Auth claims por user_metadata para liberar RLS apos login
-- Data: 2026-03-25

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
