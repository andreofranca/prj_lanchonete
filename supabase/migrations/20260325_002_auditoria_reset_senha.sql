-- Migration: Auditoria de Usuários + Reset de Senha
-- Data: 2026-03-25

-- =====================================================
-- 1) TABELA DE AUDITORIA
-- =====================================================

CREATE TABLE IF NOT EXISTS public.audit_log (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  tabela      TEXT        NOT NULL,
  operacao    TEXT        NOT NULL CHECK (operacao IN ('INSERT', 'UPDATE', 'DELETE')),
  id_registro TEXT        NOT NULL,
  dados_antigos JSONB,
  dados_novos   JSONB,
  criado_em   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_log_tabela_data
  ON public.audit_log(tabela, criado_em DESC);
CREATE INDEX IF NOT EXISTS idx_audit_log_id_registro
  ON public.audit_log(id_registro);

ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_audit_log_super_admin ON public.audit_log;
CREATE POLICY p_audit_log_super_admin ON public.audit_log
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

-- =====================================================
-- 2) TRIGGERS DE AUDITORIA
-- =====================================================

-- Auditoria para a tabela usuarios
CREATE OR REPLACE FUNCTION public.fn_auditoria_usuarios()
RETURNS TRIGGER
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.audit_log (tabela, operacao, id_registro, dados_antigos, dados_novos)
  VALUES (
    'usuarios',
    TG_OP,
    COALESCE(NEW.id_usuario, OLD.id_usuario)::TEXT,
    CASE WHEN TG_OP = 'INSERT' THEN NULL ELSE to_jsonb(OLD) END,
    CASE WHEN TG_OP = 'DELETE' THEN NULL ELSE to_jsonb(NEW) END
  );
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_usuarios_auditoria ON public.usuarios;
CREATE TRIGGER trg_usuarios_auditoria
AFTER INSERT OR UPDATE OR DELETE ON public.usuarios
FOR EACH ROW EXECUTE FUNCTION public.fn_auditoria_usuarios();

-- Auditoria para a tabela lojas
CREATE OR REPLACE FUNCTION public.fn_auditoria_lojas()
RETURNS TRIGGER
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.audit_log (tabela, operacao, id_registro, dados_antigos, dados_novos)
  VALUES (
    'lojas',
    TG_OP,
    COALESCE(NEW.id_loja, OLD.id_loja)::TEXT,
    CASE WHEN TG_OP = 'INSERT' THEN NULL ELSE to_jsonb(OLD) END,
    CASE WHEN TG_OP = 'DELETE' THEN NULL ELSE to_jsonb(NEW) END
  );
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_lojas_auditoria ON public.lojas;
CREATE TRIGGER trg_lojas_auditoria
AFTER INSERT OR UPDATE OR DELETE ON public.lojas
FOR EACH ROW EXECUTE FUNCTION public.fn_auditoria_lojas();

-- =====================================================
-- 3) TABELA DE RESET DE SENHA
-- =====================================================

CREATE TABLE IF NOT EXISTS public.password_reset_tokens (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  id_usuario  UUID        NOT NULL REFERENCES public.usuarios(id_usuario) ON DELETE CASCADE,
  token       TEXT        NOT NULL UNIQUE DEFAULT encode(gen_random_bytes(32), 'hex'),
  expires_at  TIMESTAMPTZ NOT NULL DEFAULT NOW() + INTERVAL '1 hour',
  usado       BOOLEAN     NOT NULL DEFAULT FALSE,
  criado_em   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_prt_usuario
  ON public.password_reset_tokens(id_usuario);
CREATE INDEX IF NOT EXISTS idx_prt_token
  ON public.password_reset_tokens(token);

ALTER TABLE public.password_reset_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.password_reset_tokens FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_prt_super_admin ON public.password_reset_tokens;
CREATE POLICY p_prt_super_admin ON public.password_reset_tokens
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

-- =====================================================
-- 4) FUNÇÕES DE RESET DE SENHA
-- =====================================================

-- Gera token de reset para um usuario (invalida os anteriores)
CREATE OR REPLACE FUNCTION public.fn_gerar_token_reset(p_id_usuario UUID)
RETURNS TEXT
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
DECLARE
  v_token TEXT;
BEGIN
  IF NOT public.fn_is_super_admin() THEN
    RAISE EXCEPTION 'Permissão negada: apenas SUPER_ADMIN pode gerar tokens de reset';
  END IF;

  -- Invalida tokens anteriores não utilizados
  UPDATE public.password_reset_tokens
     SET usado = TRUE
   WHERE id_usuario = p_id_usuario AND usado = FALSE;

  -- Gera token seguro de 32 bytes
  v_token := encode(gen_random_bytes(32), 'hex');

  INSERT INTO public.password_reset_tokens (id_usuario, token)
  VALUES (p_id_usuario, v_token);

  RETURN v_token;
END;
$$;

-- Aplica reset de senha via token (valida expiração e uso único)
CREATE OR REPLACE FUNCTION public.fn_aplicar_reset_senha(
  p_token    TEXT,
  p_nova_senha TEXT
)
RETURNS BOOLEAN
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
DECLARE
  v_id_usuario UUID;
BEGIN
  SELECT id_usuario INTO v_id_usuario
    FROM public.password_reset_tokens
   WHERE token      = p_token
     AND usado      = FALSE
     AND expires_at > NOW();

  IF v_id_usuario IS NULL THEN
    RETURN FALSE;
  END IF;

  -- Marca token como utilizado
  UPDATE public.password_reset_tokens
     SET usado = TRUE
   WHERE token = p_token;

  -- Atualiza senha com hash bcrypt
  UPDATE public.usuarios
     SET senha_hash = crypt(p_nova_senha, gen_salt('bf'))
   WHERE id_usuario = v_id_usuario;

  RETURN TRUE;
END;
$$;

-- Define senha diretamente (somente SUPER_ADMIN)
CREATE OR REPLACE FUNCTION public.fn_definir_senha_usuario(
  p_id_usuario UUID,
  p_nova_senha TEXT
)
RETURNS VOID
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  IF NOT public.fn_is_super_admin() THEN
    RAISE EXCEPTION 'Permissão negada: apenas SUPER_ADMIN pode redefinir senhas';
  END IF;

  UPDATE public.usuarios
     SET senha_hash = crypt(p_nova_senha, gen_salt('bf'))
   WHERE id_usuario = p_id_usuario;
END;
$$;
