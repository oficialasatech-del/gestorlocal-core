-- ================================================================================
-- STORED PROCEDURE: REGISTRAR PAGAMENTO EM CASCATA
-- ================================================================================
-- Esta função implementa o algoritmo de amortização em cascata FIFO
-- (First In, First Out) - Primeiro a dever, primeiro a receber
--
-- LÓGICA:
-- 1. Cliente tem Venda A (100) + Venda B (300) = 400 de dívida
-- 2. Cliente paga 250
-- 3. Função executa: Abate 100 de A (quitada) + 150 de B (restam 150)
-- 4. Retorna JSON com detalhes de cada abatimento
--
-- SEGURANÇA:
-- - Usa transação (tudo ou nada)
-- - Usa FOR UPDATE para evitar race conditions
-- - Valida valores
--
-- ================================================================================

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
BEGIN
    -- Validar o valor do pagamento
    IF p_valor_pagamento <= 0 THEN
        RAISE EXCEPTION 'O valor do pagamento deve ser maior que zero.';
    END IF;

    -- 1. Registrar a entrada do pagamento geral
    INSERT INTO public.pagamentos (cliente_id, valor_total)
    VALUES (p_cliente_id, p_valor_pagamento)
    RETURNING id INTO v_pagamento_id;

    -- 2. Buscar vendas em aberto, ordenadas pela mais antiga (FIFO - First In, First Out)
    -- Usamos FOR UPDATE nas vendas para evitar concorrência desordenada
    FOR v_venda IN 
        SELECT id, saldo_devedor, valor_total
        FROM public.vendas
        WHERE cliente_id = p_cliente_id AND saldo_devedor > 0
        ORDER BY created_at ASC
        FOR UPDATE
    LOOP
        -- Se o saldo do pagamento acabou, encerra o loop
        EXIT WHEN v_saldo_restante <= 0;

        -- Calcular o quanto será abatido nesta venda específica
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

        -- 4. Registrar a amortização individual
        INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado)
        VALUES (v_pagamento_id, v_venda.id, v_abatido);

        -- Guardar informações para o retorno do JSON
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_obj(
            'venda_id', v_venda.id::text,
            'valor_amortizado', (v_abatido)::numeric,
            'saldo_restante_venda', (v_venda.saldo_devedor - v_abatido)::numeric
        );

    END LOOP;

    -- Retornar um JSON com o resumo do que foi processado
    RETURN jsonb_build_obj(
        'pagamento_id', v_pagamento_id::text,
        'valor_pago', (p_valor_pagamento)::numeric,
        'saldo_troco_credito', (v_saldo_restante)::numeric,
        'amortizacoes', v_detalhes_amortizacoes
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- FIM DA STORED PROCEDURE
-- ================================================================================
-- Se você chegou aqui sem erros, a função foi criada com sucesso!
-- Próximo passo: Testar a conexão do app com o banco
-- ================================================================================
