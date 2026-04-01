-- Migration: Auto-sync de perfil publico a partir do Supabase Auth
-- Data: 2026-04-01
-- Objetivo:
-- 1) Reduzir dependencia de sync via frontend.
-- 2) Tornar RLS resiliente lendo cargo/id_loja da tabela public.usuarios.
-- 3) Vincular usuarios existentes ao auth.uid() por auth_user_id.

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS auth_user_id UUID;

CREATE UNIQUE INDEX IF NOT EXISTS ux_usuarios_auth_user_id
  ON public.usuarios(auth_user_id)
  WHERE auth_user_id IS NOT NULL;

-- Backfill inicial por e-mail (quando houver correspondencia exata e auth_user_id ausente)
UPDATE public.usuarios u
   SET auth_user_id = au.id
  FROM auth.users au
 WHERE u.auth_user_id IS NULL
   AND u.email IS NOT NULL
   AND au.email IS NOT NULL
   AND LOWER(BTRIM(u.email)) = LOWER(BTRIM(au.email));

CREATE OR REPLACE FUNCTION public.fn_cargo_atual()
RETURNS TEXT
LANGUAGE sql
STABLE
AS $$
  SELECT COALESCE(
    (
      SELECT UPPER(COALESCE(u.cargo, ''))
      FROM public.usuarios u
      WHERE u.auth_user_id = auth.uid()
        AND u.is_ativo = TRUE
      LIMIT 1
    ),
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
  SELECT COALESCE(
    (
      SELECT u.id_loja
      FROM public.usuarios u
      WHERE u.auth_user_id = auth.uid()
        AND u.is_ativo = TRUE
      LIMIT 1
    ),
    NULLIF(auth.jwt() -> 'app_metadata' ->> 'id_loja', '')::UUID,
    NULLIF(auth.jwt() -> 'user_metadata' ->> 'id_loja', '')::UUID,
    (
      SELECT NULLIF(COALESCE(au.raw_user_meta_data ->> 'id_loja', ''), '')::UUID
      FROM auth.users au
      WHERE au.id = auth.uid()
    )
  );
$$;

CREATE OR REPLACE FUNCTION public.fn_is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
  SELECT public.fn_cargo_atual() = 'SUPER_ADMIN';
$$;

CREATE OR REPLACE FUNCTION public.fn_sync_usuario_auth_trigger()
RETURNS TRIGGER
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
  v_id_existente UUID;
BEGIN
  v_usuario := UPPER(BTRIM(COALESCE(new.raw_user_meta_data ->> 'usuario', '')));
  v_email := LOWER(BTRIM(COALESCE(new.email, '')));

  IF v_usuario = '' AND v_email <> '' THEN
    v_usuario := UPPER(split_part(v_email, '@', 1));
  END IF;

  IF v_usuario = '' OR v_email = '' THEN
    RETURN new;
  END IF;

  v_cargo := UPPER(BTRIM(COALESCE(new.raw_user_meta_data ->> 'cargo', 'FUNCIONARIO')));
  IF v_cargo NOT IN ('SUPER_ADMIN', 'ADMIN', 'FUNCIONARIO') THEN
    v_cargo := 'FUNCIONARIO';
  END IF;

  v_nome := BTRIM(COALESCE(
    new.raw_user_meta_data ->> 'nome_completo',
    split_part(v_email, '@', 1)
  ));

  BEGIN
    v_id_loja := NULLIF(BTRIM(COALESCE(new.raw_user_meta_data ->> 'id_loja', '')), '')::UUID;
  EXCEPTION
    WHEN others THEN
      v_id_loja := NULL;
  END;

  IF v_cargo = 'SUPER_ADMIN' THEN
    v_id_loja := NULL;
  END IF;

  SELECT u.id_usuario
    INTO v_id_existente
    FROM public.usuarios u
   WHERE u.usuario = v_usuario
   LIMIT 1;

  IF v_id_existente IS NOT NULL THEN
    UPDATE public.usuarios
       SET auth_user_id = new.id,
           nome_completo = v_nome,
           cargo = v_cargo,
           id_loja = v_id_loja,
           email = v_email,
           is_ativo = TRUE,
           atualizado_em = NOW()
     WHERE id_usuario = v_id_existente;
  ELSE
    INSERT INTO public.usuarios (
      auth_user_id,
      usuario,
      nome_completo,
      cargo,
      id_loja,
      email,
      is_ativo
    )
    VALUES (
      new.id,
      v_usuario,
      v_nome,
      v_cargo,
      v_id_loja,
      v_email,
      TRUE
    );
  END IF;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS trg_auth_users_sync_public_usuarios ON auth.users;
CREATE TRIGGER trg_auth_users_sync_public_usuarios
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.fn_sync_usuario_auth_trigger();
