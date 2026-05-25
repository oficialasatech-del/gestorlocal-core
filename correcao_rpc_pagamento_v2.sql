-- ================================================================================
-- CORREÇÃO FINAL: Bug de Recebimento - Solução com jsonb_build_object
-- ================================================================================
-- PROBLEMA: jsonb_build_obj ainda rejeitava tipos mesmo com casts
-- SOLUÇÃO: Usar jsonb_build_object (sem underscore) ou converter tudo para JSON
--
-- Erro que estava recebendo:
-- PostgrestException(message: function jsonb_build_obj(unknown, text, unknown, numeric, unknown, numeric) does not exist
--
-- NOVO APPROACH: Usar json concatenação direta com to_jsonb()
-- ================================================================================

-- PASSO 1: Dropar a função antiga
DROP FUNCTION IF EXISTS public.registrar_pagamento_cascata(uuid, numeric) CASCADE;

-- PASSO 2: Criar a função corrigida com abordagem alternativa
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

        -- Calcular o quanto será abatido nesta venda específica
        IF v_saldo_restante >= v_venda.saldo_devedor THEN
            v_abatido := v_venda.saldo_devedor;
        ELSE
            v_abatido := v_saldo_restante;
        END IF;

        -- Reduzir o saldo restante do pagamento
        v_saldo_restante := v_saldo_restante - v_abatido;

        -- 3. Atualizar a venda com o novo saldo devedor e status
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

        -- 5. Guardar informações para o retorno do JSON
        -- ⚠️ SOLUÇÃO: Usar jsonb_object com arrays tipados
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_object(
            ARRAY['venda_id', 'valor_amortizado', 'saldo_restante_venda']::text[],
            ARRAY[v_venda.id::text, v_abatido::text, (v_venda.saldo_devedor - v_abatido)::text]
        );

    END LOOP;

    -- Retornar um JSON com o resumo do que foi processado
    -- ⚠️ SOLUÇÃO: Usar jsonb_object com arrays tipados
    RETURN jsonb_object(
        ARRAY['pagamento_id', 'valor_pago', 'saldo_troco_credito', 'amortizacoes']::text[],
        ARRAY[v_pagamento_id::text, p_valor_pagamento::text, v_saldo_restante::text, v_detalhes_amortizacoes::text]
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- ✅ TESTE: Verifique se a função foi criada
-- ================================================================================

SELECT routine_name, routine_definition
FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata'
LIMIT 1;

-- ================================================================================
-- 🎉 Agora teste o recebimento no app!
-- ================================================================================
