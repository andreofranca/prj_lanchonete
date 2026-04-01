-- Migration: Hardening de auth/claims + sync de perfil para RLS
-- Data: 2026-03-26

-- Objetivos:
-- 1) Login por usuario funcionar mesmo sem registro em public.usuarios.
-- 2) SUPER_ADMIN ser reconhecido no RLS mesmo quando claim nao vier no JWT.
-- 3) Sincronizar automaticamente o usuario autenticado em public.usuarios.

CREATE OR REPLACE FUNCTION public.fn_cargo_atual()
RETURNS TEXT
LANGUAGE sql
STABLE
AS $$
  SELECT COALESCE(
    auth.jwt() -> 'app_metadata' ->> 'cargo',
    auth.jwt() -> 'user_metadata' ->> 'cargo',
    (
      SELECT UPPER(COALESCE(au.raw_user_meta_data ->> 'cargo', ''))
      FROM auth.users au
      WHERE au.id = auth.uid()
    ),
    ''
  );
$$;

CREATE OR REPLACE FUNCTION public.fn_id_loja_atual()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$
  SELECT NULLIF(
    COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'id_loja',
      auth.jwt() -> 'user_metadata' ->> 'id_loja',
      (
        SELECT COALESCE(au.raw_user_meta_data ->> 'id_loja', '')
        FROM auth.users au
        WHERE au.id = auth.uid()
      ),
      ''
    ),
    ''
  )::UUID;
$$;

CREATE OR REPLACE FUNCTION public.fn_is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
  SELECT public.fn_cargo_atual() = 'SUPER_ADMIN';
$$;

CREATE OR REPLACE FUNCTION public.fn_resolver_email_login(p_usuario TEXT)
RETURNS TEXT
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
DECLARE
  v_email TEXT;
BEGIN
  SELECT LOWER(BTRIM(u.email))
    INTO v_email
    FROM public.usuarios u
   WHERE u.usuario = UPPER(BTRIM(p_usuario))
     AND u.is_ativo = TRUE
     AND u.email IS NOT NULL
     AND BTRIM(u.email) <> ''
   LIMIT 1;

  IF v_email IS NOT NULL AND BTRIM(v_email) <> '' THEN
    RETURN v_email;
  END IF;

  SELECT LOWER(BTRIM(au.email))
    INTO v_email
    FROM auth.users au
   WHERE UPPER(COALESCE(au.raw_user_meta_data ->> 'usuario', '')) = UPPER(BTRIM(p_usuario))
     AND au.email_confirmed_at IS NOT NULL
     AND au.email IS NOT NULL
     AND BTRIM(au.email) <> ''
   ORDER BY au.created_at DESC
   LIMIT 1;

  IF v_email IS NULL OR BTRIM(v_email) = '' THEN
    RETURN NULL;
  END IF;

  RETURN v_email;
END;
$$;

REVOKE ALL ON FUNCTION public.fn_resolver_email_login(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_resolver_email_login(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION public.fn_resolver_email_login(TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_sync_usuario_logado()
RETURNS VOID
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
DECLARE
  v_usuario TEXT;
  v_nome TEXT;
  v_email TEXT;
  v_cargo TEXT;
  v_id_loja UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN;
  END IF;

  v_usuario := UPPER(BTRIM(COALESCE(
    auth.jwt() -> 'user_metadata' ->> 'usuario',
    auth.jwt() -> 'app_metadata' ->> 'usuario',
    (
      SELECT COALESCE(au.raw_user_meta_data ->> 'usuario', '')
      FROM auth.users au
      WHERE au.id = auth.uid()
    )
  )));

  v_email := LOWER(BTRIM(COALESCE(
    auth.jwt() ->> 'email',
    (
      SELECT COALESCE(au.email, '')
      FROM auth.users au
      WHERE au.id = auth.uid()
    )
  )));

  IF v_usuario = '' OR v_email = '' THEN
    RETURN;
  END IF;

  v_cargo := UPPER(BTRIM(COALESCE(public.fn_cargo_atual(), '')));
  IF v_cargo NOT IN ('SUPER_ADMIN', 'ADMIN', 'FUNCIONARIO') THEN
    v_cargo := 'FUNCIONARIO';
  END IF;

  v_nome := BTRIM(COALESCE(
    auth.jwt() -> 'user_metadata' ->> 'nome_completo',
    auth.jwt() -> 'app_metadata' ->> 'nome_completo',
    (
      SELECT COALESCE(au.raw_user_meta_data ->> 'nome_completo', '')
      FROM auth.users au
      WHERE au.id = auth.uid()
    ),
    split_part(v_email, '@', 1)
  ));

  v_id_loja := public.fn_id_loja_atual();
  IF v_cargo = 'SUPER_ADMIN' THEN
    v_id_loja := NULL;
  END IF;

  INSERT INTO public.usuarios (
    usuario,
    nome_completo,
    cargo,
    id_loja,
    email,
    is_ativo
  )
  VALUES (
    v_usuario,
    v_nome,
    v_cargo,
    v_id_loja,
    v_email,
    TRUE
  )
  ON CONFLICT (usuario)
  DO UPDATE SET
    nome_completo = EXCLUDED.nome_completo,
    cargo = EXCLUDED.cargo,
    id_loja = EXCLUDED.id_loja,
    email = EXCLUDED.email,
    is_ativo = TRUE,
    atualizado_em = NOW();
END;
$$;

REVOKE ALL ON FUNCTION public.fn_sync_usuario_logado() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_sync_usuario_logado() TO authenticated;
