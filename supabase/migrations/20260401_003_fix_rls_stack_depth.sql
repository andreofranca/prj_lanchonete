-- Migration: Correcao de recursao RLS (stack depth) em funcoes de contexto
-- Data: 2026-04-01
-- Objetivo:
-- 1) Evitar recursao ao consultar public.usuarios dentro de fn_cargo_atual/fn_id_loja_atual.
-- 2) Manter SUPER_ADMIN funcional via auth_user_id + fallback por claims.

-- IMPORTANTE:
-- Execute no SQL Editor do Supabase como role postgres.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_cargo_atual()
RETURNS TEXT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cargo TEXT;
BEGIN
  SELECT UPPER(COALESCE(u.cargo, ''))
    INTO v_cargo
    FROM public.usuarios u
   WHERE u.auth_user_id = auth.uid()
     AND u.is_ativo = TRUE
   LIMIT 1;

  IF COALESCE(v_cargo, '') <> '' THEN
    RETURN v_cargo;
  END IF;

  RETURN COALESCE(
    auth.jwt() -> 'app_metadata' ->> 'cargo',
    auth.jwt() -> 'user_metadata' ->> 'cargo',
    (
      SELECT UPPER(COALESCE(au.raw_user_meta_data ->> 'cargo', ''))
      FROM auth.users au
      WHERE au.id = auth.uid()
    ),
    ''
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_id_loja_atual()
RETURNS UUID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id_loja UUID;
BEGIN
  SELECT u.id_loja
    INTO v_id_loja
    FROM public.usuarios u
   WHERE u.auth_user_id = auth.uid()
     AND u.is_ativo = TRUE
   LIMIT 1;

  IF v_id_loja IS NOT NULL THEN
    RETURN v_id_loja;
  END IF;

  RETURN COALESCE(
    NULLIF(auth.jwt() -> 'app_metadata' ->> 'id_loja', '')::UUID,
    NULLIF(auth.jwt() -> 'user_metadata' ->> 'id_loja', '')::UUID,
    (
      SELECT NULLIF(COALESCE(au.raw_user_meta_data ->> 'id_loja', ''), '')::UUID
      FROM auth.users au
      WHERE au.id = auth.uid()
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
  SELECT public.fn_cargo_atual() = 'SUPER_ADMIN';
$$;

REVOKE ALL ON FUNCTION public.fn_cargo_atual() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fn_id_loja_atual() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fn_is_super_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_cargo_atual() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_id_loja_atual() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_is_super_admin() TO anon, authenticated;

COMMIT;
