-- ================================================================================
-- SCRIPT DE PRODUÇÃO CONSOLIDADO - CRÉDITO LOCAL (Caderninho Digital)
-- ================================================================================
-- Este script consolida todas as tabelas, colunas, índices, RLS, políticas e
-- stored procedures necessárias para o funcionamento do app em produção.
--
-- ORDEM DE EXECUÇÃO: Tudo neste arquivo, de cima para baixo, uma única vez.
--
-- INSTRUÇÕES:
-- 1. Acesse: https://app.supabase.com
-- 2. Selecione seu projeto
-- 3. Vá a: SQL Editor → New Query
-- 4. Cole o conteúdo deste arquivo
-- 5. Clique em "Run"
-- ================================================================================

-- --------------------------------------------------------------------------------
-- 1. HABILITAR EXTENSÕES
-- --------------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- --------------------------------------------------------------------------------
-- 2. TABELA DE CLIENTES (base + campos adicionais usados pelo Dart)
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.clientes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nome VARCHAR(255) NOT NULL,
    telefone VARCHAR(20) NOT NULL,
    telefone_secundario VARCHAR(20),
    email VARCHAR(255),
    endereco TEXT,
    saldo_credito NUMERIC(10, 2) DEFAULT 0.00,
    status VARCHAR(20) NOT NULL DEFAULT 'ativo' CHECK (status IN ('ativo', 'arquivado')),
    deleted_at TIMESTAMP WITH TIME ZONE,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_clientes_user_id ON public.clientes(user_id);
CREATE INDEX IF NOT EXISTS idx_clientes_status ON public.clientes(status);
CREATE INDEX IF NOT EXISTS idx_clientes_saldo_credito ON public.clientes(saldo_credito) WHERE saldo_credito > 0;

-- --------------------------------------------------------------------------------
-- 3. TABELA DE LOJAS
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.lojas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nome VARCHAR(255) NOT NULL,
    telefone VARCHAR(20),
    endereco TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_lojas_user_id ON public.lojas(user_id);

-- --------------------------------------------------------------------------------
-- 4. TABELA DE VENDAS (base + campos de juros, parcelamento e crédito)
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.vendas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    descricao TEXT NOT NULL,
    quantidade INT DEFAULT 1 NOT NULL,
    valor_total NUMERIC(10, 2) NOT NULL CHECK (valor_total > 0),
    saldo_devedor NUMERIC(10, 2) NOT NULL CHECK (saldo_devedor >= 0),
    tipo_pagamento VARCHAR(20) DEFAULT 'fiado' NOT NULL CHECK (tipo_pagamento IN ('a_vista', 'fiado')),
    status VARCHAR(20) DEFAULT 'aberta' NOT NULL CHECK (status IN ('aberta', 'parcial', 'paga')),
    data_vencimento DATE NOT NULL,
    percentual_juros NUMERIC(5, 2) DEFAULT 0,
    credito_utilizado NUMERIC(10, 2) DEFAULT 0.00,
    numero_parcela INTEGER DEFAULT 1,
    total_parcelas INTEGER DEFAULT 1,
    venda_parcelada_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_vendas_cliente_saldo ON public.vendas(cliente_id) WHERE (saldo_devedor > 0);
CREATE INDEX IF NOT EXISTS idx_vendas_created_at ON public.vendas(created_at ASC);
CREATE INDEX IF NOT EXISTS idx_vendas_parcelas ON public.vendas(venda_parcelada_id) WHERE venda_parcelada_id IS NOT NULL;

-- --------------------------------------------------------------------------------
-- 5. TABELA DE PAGAMENTOS
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pagamentos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    valor_total NUMERIC(10, 2) NOT NULL CHECK (valor_total > 0),
    data_pagamento TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    data_processamento TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    valor_amortizado NUMERIC(10, 2) DEFAULT 0,
    valor_troco_credito NUMERIC(10, 2) DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_pagamentos_cliente_data ON public.pagamentos(cliente_id, data_processamento DESC);

-- --------------------------------------------------------------------------------
-- 6. TABELA DE AMORTIZAÇÕES
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.amortizacoes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pagamento_id UUID NOT NULL REFERENCES public.pagamentos(id) ON DELETE CASCADE,
    venda_id UUID NOT NULL REFERENCES public.vendas(id) ON DELETE CASCADE,
    valor_amortizado NUMERIC(10, 2) NOT NULL CHECK (valor_amortizado > 0),
    valor_juros NUMERIC(10, 2) DEFAULT 0,
    data_processamento TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_amortizacoes_venda_data ON public.amortizacoes(venda_id, data_processamento DESC);

-- --------------------------------------------------------------------------------
-- 7. TABELAS DE EMPRÉSTIMOS (módulo isolado)
-- --------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.emprestimos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    descricao TEXT NOT NULL,
    valor_principal_original NUMERIC(10, 2) NOT NULL CHECK (valor_principal_original > 0),
    valor_principal_atual NUMERIC(10, 2) NOT NULL CHECK (valor_principal_atual >= 0),
    percentual_juros NUMERIC(5, 2) NOT NULL DEFAULT 0 CHECK (percentual_juros >= 0),
    juros_ciclo_atual NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (juros_ciclo_atual >= 0),
    data_vencimento DATE NOT NULL,
    ciclo_atual INT NOT NULL DEFAULT 1,
    status VARCHAR(20) NOT NULL DEFAULT 'aberto' CHECK (status IN ('aberto', 'quitado')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_emprestimos_cliente ON public.emprestimos(cliente_id);
CREATE INDEX IF NOT EXISTS idx_emprestimos_abertos ON public.emprestimos(cliente_id) WHERE (status = 'aberto');

CREATE TABLE IF NOT EXISTS public.emprestimo_movimentos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    emprestimo_id UUID NOT NULL REFERENCES public.emprestimos(id) ON DELETE CASCADE,
    tipo VARCHAR(20) NOT NULL CHECK (tipo IN ('lancamento', 'total', 'juros', 'juros_abatimento')),
    valor_juros_pago NUMERIC(10, 2) NOT NULL DEFAULT 0,
    valor_principal_abatido NUMERIC(10, 2) NOT NULL DEFAULT 0,
    valor_recebido NUMERIC(10, 2) NOT NULL DEFAULT 0,
    principal_antes NUMERIC(10, 2) NOT NULL DEFAULT 0,
    principal_depois NUMERIC(10, 2) NOT NULL DEFAULT 0,
    data_vencimento_novo DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_emprestimo_mov_emprestimo ON public.emprestimo_movimentos(emprestimo_id, created_at DESC);

-- --------------------------------------------------------------------------------
-- 8. HABILITAR ROW LEVEL SECURITY (RLS)
-- --------------------------------------------------------------------------------
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vendas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pagamentos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.amortizacoes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lojas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emprestimos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emprestimo_movimentos ENABLE ROW LEVEL SECURITY;

-- --------------------------------------------------------------------------------
-- 9. POLÍTICAS DE SEGURANÇA (RLS) baseadas no user_id autenticado
-- --------------------------------------------------------------------------------
DROP POLICY IF EXISTS "Comerciantes podem gerenciar seus próprios clientes" ON public.clientes;
CREATE POLICY "Comerciantes podem gerenciar seus próprios clientes" 
ON public.clientes 
FOR ALL 
TO authenticated 
USING (auth.uid() = user_id) 
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Comerciantes podem gerenciar sua própria loja" ON public.lojas;
CREATE POLICY "Comerciantes podem gerenciar sua própria loja"
ON public.lojas
FOR ALL
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Comerciantes gerenciam vendas dos seus clientes" ON public.vendas;
CREATE POLICY "Comerciantes gerenciam vendas dos seus clientes" 
ON public.vendas 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.vendas.cliente_id AND c.user_id = auth.uid()
));

DROP POLICY IF EXISTS "Comerciantes gerenciam pagamentos dos seus clientes" ON public.pagamentos;
CREATE POLICY "Comerciantes gerenciam pagamentos dos seus clientes" 
ON public.pagamentos 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.pagamentos.cliente_id AND c.user_id = auth.uid()
));

DROP POLICY IF EXISTS "Comerciantes gerenciam amortizacoes dos seus clientes" ON public.amortizacoes;
CREATE POLICY "Comerciantes gerenciam amortizacoes dos seus clientes" 
ON public.amortizacoes 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.pagamentos p
    JOIN public.clientes c ON c.id = p.cliente_id
    WHERE p.id = public.amortizacoes.pagamento_id AND c.user_id = auth.uid()
));

DROP POLICY IF EXISTS "Comerciantes gerenciam emprestimos dos seus clientes" ON public.emprestimos;
CREATE POLICY "Comerciantes gerenciam emprestimos dos seus clientes"
ON public.emprestimos
FOR ALL
TO authenticated
USING (EXISTS (
    SELECT 1 FROM public.clientes c
    WHERE c.id = public.emprestimos.cliente_id AND c.user_id = auth.uid()
));

DROP POLICY IF EXISTS "Comerciantes gerenciam movimentos dos seus emprestimos" ON public.emprestimo_movimentos;
CREATE POLICY "Comerciantes gerenciam movimentos dos seus emprestimos"
ON public.emprestimo_movimentos
FOR ALL
TO authenticated
USING (EXISTS (
    SELECT 1 FROM public.emprestimos e
    JOIN public.clientes c ON c.id = e.cliente_id
    WHERE e.id = public.emprestimo_movimentos.emprestimo_id AND c.user_id = auth.uid()
));

-- --------------------------------------------------------------------------------
-- 10. STORED PROCEDURE: registrar_pagamento_cascata (com suporte a crédito)
-- --------------------------------------------------------------------------------
-- Versão com 3 parâmetros: p_cliente_id, p_valor_pagamento, p_valor_credito
-- Usada pelo pagamento_repository.dart
DROP FUNCTION IF EXISTS public.registrar_pagamento_cascata(uuid, numeric) CASCADE;
DROP FUNCTION IF EXISTS public.registrar_pagamento_cascata(uuid, numeric, numeric) CASCADE;

CREATE OR REPLACE FUNCTION public.registrar_pagamento_cascata(
    p_cliente_id UUID,
    p_valor_pagamento NUMERIC(10, 2),
    p_valor_credito NUMERIC(10, 2) DEFAULT 0
) RETURNS JSONB AS $$
DECLARE
    v_pagamento_id UUID;
    v_venda RECORD;
    v_saldo_credito_atual NUMERIC(10, 2);
    v_saldo_restante NUMERIC(10, 2) := p_valor_pagamento + p_valor_credito;
    v_abatido NUMERIC(10, 2);
    v_total_amortizado NUMERIC(10, 2) := 0;
    v_detalhes_amortizacoes JSONB := '[]'::jsonb;
    v_credito_utilizado NUMERIC(10, 2) := 0;
    v_credito_gerado NUMERIC(10, 2) := 0;
    v_novo_saldo_credito NUMERIC(10, 2) := 0;
BEGIN
    -- Validar valores de entrada
    IF p_valor_pagamento < 0 OR p_valor_credito < 0 THEN
        RAISE EXCEPTION 'Os valores de pagamento e crédito não podem ser negativos.';
    END IF;

    IF (p_valor_pagamento + p_valor_credito) <= 0 THEN
        RAISE EXCEPTION 'Informe um valor em dinheiro ou crédito para processar o recebimento.';
    END IF;

    -- Bloquear cliente para garantir consistência do saldo positivo
    SELECT saldo_credito
    INTO v_saldo_credito_atual
    FROM public.clientes
    WHERE id = p_cliente_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Cliente não encontrado.';
    END IF;

    IF p_valor_credito > COALESCE(v_saldo_credito_atual, 0) THEN
        RAISE EXCEPTION 'O crédito informado é maior que o saldo positivo disponível.';
    END IF;

    -- Registrar a entrada do pagamento geral
    INSERT INTO public.pagamentos (cliente_id, valor_total)
    VALUES (p_cliente_id, p_valor_pagamento)
    RETURNING id INTO v_pagamento_id;

    -- Buscar vendas em aberto, ordenadas pela mais antiga (FIFO)
    FOR v_venda IN
        SELECT id, saldo_devedor, valor_total
        FROM public.vendas
        WHERE cliente_id = p_cliente_id AND saldo_devedor > 0
        ORDER BY created_at ASC
        FOR UPDATE
    LOOP
        EXIT WHEN v_saldo_restante <= 0;

        IF v_saldo_restante >= v_venda.saldo_devedor THEN
            v_abatido := v_venda.saldo_devedor;
        ELSE
            v_abatido := v_saldo_restante;
        END IF;

        v_saldo_restante := v_saldo_restante - v_abatido;
        v_total_amortizado := v_total_amortizado + v_abatido;

        UPDATE public.vendas
        SET
            saldo_devedor = saldo_devedor - v_abatido,
            status = CASE
                WHEN (saldo_devedor - v_abatido) = 0 THEN 'paga'::varchar
                ELSE 'parcial'::varchar
            END
        WHERE id = v_venda.id;

        INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado)
        VALUES (v_pagamento_id, v_venda.id, v_abatido);

        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_object(
            'venda_id', v_venda.id::text,
            'valor_amortizado', (v_abatido)::numeric,
            'saldo_restante_venda', (v_venda.saldo_devedor - v_abatido)::numeric
        );
    END LOOP;

    -- Debitar apenas o crédito realmente aplicado nas vendas
    v_credito_utilizado := LEAST(p_valor_credito, v_total_amortizado);

    -- Se sobrar valor após quitar vendas, somente dinheiro excedente vira novo crédito
    v_credito_gerado := LEAST(p_valor_pagamento, v_saldo_restante);

    v_novo_saldo_credito := COALESCE(v_saldo_credito_atual, 0) - v_credito_utilizado + v_credito_gerado;

    UPDATE public.clientes
    SET saldo_credito = v_novo_saldo_credito
    WHERE id = p_cliente_id;

    RETURN jsonb_build_object(
        'pagamento_id', v_pagamento_id::text,
        'valor_pago', (p_valor_pagamento)::numeric,
        'valor_dinheiro', (p_valor_pagamento)::numeric,
        'credito_utilizado', (v_credito_utilizado)::numeric,
        'credito_gerado', (v_credito_gerado)::numeric,
        'novo_saldo_credito', (v_novo_saldo_credito)::numeric,
        'saldo_vendas_amortizado', (v_total_amortizado)::numeric,
        'valor_amortizado_total', (v_total_amortizado)::numeric,
        'saldo_restante', COALESCE((
            SELECT SUM(saldo_devedor)
            FROM public.vendas
            WHERE cliente_id = p_cliente_id
              AND status IN ('aberta', 'parcial')
        ), 0)::numeric,
        'amortizacoes', v_detalhes_amortizacoes
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- --------------------------------------------------------------------------------
-- 11. STORED PROCEDURE: usar_credito_na_venda
-- --------------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.usar_credito_na_venda(uuid, numeric, boolean) CASCADE;

CREATE OR REPLACE FUNCTION public.usar_credito_na_venda(
    p_cliente_id UUID,
    p_valor_venda NUMERIC(10, 2),
    p_usar_credito BOOLEAN
) RETURNS JSONB AS $$
DECLARE
    v_saldo_credito NUMERIC(10, 2);
    v_credito_utilizado NUMERIC(10, 2) := 0;
    v_saldo_devedor_final NUMERIC(10, 2);
    v_status_venda VARCHAR(20);
BEGIN
    IF p_valor_venda <= 0 THEN
        RAISE EXCEPTION 'O valor da venda deve ser maior que zero.';
    END IF;

    SELECT saldo_credito INTO v_saldo_credito
    FROM public.clientes
    WHERE id = p_cliente_id
    FOR UPDATE;

    IF v_saldo_credito IS NULL THEN
        RAISE EXCEPTION 'Cliente não encontrado.';
    END IF;

    IF p_usar_credito AND v_saldo_credito > 0 THEN
        IF v_saldo_credito >= p_valor_venda THEN
            v_credito_utilizado := p_valor_venda;
            v_saldo_devedor_final := 0;
            v_status_venda := 'paga'::varchar;
        ELSE
            v_credito_utilizado := v_saldo_credito;
            v_saldo_devedor_final := p_valor_venda - v_saldo_credito;
            v_status_venda := 'aberta'::varchar;
        END IF;

        UPDATE public.clientes
        SET saldo_credito = saldo_credito - v_credito_utilizado
        WHERE id = p_cliente_id;
    ELSE
        v_saldo_devedor_final := p_valor_venda;
        v_status_venda := 'aberta'::varchar;
    END IF;

    RETURN jsonb_build_object(
        'valor_venda_original', (p_valor_venda)::numeric,
        'credito_utilizado', (v_credito_utilizado)::numeric,
        'saldo_devedor_final', (v_saldo_devedor_final)::numeric,
        'status_venda', v_status_venda,
        'novo_saldo_credito', (v_saldo_credito - v_credito_utilizado)::numeric
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- --------------------------------------------------------------------------------
-- 12. STORED PROCEDURE: registrar_emprestimo
-- --------------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.registrar_emprestimo(uuid, text, numeric, numeric, date) CASCADE;

CREATE OR REPLACE FUNCTION public.registrar_emprestimo(
    p_cliente_id UUID,
    p_descricao TEXT,
    p_valor_principal NUMERIC(10, 2),
    p_percentual_juros NUMERIC(5, 2),
    p_data_vencimento DATE
) RETURNS JSONB AS $$
DECLARE
    v_emprestimo_id UUID;
    v_juros_ciclo NUMERIC(10, 2);
BEGIN
    IF p_valor_principal <= 0 THEN
        RAISE EXCEPTION 'O valor do empréstimo deve ser maior que zero.';
    END IF;

    IF p_percentual_juros < 0 THEN
        RAISE EXCEPTION 'O percentual de juros não pode ser negativo.';
    END IF;

    v_juros_ciclo := ROUND(p_valor_principal * p_percentual_juros / 100, 2);

    INSERT INTO public.emprestimos (
        cliente_id, descricao, valor_principal_original, valor_principal_atual,
        percentual_juros, juros_ciclo_atual, data_vencimento, ciclo_atual, status
    )
    VALUES (
        p_cliente_id, p_descricao, p_valor_principal, p_valor_principal,
        p_percentual_juros, v_juros_ciclo, p_data_vencimento, 1, 'aberto'
    )
    RETURNING id INTO v_emprestimo_id;

    INSERT INTO public.emprestimo_movimentos (
        emprestimo_id, tipo, valor_recebido, principal_antes, principal_depois,
        data_vencimento_novo
    )
    VALUES (
        v_emprestimo_id, 'lancamento', 0, p_valor_principal, p_valor_principal,
        p_data_vencimento
    );

    RETURN jsonb_build_object(
        'emprestimo_id', v_emprestimo_id::text,
        'valor_principal', p_valor_principal::numeric,
        'percentual_juros', p_percentual_juros::numeric,
        'juros_ciclo', v_juros_ciclo::numeric,
        'total_a_receber', (p_valor_principal + v_juros_ciclo)::numeric,
        'data_vencimento', p_data_vencimento::text
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- --------------------------------------------------------------------------------
-- 13. STORED PROCEDURE: receber_emprestimo
-- --------------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.receber_emprestimo(uuid, varchar, numeric) CASCADE;

CREATE OR REPLACE FUNCTION public.receber_emprestimo(
    p_emprestimo_id UUID,
    p_tipo VARCHAR(20),
    p_valor_abatimento_principal NUMERIC(10, 2) DEFAULT 0
) RETURNS JSONB AS $$
DECLARE
    v_emp RECORD;
    v_principal_antes NUMERIC(10, 2);
    v_principal_depois NUMERIC(10, 2);
    v_juros_pago NUMERIC(10, 2);
    v_abatido NUMERIC(10, 2) := 0;
    v_valor_recebido NUMERIC(10, 2);
    v_novo_vencimento DATE;
    v_novo_juros_ciclo NUMERIC(10, 2);
    v_novo_status VARCHAR(20);
    v_novo_ciclo INT;
BEGIN
    SELECT * INTO v_emp
    FROM public.emprestimos
    WHERE id = p_emprestimo_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Empréstimo não encontrado.';
    END IF;

    IF v_emp.status <> 'aberto' THEN
        RAISE EXCEPTION 'Este empréstimo já está quitado.';
    END IF;

    IF p_tipo NOT IN ('total', 'juros', 'juros_abatimento') THEN
        RAISE EXCEPTION 'Tipo de recebimento inválido: %', p_tipo;
    END IF;

    v_principal_antes := v_emp.valor_principal_atual;
    v_juros_pago := v_emp.juros_ciclo_atual;

    IF p_tipo = 'total' THEN
        v_valor_recebido := v_emp.valor_principal_atual + v_emp.juros_ciclo_atual;
        v_principal_depois := 0;
        v_novo_juros_ciclo := 0;
        v_novo_status := 'quitado';
        v_novo_ciclo := v_emp.ciclo_atual;
        v_novo_vencimento := v_emp.data_vencimento;

    ELSIF p_tipo = 'juros' THEN
        v_valor_recebido := v_emp.juros_ciclo_atual;
        v_principal_depois := v_emp.valor_principal_atual;
        v_novo_vencimento := (CURRENT_DATE + INTERVAL '30 days')::date;
        v_novo_juros_ciclo := ROUND(v_principal_depois * v_emp.percentual_juros / 100, 2);
        v_novo_status := 'aberto';
        v_novo_ciclo := v_emp.ciclo_atual + 1;

    ELSE -- 'juros_abatimento'
        IF p_valor_abatimento_principal <= 0 THEN
            RAISE EXCEPTION 'O valor de abatimento do principal deve ser maior que zero.';
        END IF;
        IF p_valor_abatimento_principal > v_emp.valor_principal_atual THEN
            RAISE EXCEPTION 'O abatimento não pode ser maior que o principal em aberto.',
                p_valor_abatimento_principal, v_emp.valor_principal_atual;
        END IF;

        v_abatido := p_valor_abatimento_principal;
        v_valor_recebido := v_emp.juros_ciclo_atual + v_abatido;
        v_principal_depois := v_emp.valor_principal_atual - v_abatido;

        IF v_principal_depois <= 0 THEN
            v_principal_depois := 0;
            v_novo_juros_ciclo := 0;
            v_novo_status := 'quitado';
            v_novo_ciclo := v_emp.ciclo_atual;
            v_novo_vencimento := v_emp.data_vencimento;
        ELSE
            v_novo_vencimento := (CURRENT_DATE + INTERVAL '30 days')::date;
            v_novo_juros_ciclo := ROUND(v_principal_depois * v_emp.percentual_juros / 100, 2);
            v_novo_status := 'aberto';
            v_novo_ciclo := v_emp.ciclo_atual + 1;
        END IF;
    END IF;

    UPDATE public.emprestimos
    SET valor_principal_atual = v_principal_depois,
        juros_ciclo_atual = v_novo_juros_ciclo,
        data_vencimento = v_novo_vencimento,
        ciclo_atual = v_novo_ciclo,
        status = v_novo_status,
        updated_at = NOW()
    WHERE id = p_emprestimo_id;

    INSERT INTO public.emprestimo_movimentos (
        emprestimo_id, tipo, valor_juros_pago, valor_principal_abatido,
        valor_recebido, principal_antes, principal_depois, data_vencimento_novo
    )
    VALUES (
        p_emprestimo_id, p_tipo, v_juros_pago, v_abatido,
        v_valor_recebido, v_principal_antes, v_principal_depois, v_novo_vencimento
    );

    RETURN jsonb_build_object(
        'emprestimo_id', p_emprestimo_id::text,
        'tipo', p_tipo,
        'juros_pago', v_juros_pago::numeric,
        'principal_abatido', v_abatido::numeric,
        'valor_recebido', v_valor_recebido::numeric,
        'principal_antes', v_principal_antes::numeric,
        'principal_depois', v_principal_depois::numeric,
        'novo_juros_ciclo', v_novo_juros_ciclo::numeric,
        'novo_total_a_receber', (v_principal_depois + v_novo_juros_ciclo)::numeric,
        'data_vencimento', v_novo_vencimento::text,
        'status', v_novo_status
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- ✅ SCRIPT DE PRODUÇÃO CONCLUÍDO
-- Todas as tabelas, colunas, índices, RLS, políticas e stored procedures
-- foram criadas. O banco está pronto para o app Flutter.
-- ================================================================================
