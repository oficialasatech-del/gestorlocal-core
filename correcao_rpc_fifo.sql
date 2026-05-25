-- ================================================================================
-- CORREÇÃO DE PAGAMENTO CASCATA - FIFO Correto
-- ================================================================================
-- PROBLEMA: Estava abatendo parcialmente de múltiplas vendas
-- SOLUÇÃO: Garantir que abate totalmente da venda mais antiga ANTES de ir para próxima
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
    v_amortizacoes JSONB[] := ARRAY[]::JSONB[];
    v_venda_saldo_antes NUMERIC(10, 2);
BEGIN
    -- Validar o valor do pagamento
    IF p_valor_pagamento <= 0 THEN
        RAISE EXCEPTION 'O valor do pagamento deve ser maior que zero.';
    END IF;

    -- 1. Registrar a entrada do pagamento geral
    INSERT INTO public.pagamentos (cliente_id, valor_total)
    VALUES (p_cliente_id, p_valor_pagamento)
    RETURNING id INTO v_pagamento_id;

    -- 2. Buscar vendas em aberto, ordenadas pela mais antiga (FIFO)
    FOR v_venda IN 
        SELECT id, saldo_devedor
        FROM public.vendas
        WHERE cliente_id = p_cliente_id 
          AND saldo_devedor > 0
          AND status != 'paga'
        ORDER BY created_at ASC
        FOR UPDATE
    LOOP
        EXIT WHEN v_saldo_restante <= 0;

        -- Guardar saldo antes da operação
        v_venda_saldo_antes := v_venda.saldo_devedor;

        -- Determinar quanto abater: o saldo da venda OU o saldo restante do pagamento
        -- (o MENOR dos dois)
        v_abatido := LEAST(v_saldo_restante, v_venda.saldo_devedor);

        -- Garantir que não há valores muito pequenos por arredondamento
        IF v_abatido < 0.01 THEN
            v_abatido := 0;
        END IF;

        -- Se há algo a abater, processar
        IF v_abatido > 0 THEN
            v_saldo_restante := v_saldo_restante - v_abatido;
            
            -- Arredondar para evitar problemas de ponto flutuante
            v_saldo_restante := ROUND(v_saldo_restante, 2);

            -- 3. Atualizar a venda
            UPDATE public.vendas
            SET 
                saldo_devedor = ROUND(saldo_devedor - v_abatido, 2),
                status = CASE 
                    WHEN ROUND(saldo_devedor - v_abatido, 2) <= 0 THEN 'paga'::varchar
                    ELSE 'parcial'::varchar
                END
            WHERE id = v_venda.id;

            -- 4. Registrar a amortização
            INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado, created_at)
            VALUES (v_pagamento_id, v_venda.id, v_abatido, NOW());

            -- 5. Guardar informações para retorno
            v_amortizacoes := v_amortizacoes || jsonb_build_object(
                'venda_id', v_venda.id::text,
                'valor_amortizado', v_abatido,
                'saldo_antes', v_venda_saldo_antes,
                'saldo_depois', ROUND(v_venda_saldo_antes - v_abatido, 2)
            )::jsonb;
        END IF;

    END LOOP;

    -- Atualizar o pagamento com o valor efetivamente amortizado
    UPDATE public.pagamentos
    SET 
        valor_amortizado = p_valor_pagamento - v_saldo_restante,
        valor_troco_credito = v_saldo_restante,
        updated_at = NOW()
    WHERE id = v_pagamento_id;

    -- Retornar JSON com sucesso
    RETURN jsonb_build_object(
        'sucesso', true,
        'pagamento_id', v_pagamento_id::text,
        'valor_pagamento_recebido', p_valor_pagamento,
        'valor_amortizado', p_valor_pagamento - v_saldo_restante,
        'saldo_troco_credito', ROUND(v_saldo_restante, 2),
        'total_amortizacoes', array_length(v_amortizacoes, 1),
        'amortizacoes', COALESCE(array_to_json(v_amortizacoes), '[]'::json)
    );

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- Verificar se foi criada
-- ================================================================================
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata';

-- ================================================================================
-- DEBUG: Verificar estrutura das tabelas
-- ================================================================================
-- SELECT column_name, data_type FROM information_schema.columns 
-- WHERE table_name = 'pagamentos' ORDER BY ordinal_position;

-- SELECT column_name, data_type FROM information_schema.columns 
-- WHERE table_name = 'amortizacoes' ORDER BY ordinal_position;
