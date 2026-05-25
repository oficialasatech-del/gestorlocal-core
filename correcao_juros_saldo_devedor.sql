-- ================================================================================
-- CORREÇÃO: Juros Simples - Garantir que saldo_devedor inclui juros
-- ================================================================================
-- PROBLEMA: O saldo_devedor estava sendo salvo sem incluir os juros, causando
--          subcobrança quando o pagamento era processado.
--
-- SOLUÇÃO:  Atualizar a RPC para não recalcular juros (já estão em saldo_devedor)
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
    v_valor_juros NUMERIC(10, 2);
    v_saldo_com_juros NUMERIC(10, 2);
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
        SELECT id, saldo_devedor, valor_total, percentual_juros
        FROM public.vendas
        WHERE cliente_id = p_cliente_id AND saldo_devedor > 0
        ORDER BY created_at ASC
        FOR UPDATE
    LOOP
        -- Se o saldo do pagamento acabou, encerra o loop
        EXIT WHEN v_saldo_restante <= 0;

        -- Nota: saldo_devedor já INCLUI juros (pré-calculados na criação da venda)
        -- Então usamos direto sem recalcular
        v_saldo_com_juros := v_venda.saldo_devedor;
        
        -- O valor_juros é armazenado para referência histórica
        -- Calculado como a proporção de juros no saldo_devedor
        IF v_venda.percentual_juros > 0 THEN
            v_valor_juros := ROUND((v_venda.valor_total * v_venda.percentual_juros / 100), 2);
        ELSE
            v_valor_juros := 0;
        END IF;

        -- FIFO: Calcular o quanto será abatido nesta venda específica
        IF v_saldo_restante >= v_saldo_com_juros THEN
            v_abatido := v_saldo_com_juros;
        ELSE
            v_abatido := v_saldo_restante;
        END IF;

        -- Reduzir o saldo restante do pagamento
        v_saldo_restante := v_saldo_restante - v_abatido;

        -- 3. Atualizar a venda com o novo saldo devedor e status correspondente
        UPDATE public.vendas
        SET 
            saldo_devedor = CASE 
                WHEN (v_saldo_com_juros - v_abatido) <= 0 THEN 0
                ELSE (v_saldo_com_juros - v_abatido)
            END,
            status = CASE 
                WHEN (v_saldo_com_juros - v_abatido) <= 0 THEN 'paga'::varchar
                ELSE 'parcial'::varchar
            END
        WHERE id = v_venda.id;

        -- 4. Registrar a amortização individual COM data_processamento e valor_juros
        INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado, valor_juros, data_processamento)
        VALUES (v_pagamento_id, v_venda.id, v_abatido, v_valor_juros, v_data_processamento);

        -- 5. Guardar informações para o retorno do JSON
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_object(
            'venda_id', v_venda.id::text,
            'valor_abatido', (v_abatido)::numeric,
            'valor_juros', (v_valor_juros)::numeric,
            'saldo_anterior_com_juros', (v_saldo_com_juros)::numeric,
            'data_processamento', v_data_processamento::text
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
-- ✅ TESTE: Confirmar que a função foi atualizada
-- ================================================================================
SELECT routine_name 
FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata';
