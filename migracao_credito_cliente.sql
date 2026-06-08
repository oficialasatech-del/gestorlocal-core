-- MIGRAÇÃO: Adicionar suporte a Saldo Positivo (Crédito de Cliente)
-- ================================================================================
-- Esta migração:
-- 1. Adiciona coluna saldo_credito na tabela clientes
-- 2. Modifica a SP registrar_pagamento_cascata para gerar crédito em pagamentos excedentes
-- 3. Cria nova SP usar_credito_na_venda para aplicar crédito em novas vendas
-- ================================================================================

-- 1. ADICIONAR COLUNA DE SALDO CRÉDITO NA TABELA CLIENTES
-- ================================================================================
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS saldo_credito NUMERIC(10, 2) DEFAULT 0.00;

ALTER TABLE public.vendas ADD COLUMN IF NOT EXISTS credito_utilizado NUMERIC(10, 2) DEFAULT 0.00;

-- Criar índice para otimizar filtros por crédito
CREATE INDEX IF NOT EXISTS idx_clientes_saldo_credito ON public.clientes(saldo_credito) WHERE saldo_credito > 0;

-- 2. MODIFICAR STORED PROCEDURE: REGISTRAR PAGAMENTO EM CASCATA COM GERAÇÃO E USO DE CRÉDITO
-- ================================================================================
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

    -- Registrar a entrada do pagamento geral. A tabela pagamentos guarda o dinheiro recebido.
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

    -- Debitar apenas o crédito realmente aplicado nas vendas.
    v_credito_utilizado := LEAST(p_valor_credito, v_total_amortizado);

    -- Se sobrar valor após quitar vendas, somente dinheiro excedente vira novo crédito.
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

-- 3. NOVA STORED PROCEDURE: USAR CRÉDITO NA VENDA
-- ================================================================================
-- Esta function calcula o impacto de usar crédito em uma nova venda
-- e retorna informações para persistência no banco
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
    -- Validar valores
    IF p_valor_venda <= 0 THEN
        RAISE EXCEPTION 'O valor da venda deve ser maior que zero.';
    END IF;

    -- Buscar saldo crédito atual do cliente
    SELECT saldo_credito INTO v_saldo_credito
    FROM public.clientes
    WHERE id = p_cliente_id
    FOR UPDATE;

    IF v_saldo_credito IS NULL THEN
        RAISE EXCEPTION 'Cliente não encontrado.';
    END IF;

    -- Se deseja usar crédito e há saldo disponível
    IF p_usar_credito AND v_saldo_credito > 0 THEN
        IF v_saldo_credito >= p_valor_venda THEN
            -- Crédito cobre toda a venda
            v_credito_utilizado := p_valor_venda;
            v_saldo_devedor_final := 0;
            v_status_venda := 'paga'::varchar;
        ELSE
            -- Crédito cobre parcialmente
            v_credito_utilizado := v_saldo_credito;
            v_saldo_devedor_final := p_valor_venda - v_saldo_credito;
            v_status_venda := 'aberta'::varchar;
        END IF;

        -- Atualizar saldo crédito do cliente
        UPDATE public.clientes
        SET saldo_credito = saldo_credito - v_credito_utilizado
        WHERE id = p_cliente_id;
    ELSE
        -- Não usa crédito ou não há crédito disponível
        v_saldo_devedor_final := p_valor_venda;
        v_status_venda := 'aberta'::varchar;
    END IF;

    -- Retornar informações para a aplicação
    RETURN jsonb_build_object(
        'valor_venda_original', (p_valor_venda)::numeric,
        'credito_utilizado', (v_credito_utilizado)::numeric,
        'saldo_devedor_final', (v_saldo_devedor_final)::numeric,
        'status_venda', v_status_venda,
        'novo_saldo_credito', (v_saldo_credito - v_credito_utilizado)::numeric
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- FIM DA MIGRAÇÃO
-- ================================================================================
-- Próximo passo: Atualizar os modelos Dart (Cliente, Venda) e repositórios
