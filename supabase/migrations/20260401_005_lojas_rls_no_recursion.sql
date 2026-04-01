-- Migration: Remocao de recursao RLS em lojas
-- Data: 2026-04-01
-- Objetivo:
-- 1) Evitar qualquer leitura de public.usuarios dentro da policy de lojas.
-- 2) Validar SUPER_ADMIN apenas por claims JWT (app_metadata/user_metadata)
--    com fallback em auth.users (raw_user_meta_data) sem tocar em tabelas com RLS.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_cargo_claim_atual()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT UPPER(
    COALESCE(
      NULLIF(auth.jwt() -> 'app_metadata' ->> 'cargo', ''),
      NULLIF(auth.jwt() -> 'user_metadata' ->> 'cargo', ''),
      NULLIF(
        (
          SELECT COALESCE(au.raw_user_meta_data ->> 'cargo', '')
          FROM auth.users au
          WHERE au.id = auth.uid()
          LIMIT 1
        ),
        ''
      ),
      ''
    )
  );
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.fn_cargo_claim_atual() = 'SUPER_ADMIN';
$$;

CREATE OR REPLACE FUNCTION public.fn_is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.fn_cargo_claim_atual() = 'SUPER_ADMIN';
$$;

REVOKE ALL ON FUNCTION public.fn_cargo_claim_atual() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_super_admin() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fn_is_super_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_cargo_claim_atual() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_is_super_admin() TO anon, authenticated;

ALTER TABLE public.lojas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lojas FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_lojas_super_admin_crud ON public.lojas;
DROP POLICY IF EXISTS p_lojas_super_admin_all ON public.lojas;
DROP POLICY IF EXISTS p_lojas_admin_select ON public.lojas;
DROP POLICY IF EXISTS "SuperAdmin gerencia lojas" ON public.lojas;

CREATE POLICY p_lojas_super_admin_crud
ON public.lojas
FOR ALL
TO authenticated
USING (public.is_super_admin())
WITH CHECK (public.is_super_admin());

COMMIT;
