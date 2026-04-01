-- Migration: Login por usuario + normalizacao de usuario em uppercase
-- Data: 2026-03-26

-- =====================================================
-- 1) Normaliza campo usuario para uppercase no banco
-- =====================================================

CREATE OR REPLACE FUNCTION public.fn_normalizar_usuario_upper()
RETURNS TRIGGER
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  NEW.usuario := UPPER(BTRIM(NEW.usuario));
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_usuarios_normalizar_upper ON public.usuarios;
CREATE TRIGGER trg_usuarios_normalizar_upper
BEFORE INSERT OR UPDATE OF usuario ON public.usuarios
FOR EACH ROW
EXECUTE FUNCTION public.fn_normalizar_usuario_upper();

UPDATE public.usuarios
   SET usuario = UPPER(BTRIM(usuario))
 WHERE usuario IS NOT NULL
   AND usuario <> UPPER(BTRIM(usuario));

-- =====================================================
-- 2) Resolve email a partir do usuario para login
-- =====================================================

CREATE OR REPLACE FUNCTION public.fn_resolver_email_login(p_usuario TEXT)
RETURNS TEXT
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
DECLARE
  v_email TEXT;
BEGIN
  SELECT u.email
    INTO v_email
    FROM public.usuarios u
   WHERE u.usuario = UPPER(BTRIM(p_usuario))
     AND u.is_ativo = TRUE
   LIMIT 1;

  IF v_email IS NULL OR BTRIM(v_email) = '' THEN
    RETURN NULL;
  END IF;

  RETURN LOWER(BTRIM(v_email));
END;
$$;

REVOKE ALL ON FUNCTION public.fn_resolver_email_login(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_resolver_email_login(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION public.fn_resolver_email_login(TEXT) TO authenticated;
