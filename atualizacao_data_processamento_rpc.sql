-- ================================================================================
-- ATUALIZAÇÃO: Registrar data_processamento em cada amortização
-- ================================================================================
-- Modifica a Stored Procedure para incluir data_processamento em amortizacoes
-- ================================================================================

DROP FUNCTION IF EXISTS public.registrar_pagamento_cascata(uuid, numeric) CASCADE;

CREATE OR REPLACE FUNCTION public.registrar_pagamento_cascata(
    p_cliente_id UUID,
    p_valor_pagamento NUMERIC(10, 2)
) RETURNS JSONB AS $$
DECLARE
    v_pagamento_id UUID;
    v_venda RECORD;
    v_saldo_restante NUMERIC(10, 2) := p_valor_pagamento;
    v_abatido NUMERIC(10, 2);
    v_detalhes_amortizacoes JSONB := '[]'::jsonb;
    v_data_processamento TIMESTAMP WITH TIME ZONE := NOW();
BEGIN
    -- Validar o valor do pagamento
    IF p_valor_pagamento <= 0 THEN
        RAISE EXCEPTION 'O valor do pagamento deve ser maior que zero.';
    END IF;

    -- 1. Registrar a entrada do pagamento geral
    INSERT INTO public.pagamentos (cliente_id, valor_total, data_processamento)
    VALUES (p_cliente_id, p_valor_pagamento, v_data_processamento)
    RETURNING id INTO v_pagamento_id;

    -- 2. Buscar vendas em aberto, ordenadas pela mais antiga (FIFO)
    FOR v_venda IN 
        SELECT id, saldo_devedor, valor_total
        FROM public.vendas
        WHERE cliente_id = p_cliente_id AND saldo_devedor > 0
        ORDER BY created_at ASC
        FOR UPDATE
    LOOP
        -- Se o saldo do pagamento acabou, encerra o loop
        EXIT WHEN v_saldo_restante <= 0;

        -- FIFO: Calcular o quanto será abatido nesta venda específica
        IF v_saldo_restante >= v_venda.saldo_devedor THEN
            v_abatido := v_venda.saldo_devedor;
        ELSE
            v_abatido := v_saldo_restante;
        END IF;

        -- Reduzir o saldo restante do pagamento
        v_saldo_restante := v_saldo_restante - v_abatido;

        -- 3. Atualizar a venda com o novo saldo devedor e status correspondente
        UPDATE public.vendas
        SET 
            saldo_devedor = saldo_devedor - v_abatido,
            status = CASE 
                WHEN (saldo_devedor - v_abatido) = 0 THEN 'paga'::varchar
                ELSE 'parcial'::varchar
            END
        WHERE id = v_venda.id;

        -- 4. Registrar a amortização individual COM data_processamento
        INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado, data_processamento)
        VALUES (v_pagamento_id, v_venda.id, v_abatido, v_data_processamento);

        -- 5. Guardar informações para o retorno do JSON
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_object(
            'venda_id', v_venda.id::text,
            'valor_amortizado', (v_abatido)::numeric,
            'data_processamento', v_data_processamento::text,
            'saldo_restante_venda', (v_venda.saldo_devedor - v_abatido)::numeric
        );

    END LOOP;

    -- Retornar um JSON com o resumo do que foi processado
    RETURN jsonb_build_object(
        'pagamento_id', v_pagamento_id::text,
        'valor_pago', (p_valor_pagamento)::numeric,
        'data_processamento', v_data_processamento::text,
        'saldo_troco_credito', (v_saldo_restante)::numeric,
        'amortizacoes', v_detalhes_amortizacoes
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- ✅ TESTE: Confirmar que a função foi criada
-- ================================================================================
SELECT routine_name 
FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata';
