-- Migration: Lojas com geolocalizacao profissional e raio de entrega
-- Data: 2026-04-01

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS public.lojas (
  id_loja UUID PRIMARY KEY DEFAULT gen_random_uuid()
);

ALTER TABLE public.lojas
  ADD COLUMN IF NOT EXISTS nome TEXT,
  ADD COLUMN IF NOT EXISTS endereco_completo TEXT,
  ADD COLUMN IF NOT EXISTS cep TEXT,
  ADD COLUMN IF NOT EXISTS logradouro TEXT,
  ADD COLUMN IF NOT EXISTS numero TEXT,
  ADD COLUMN IF NOT EXISTS complemento TEXT,
  ADD COLUMN IF NOT EXISTS bairro TEXT,
  ADD COLUMN IF NOT EXISTS cidade TEXT,
  ADD COLUMN IF NOT EXISTS uf TEXT,
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS raio_maximo_km NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS whatsapp_loja TEXT,
  ADD COLUMN IF NOT EXISTS is_aberta BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS tipo_frete TEXT,
  ADD COLUMN IF NOT EXISTS valor_frete_base NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ADD COLUMN IF NOT EXISTS atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW();

UPDATE public.lojas
   SET nome = COALESCE(NULLIF(BTRIM(nome), ''), NULLIF(BTRIM(nome_loja), ''), 'Loja sem nome')
 WHERE nome IS NULL OR BTRIM(nome) = '';

UPDATE public.lojas
   SET endereco_completo = COALESCE(
     NULLIF(BTRIM(endereco_completo), ''),
     TRIM(CONCAT_WS(', ', NULLIF(BTRIM(logradouro), ''), NULLIF(BTRIM(numero), ''), NULLIF(BTRIM(bairro), ''), NULLIF(BTRIM(cidade), ''), NULLIF(BTRIM(uf), ''))),
     'Endereco nao informado'
   )
 WHERE endereco_completo IS NULL OR BTRIM(endereco_completo) = '';

UPDATE public.lojas
   SET whatsapp_loja = COALESCE(NULLIF(BTRIM(whatsapp_loja), ''), '00000000000')
 WHERE whatsapp_loja IS NULL OR BTRIM(whatsapp_loja) = '';

UPDATE public.lojas
   SET tipo_frete = COALESCE(NULLIF(BTRIM(tipo_frete), ''), NULLIF(BTRIM(tipo_calculo_frete), ''), 'POR_KM')
 WHERE tipo_frete IS NULL OR BTRIM(tipo_frete) = '';

UPDATE public.lojas
   SET valor_frete_base = COALESCE(
     valor_frete_base,
     CASE
       WHEN UPPER(COALESCE(tipo_frete, '')) = 'FIXO' THEN valor_frete_fixo
       WHEN UPPER(COALESCE(tipo_frete, '')) = 'POR_KM' THEN valor_frete_por_km
       ELSE COALESCE(valor_frete_fixo, valor_frete_por_km, 0)
     END,
     0
   )
 WHERE valor_frete_base IS NULL;

UPDATE public.lojas
   SET raio_maximo_km = COALESCE(raio_maximo_km, raio_maximo_km, 8)
 WHERE raio_maximo_km IS NULL;

ALTER TABLE public.lojas
  ALTER COLUMN nome SET NOT NULL,
  ALTER COLUMN endereco_completo SET NOT NULL,
  ALTER COLUMN whatsapp_loja SET NOT NULL,
  ALTER COLUMN tipo_frete SET NOT NULL,
  ALTER COLUMN tipo_frete SET DEFAULT 'POR_KM',
  ALTER COLUMN valor_frete_base SET NOT NULL,
  ALTER COLUMN valor_frete_base SET DEFAULT 0,
  ALTER COLUMN raio_maximo_km SET NOT NULL,
  ALTER COLUMN raio_maximo_km SET DEFAULT 8;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'ck_lojas_tipo_frete'
      AND conrelid = 'public.lojas'::regclass
  ) THEN
    ALTER TABLE public.lojas
      ADD CONSTRAINT ck_lojas_tipo_frete CHECK (tipo_frete IN ('FIXO', 'POR_KM'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'ck_lojas_valor_frete_base'
      AND conrelid = 'public.lojas'::regclass
  ) THEN
    ALTER TABLE public.lojas
      ADD CONSTRAINT ck_lojas_valor_frete_base CHECK (valor_frete_base >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'ck_lojas_raio_maximo_km'
      AND conrelid = 'public.lojas'::regclass
  ) THEN
    ALTER TABLE public.lojas
      ADD CONSTRAINT ck_lojas_raio_maximo_km CHECK (raio_maximo_km > 0);
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
      FROM public.usuarios
     WHERE auth_user_id = auth.uid()
       AND cargo = 'SUPER_ADMIN'
       AND is_ativo = TRUE
  );
END;
$$;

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
