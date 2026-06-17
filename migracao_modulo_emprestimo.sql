-- ================================================================================
-- MIGRAÇÃO: Módulo de Empréstimo com Juros Rotativos
-- ================================================================================
-- Cria a modalidade de EMPRÉSTIMO, independente do fiado/cascata.
--
-- Modelo financeiro:
--  - Valor único (principal) com juros fixo por ciclo de 30 dias.
--  - Recebimento em 3 modos: quitar TOTAL, pagar só os JUROS, ou JUROS + abater parte
--    do principal.
--  - Ao pagar só os juros (ou juros + abatimento parcial), o principal em aberto rola
--    por +30 dias e os mesmos juros (% fixo) incidem novamente sobre o principal restante.
--
-- IMPORTANTE: este módulo NÃO altera as tabelas vendas/pagamentos/amortizacoes nem a
-- stored procedure registrar_pagamento_cascata. É totalmente isolado.
--
-- INSTRUÇÕES: SQL Editor do Supabase → New Query → cole tudo → Run.
-- ================================================================================

-- 1. TABELA DE EMPRÉSTIMOS
-- ================================================================================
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
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. TABELA DE MOVIMENTOS (histórico de lançamentos / recebimentos / rolagens)
-- ================================================================================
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

-- 3. ÍNDICES
-- ================================================================================
CREATE INDEX IF NOT EXISTS idx_emprestimos_cliente ON public.emprestimos(cliente_id);
CREATE INDEX IF NOT EXISTS idx_emprestimos_abertos
    ON public.emprestimos(cliente_id) WHERE (status = 'aberto');
CREATE INDEX IF NOT EXISTS idx_emprestimo_mov_emprestimo
    ON public.emprestimo_movimentos(emprestimo_id, created_at DESC);

-- 4. ROW LEVEL SECURITY
-- ================================================================================
ALTER TABLE public.emprestimos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emprestimo_movimentos ENABLE ROW LEVEL SECURITY;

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

-- 5. STORED PROCEDURE: registrar_emprestimo
-- ================================================================================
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

-- 6. STORED PROCEDURE: receber_emprestimo
-- ================================================================================
-- p_tipo: 'total' | 'juros' | 'juros_abatimento'
-- p_valor_abatimento_principal: usado apenas quando p_tipo = 'juros_abatimento'
-- ================================================================================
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
    -- Bloqueia a linha e valida estado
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
        -- Quita principal + juros do ciclo
        v_valor_recebido := v_emp.valor_principal_atual + v_emp.juros_ciclo_atual;
        v_principal_depois := 0;
        v_novo_juros_ciclo := 0;
        v_novo_status := 'quitado';
        v_novo_ciclo := v_emp.ciclo_atual;
        v_novo_vencimento := v_emp.data_vencimento;

    ELSIF p_tipo = 'juros' THEN
        -- Paga só os juros: principal rola +30 dias com novos juros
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
            RAISE EXCEPTION 'O abatimento (%) não pode ser maior que o principal em aberto (%).',
                p_valor_abatimento_principal, v_emp.valor_principal_atual;
        END IF;

        v_abatido := p_valor_abatimento_principal;
        v_valor_recebido := v_emp.juros_ciclo_atual + v_abatido;
        v_principal_depois := v_emp.valor_principal_atual - v_abatido;

        IF v_principal_depois <= 0 THEN
            -- Abatimento quitou o principal: empréstimo encerrado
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

    -- Atualiza o empréstimo
    UPDATE public.emprestimos
    SET valor_principal_atual = v_principal_depois,
        juros_ciclo_atual = v_novo_juros_ciclo,
        data_vencimento = v_novo_vencimento,
        ciclo_atual = v_novo_ciclo,
        status = v_novo_status,
        updated_at = NOW()
    WHERE id = p_emprestimo_id;

    -- Registra o movimento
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
-- ✅ VERIFICAÇÃO
-- ================================================================================
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'public' AND table_name IN ('emprestimos', 'emprestimo_movimentos');

SELECT routine_name FROM information_schema.routines
WHERE routine_schema = 'public' AND routine_name IN ('registrar_emprestimo', 'receber_emprestimo');
