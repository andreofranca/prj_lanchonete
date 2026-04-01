-- Migration: Fallback do login por usuario para auth.users
-- Data: 2026-03-26

-- Objetivo:
-- 1) Manter prioridade na tabela public.usuarios quando o perfil existe e esta ativo.
-- 2) Permitir login por usuario mesmo sem registro em public.usuarios,
--    consultando auth.users (usuario em raw_user_meta_data) para contas com e-mail confirmado.

CREATE OR REPLACE FUNCTION public.fn_resolver_email_login(p_usuario TEXT)
RETURNS TEXT
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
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
