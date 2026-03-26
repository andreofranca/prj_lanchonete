-- Migration: Franquia Profissional - ERP/Admin
-- Data: 2026-03-25
-- Objetivo:
-- 1) Multi-loja com estoque independente por unidade
-- 2) CRM de clientes
-- 3) Fichas tecnicas e insumos por loja
-- 4) RLS obrigatorio com SUPER_ADMIN

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =====================================================
-- 1) TABELAS PRINCIPAIS
-- =====================================================

CREATE TABLE IF NOT EXISTS public.lojas (
  id_loja UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome_loja TEXT NOT NULL,
  cnpj TEXT UNIQUE,

  cep TEXT,
  logradouro TEXT,
  numero TEXT,
  complemento TEXT,
  bairro TEXT,
  cidade TEXT,
  uf TEXT,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,

  tipo_calculo_frete TEXT NOT NULL DEFAULT 'POR_KM'
    CHECK (tipo_calculo_frete IN ('FIXO', 'POR_KM')),
  valor_frete_fixo NUMERIC(10,2),
  valor_frete_por_km NUMERIC(10,2),
  raio_maximo_km NUMERIC(10,2) NOT NULL DEFAULT 8.00,

  whatsapp_loja TEXT NOT NULL,
  email_loja TEXT,
  telefone_loja TEXT,

  is_aberta BOOLEAN NOT NULL DEFAULT TRUE,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.clientes (
  telefone TEXT PRIMARY KEY,
  nome TEXT NOT NULL,
  total_gasto NUMERIC(12,2) NOT NULL DEFAULT 0,
  quantidade_pedidos INTEGER NOT NULL DEFAULT 0,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.usuarios (
  id_usuario UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_loja UUID NULL REFERENCES public.lojas(id_loja) ON DELETE SET NULL,

  usuario TEXT NOT NULL UNIQUE,
  senha_hash TEXT,
  nome_completo TEXT NOT NULL,
  cargo TEXT NOT NULL CHECK (cargo IN ('SUPER_ADMIN', 'ADMIN', 'FUNCIONARIO')),

  cpf TEXT,
  telefone TEXT,
  email TEXT,
  is_ativo BOOLEAN NOT NULL DEFAULT TRUE,

  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT ck_super_admin_sem_loja
    CHECK (
      (cargo = 'SUPER_ADMIN' AND id_loja IS NULL)
      OR (cargo IN ('ADMIN', 'FUNCIONARIO') AND id_loja IS NOT NULL)
    )
);

-- Reaproveita tabela produtos existente, adicionando colunas faltantes quando necessario.
ALTER TABLE public.produtos
  ADD COLUMN IF NOT EXISTS descricao TEXT,
  ADD COLUMN IF NOT EXISTS imagem_url TEXT,
  ADD COLUMN IF NOT EXISTS ativo BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE IF NOT EXISTS public.insumos (
  id_insumo UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome_insumo TEXT NOT NULL UNIQUE,
  unidade_medida TEXT NOT NULL,
  custo_unitario NUMERIC(12,3) NOT NULL DEFAULT 0,
  ativo BOOLEAN NOT NULL DEFAULT TRUE,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.ficha_tecnica (
  id_produto UUID NOT NULL REFERENCES public.produtos(id) ON DELETE CASCADE,
  id_insumo UUID NOT NULL REFERENCES public.insumos(id_insumo) ON DELETE RESTRICT,
  quantidade_insumo NUMERIC(12,3) NOT NULL CHECK (quantidade_insumo > 0),
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (id_produto, id_insumo)
);

CREATE TABLE IF NOT EXISTS public.estoque_insumos_loja (
  id_estoque UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_loja UUID NOT NULL REFERENCES public.lojas(id_loja) ON DELETE CASCADE,
  id_insumo UUID NOT NULL REFERENCES public.insumos(id_insumo) ON DELETE RESTRICT,
  quantidade_atual NUMERIC(12,3) NOT NULL DEFAULT 0,
  quantidade_minima NUMERIC(12,3) NOT NULL DEFAULT 0,
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (id_loja, id_insumo)
);

CREATE TABLE IF NOT EXISTS public.pedidos (
  id_pedido UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_loja UUID NOT NULL REFERENCES public.lojas(id_loja) ON DELETE RESTRICT,
  telefone_cliente TEXT NOT NULL REFERENCES public.clientes(telefone) ON DELETE RESTRICT,

  numero_pedido TEXT NOT NULL UNIQUE,
  nome_cliente_snapshot TEXT,

  tipo_entrega TEXT NOT NULL CHECK (tipo_entrega IN ('ENTREGA', 'RETIRADA')),
  endereco_entrega TEXT,
  distancia_entrega_km NUMERIC(10,2),

  status_logistico TEXT NOT NULL DEFAULT 'NOVO'
    CHECK (status_logistico IN ('NOVO', 'PREPARANDO', 'DESPACHADO', 'ENTREGUE', 'CANCELADO')),
  status_pagamento TEXT NOT NULL DEFAULT 'AGUARDANDO'
    CHECK (status_pagamento IN ('AGUARDANDO', 'PAGO', 'CANCELADO')),
  forma_pagamento TEXT NOT NULL CHECK (forma_pagamento IN ('PIX', 'CREDITO', 'DEBITO', 'DINHEIRO')),

  subtotal NUMERIC(12,2) NOT NULL DEFAULT 0,
  taxa_entrega NUMERIC(12,2) NOT NULL DEFAULT 0,
  total NUMERIC(12,2) NOT NULL DEFAULT 0,
  valor_troco_para NUMERIC(12,2),

  notificacao_novo_pedido_fabrica BOOLEAN NOT NULL DEFAULT FALSE,
  notificacao_novo_pedido_cliente BOOLEAN NOT NULL DEFAULT FALSE,
  notificacao_preparando_cliente BOOLEAN NOT NULL DEFAULT FALSE,
  notificacao_despacho_fabrica BOOLEAN NOT NULL DEFAULT FALSE,
  notificacao_despacho_cliente BOOLEAN NOT NULL DEFAULT FALSE,

  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.itens_pedido (
  id_item UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_pedido UUID NOT NULL REFERENCES public.pedidos(id_pedido) ON DELETE CASCADE,
  id_produto UUID NOT NULL REFERENCES public.produtos(id) ON DELETE RESTRICT,
  quantidade INTEGER NOT NULL CHECK (quantidade > 0),
  preco_unitario NUMERIC(12,2) NOT NULL CHECK (preco_unitario >= 0),
  subtotal NUMERIC(12,2) NOT NULL CHECK (subtotal >= 0),
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.movimentacao_estoque_loja (
  id_movimentacao UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_loja UUID NOT NULL REFERENCES public.lojas(id_loja) ON DELETE CASCADE,
  id_insumo UUID NOT NULL REFERENCES public.insumos(id_insumo) ON DELETE RESTRICT,
  id_pedido UUID NULL REFERENCES public.pedidos(id_pedido) ON DELETE SET NULL,
  tipo_movimento TEXT NOT NULL CHECK (tipo_movimento IN ('ENTRADA', 'SAIDA', 'AJUSTE')),
  quantidade NUMERIC(12,3) NOT NULL CHECK (quantidade > 0),
  saldo_anterior NUMERIC(12,3),
  saldo_posterior NUMERIC(12,3),
  observacao TEXT,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.fechamentos_diferenca (
  id_fechamento UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_loja UUID NOT NULL REFERENCES public.lojas(id_loja) ON DELETE CASCADE,
  data_hora TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  faturamento_sistema NUMERIC(12,2) NOT NULL,
  valor_contado NUMERIC(12,2) NOT NULL,
  diferenca NUMERIC(12,2) NOT NULL,
  observacao TEXT,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================
-- 2) INDICES
-- =====================================================

CREATE INDEX IF NOT EXISTS idx_lojas_is_aberta ON public.lojas(is_aberta);
CREATE INDEX IF NOT EXISTS idx_usuarios_id_loja ON public.usuarios(id_loja);
CREATE INDEX IF NOT EXISTS idx_pedidos_id_loja ON public.pedidos(id_loja);
CREATE INDEX IF NOT EXISTS idx_pedidos_telefone_cliente ON public.pedidos(telefone_cliente);
CREATE INDEX IF NOT EXISTS idx_pedidos_status_logistico ON public.pedidos(status_logistico);
CREATE INDEX IF NOT EXISTS idx_itens_pedido_id_pedido ON public.itens_pedido(id_pedido);
CREATE INDEX IF NOT EXISTS idx_ficha_tecnica_id_produto ON public.ficha_tecnica(id_produto);
CREATE INDEX IF NOT EXISTS idx_estoque_insumos_loja_loja_insumo ON public.estoque_insumos_loja(id_loja, id_insumo);
CREATE INDEX IF NOT EXISTS idx_mov_estoque_loja ON public.movimentacao_estoque_loja(id_loja, criado_em DESC);

-- =====================================================
-- 3) TRIGGERS DE UPDATED_AT
-- =====================================================

CREATE OR REPLACE FUNCTION public.fn_atualizar_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.atualizado_em = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_lojas_atualizado_em ON public.lojas;
CREATE TRIGGER trg_lojas_atualizado_em
BEFORE UPDATE ON public.lojas
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_clientes_atualizado_em ON public.clientes;
CREATE TRIGGER trg_clientes_atualizado_em
BEFORE UPDATE ON public.clientes
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_usuarios_atualizado_em ON public.usuarios;
CREATE TRIGGER trg_usuarios_atualizado_em
BEFORE UPDATE ON public.usuarios
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_produtos_atualizado_em ON public.produtos;
CREATE TRIGGER trg_produtos_atualizado_em
BEFORE UPDATE ON public.produtos
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_insumos_atualizado_em ON public.insumos;
CREATE TRIGGER trg_insumos_atualizado_em
BEFORE UPDATE ON public.insumos
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_estoque_insumos_loja_atualizado_em ON public.estoque_insumos_loja;
CREATE TRIGGER trg_estoque_insumos_loja_atualizado_em
BEFORE UPDATE ON public.estoque_insumos_loja
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

DROP TRIGGER IF EXISTS trg_pedidos_atualizado_em ON public.pedidos;
CREATE TRIGGER trg_pedidos_atualizado_em
BEFORE UPDATE ON public.pedidos
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_timestamp();

-- =====================================================
-- 4) FUNCOES DE APOIO RLS
-- =====================================================

CREATE OR REPLACE FUNCTION public.fn_cargo_atual()
RETURNS TEXT AS $$
  SELECT COALESCE(auth.jwt() -> 'app_metadata' ->> 'cargo', '');
$$ LANGUAGE sql STABLE;

CREATE OR REPLACE FUNCTION public.fn_id_loja_atual()
RETURNS UUID AS $$
  SELECT NULLIF(auth.jwt() -> 'app_metadata' ->> 'id_loja', '')::UUID;
$$ LANGUAGE sql STABLE;

CREATE OR REPLACE FUNCTION public.fn_is_super_admin()
RETURNS BOOLEAN AS $$
  SELECT public.fn_cargo_atual() = 'SUPER_ADMIN';
$$ LANGUAGE sql STABLE;

-- =====================================================
-- 5) RLS OBRIGATORIO (ENABLE + FORCE)
-- =====================================================

ALTER TABLE public.lojas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.produtos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.insumos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ficha_tecnica ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estoque_insumos_loja ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pedidos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.itens_pedido ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.movimentacao_estoque_loja ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fechamentos_diferenca ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.lojas FORCE ROW LEVEL SECURITY;
ALTER TABLE public.clientes FORCE ROW LEVEL SECURITY;
ALTER TABLE public.usuarios FORCE ROW LEVEL SECURITY;
ALTER TABLE public.produtos FORCE ROW LEVEL SECURITY;
ALTER TABLE public.insumos FORCE ROW LEVEL SECURITY;
ALTER TABLE public.ficha_tecnica FORCE ROW LEVEL SECURITY;
ALTER TABLE public.estoque_insumos_loja FORCE ROW LEVEL SECURITY;
ALTER TABLE public.pedidos FORCE ROW LEVEL SECURITY;
ALTER TABLE public.itens_pedido FORCE ROW LEVEL SECURITY;
ALTER TABLE public.movimentacao_estoque_loja FORCE ROW LEVEL SECURITY;
ALTER TABLE public.fechamentos_diferenca FORCE ROW LEVEL SECURITY;

-- Limpa politicas antigas abertas (desenvolvimento) nas tabelas legadas (ignora se tabela nao existir)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'ingredientes') THEN
    DROP POLICY IF EXISTS "Permitir tudo para testes em ingredientes" ON public.ingredientes;
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'itens_ficha_tecnica') THEN
    DROP POLICY IF EXISTS "Permitir tudo para testes em ficha_tecnica" ON public.itens_ficha_tecnica;
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'movimentacoes_estoque') THEN
    DROP POLICY IF EXISTS "Permitir tudo para testes em movimentacoes_estoque" ON public.movimentacoes_estoque;
  END IF;
END $$;

-- =====================================================
-- 6) POLITICAS RLS - SUPER_ADMIN
-- =====================================================

DROP POLICY IF EXISTS p_lojas_super_admin_all ON public.lojas;
CREATE POLICY p_lojas_super_admin_all ON public.lojas
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_clientes_super_admin_all ON public.clientes;
CREATE POLICY p_clientes_super_admin_all ON public.clientes
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_usuarios_super_admin_all ON public.usuarios;
CREATE POLICY p_usuarios_super_admin_all ON public.usuarios
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_produtos_super_admin_all ON public.produtos;
CREATE POLICY p_produtos_super_admin_all ON public.produtos
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_insumos_super_admin_all ON public.insumos;
CREATE POLICY p_insumos_super_admin_all ON public.insumos
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_ficha_tecnica_super_admin_all ON public.ficha_tecnica;
CREATE POLICY p_ficha_tecnica_super_admin_all ON public.ficha_tecnica
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_estoque_super_admin_all ON public.estoque_insumos_loja;
CREATE POLICY p_estoque_super_admin_all ON public.estoque_insumos_loja
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_pedidos_super_admin_all ON public.pedidos;
CREATE POLICY p_pedidos_super_admin_all ON public.pedidos
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_itens_pedido_super_admin_all ON public.itens_pedido;
CREATE POLICY p_itens_pedido_super_admin_all ON public.itens_pedido
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_mov_estoque_super_admin_all ON public.movimentacao_estoque_loja;
CREATE POLICY p_mov_estoque_super_admin_all ON public.movimentacao_estoque_loja
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_fechamentos_super_admin_all ON public.fechamentos_diferenca;
CREATE POLICY p_fechamentos_super_admin_all ON public.fechamentos_diferenca
FOR ALL USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

-- =====================================================
-- 7) POLITICAS RLS - ADMIN/FUNCIONARIO (escopo por loja)
-- =====================================================

DROP POLICY IF EXISTS p_lojas_admin_select ON public.lojas;
CREATE POLICY p_lojas_admin_select ON public.lojas
FOR SELECT USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_usuarios_loja ON public.usuarios;
CREATE POLICY p_usuarios_loja ON public.usuarios
FOR ALL USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
)
WITH CHECK (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_estoque_loja ON public.estoque_insumos_loja;
CREATE POLICY p_estoque_loja ON public.estoque_insumos_loja
FOR ALL USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
)
WITH CHECK (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_pedidos_loja ON public.pedidos;
CREATE POLICY p_pedidos_loja ON public.pedidos
FOR ALL USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
)
WITH CHECK (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_itens_pedido_loja ON public.itens_pedido;
CREATE POLICY p_itens_pedido_loja ON public.itens_pedido
FOR ALL USING (
  public.fn_is_super_admin()
  OR EXISTS (
    SELECT 1
    FROM public.pedidos p
    WHERE p.id_pedido = itens_pedido.id_pedido
      AND p.id_loja = public.fn_id_loja_atual()
  )
)
WITH CHECK (
  public.fn_is_super_admin()
  OR EXISTS (
    SELECT 1
    FROM public.pedidos p
    WHERE p.id_pedido = itens_pedido.id_pedido
      AND p.id_loja = public.fn_id_loja_atual()
  )
);

DROP POLICY IF EXISTS p_movimentacao_loja ON public.movimentacao_estoque_loja;
CREATE POLICY p_movimentacao_loja ON public.movimentacao_estoque_loja
FOR ALL USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
)
WITH CHECK (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_fechamentos_loja ON public.fechamentos_diferenca;
CREATE POLICY p_fechamentos_loja ON public.fechamentos_diferenca
FOR ALL USING (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
)
WITH CHECK (
  public.fn_is_super_admin()
  OR id_loja = public.fn_id_loja_atual()
);

DROP POLICY IF EXISTS p_clientes_por_loja ON public.clientes;
CREATE POLICY p_clientes_por_loja ON public.clientes
FOR SELECT USING (
  public.fn_is_super_admin()
  OR EXISTS (
    SELECT 1
    FROM public.pedidos p
    WHERE p.telefone_cliente = clientes.telefone
      AND p.id_loja = public.fn_id_loja_atual()
  )
);

-- Produtos e ficha tecnica podem ser vistos por todas as lojas autenticadas.
DROP POLICY IF EXISTS p_produtos_autenticados_select ON public.produtos;
CREATE POLICY p_produtos_autenticados_select ON public.produtos
FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS p_insumos_autenticados_select ON public.insumos;
CREATE POLICY p_insumos_autenticados_select ON public.insumos
FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS p_ficha_tecnica_autenticados_select ON public.ficha_tecnica;
CREATE POLICY p_ficha_tecnica_autenticados_select ON public.ficha_tecnica
FOR SELECT USING (auth.role() = 'authenticated');

-- Escrita de produtos/insumos/ficha tecnica apenas por SUPER_ADMIN.
DROP POLICY IF EXISTS p_produtos_super_admin_write ON public.produtos;
CREATE POLICY p_produtos_super_admin_write ON public.produtos
FOR INSERT WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_produtos_super_admin_update ON public.produtos;
CREATE POLICY p_produtos_super_admin_update ON public.produtos
FOR UPDATE USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_produtos_super_admin_delete ON public.produtos;
CREATE POLICY p_produtos_super_admin_delete ON public.produtos
FOR DELETE USING (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_insumos_super_admin_write ON public.insumos;
CREATE POLICY p_insumos_super_admin_write ON public.insumos
FOR INSERT WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_insumos_super_admin_update ON public.insumos;
CREATE POLICY p_insumos_super_admin_update ON public.insumos
FOR UPDATE USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_insumos_super_admin_delete ON public.insumos;
CREATE POLICY p_insumos_super_admin_delete ON public.insumos
FOR DELETE USING (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_ficha_tecnica_super_admin_write ON public.ficha_tecnica;
CREATE POLICY p_ficha_tecnica_super_admin_write ON public.ficha_tecnica
FOR INSERT WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_ficha_tecnica_super_admin_update ON public.ficha_tecnica;
CREATE POLICY p_ficha_tecnica_super_admin_update ON public.ficha_tecnica
FOR UPDATE USING (public.fn_is_super_admin())
WITH CHECK (public.fn_is_super_admin());

DROP POLICY IF EXISTS p_ficha_tecnica_super_admin_delete ON public.ficha_tecnica;
CREATE POLICY p_ficha_tecnica_super_admin_delete ON public.ficha_tecnica
FOR DELETE USING (public.fn_is_super_admin());

-- =====================================================
-- 8) FUNCOES DE NEGOCIO (CRM + BAIXA DE INSUMOS)
-- =====================================================

CREATE OR REPLACE FUNCTION public.fn_atualizar_crm_cliente()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.clientes
     SET total_gasto = total_gasto + NEW.total,
         quantidade_pedidos = quantidade_pedidos + 1,
         atualizado_em = NOW()
   WHERE telefone = NEW.telefone_cliente;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_pedidos_atualizar_crm_cliente ON public.pedidos;
CREATE TRIGGER trg_pedidos_atualizar_crm_cliente
AFTER INSERT ON public.pedidos
FOR EACH ROW EXECUTE FUNCTION public.fn_atualizar_crm_cliente();

CREATE OR REPLACE FUNCTION public.fn_baixar_insumos_por_item_pedido()
RETURNS TRIGGER AS $$
DECLARE
  v_id_loja UUID;
  v_rec RECORD;
  v_qtd_baixa NUMERIC(12,3);
  v_saldo_anterior NUMERIC(12,3);
  v_saldo_posterior NUMERIC(12,3);
BEGIN
  SELECT id_loja INTO v_id_loja
    FROM public.pedidos
   WHERE id_pedido = NEW.id_pedido;

  FOR v_rec IN
    SELECT ft.id_insumo, ft.quantidade_insumo
      FROM public.ficha_tecnica ft
     WHERE ft.id_produto = NEW.id_produto
  LOOP
    v_qtd_baixa := v_rec.quantidade_insumo * NEW.quantidade;

    SELECT quantidade_atual
      INTO v_saldo_anterior
      FROM public.estoque_insumos_loja
     WHERE id_loja = v_id_loja
       AND id_insumo = v_rec.id_insumo
     FOR UPDATE;

    IF v_saldo_anterior IS NULL THEN
      RAISE EXCEPTION 'Estoque de insumo nao encontrado para loja % e insumo %', v_id_loja, v_rec.id_insumo;
    END IF;

    v_saldo_posterior := v_saldo_anterior - v_qtd_baixa;

    IF v_saldo_posterior < 0 THEN
      RAISE EXCEPTION 'Estoque insuficiente para o insumo % na loja %', v_rec.id_insumo, v_id_loja;
    END IF;

    UPDATE public.estoque_insumos_loja
       SET quantidade_atual = v_saldo_posterior,
           atualizado_em = NOW()
     WHERE id_loja = v_id_loja
       AND id_insumo = v_rec.id_insumo;

    INSERT INTO public.movimentacao_estoque_loja (
      id_loja,
      id_insumo,
      id_pedido,
      tipo_movimento,
      quantidade,
      saldo_anterior,
      saldo_posterior,
      observacao
    ) VALUES (
      v_id_loja,
      v_rec.id_insumo,
      NEW.id_pedido,
      'SAIDA',
      v_qtd_baixa,
      v_saldo_anterior,
      v_saldo_posterior,
      'Baixa automatica por venda (ficha tecnica)'
    );
  END LOOP;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_itens_pedido_baixar_insumos ON public.itens_pedido;
CREATE TRIGGER trg_itens_pedido_baixar_insumos
AFTER INSERT ON public.itens_pedido
FOR EACH ROW EXECUTE FUNCTION public.fn_baixar_insumos_por_item_pedido();

-- =====================================================
-- 9) OBSERVACOES DE TRANSICAO
-- =====================================================
-- Tabelas legadas existentes no projeto:
-- - ingredientes
-- - itens_ficha_tecnica
-- - movimentacoes_estoque
-- Elas podem ser migradas para os novos nomes:
-- - insumos
-- - ficha_tecnica
-- - movimentacao_estoque_loja
-- quando o codigo Dart estiver totalmente adaptado.
