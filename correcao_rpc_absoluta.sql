-- ================================================================================
-- CORREÇÃO ABSOLUTA: Bug de Recebimento - Solução Robusta
-- ================================================================================
-- PROBLEMA: Construção de JSON string está gerando JSON inválido
-- SOLUÇÃO: Usar COALESCE e arrays JSONB nativos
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

        -- 3. Atualizar a venda
        UPDATE public.vendas
        SET 
            saldo_devedor = saldo_devedor - v_abatido,
            status = CASE 
                WHEN (saldo_devedor - v_abatido) = 0 THEN 'paga'::varchar
                ELSE 'parcial'::varchar
            END
        WHERE id = v_venda.id;

        -- 4. Registrar a amortização
        INSERT INTO public.amortizacoes (pagamento_id, venda_id, valor_amortizado)
        VALUES (v_pagamento_id, v_venda.id, v_abatido);

        -- 5. Guardar informações para retorno
        v_amortizacoes := v_amortizacoes || jsonb_build_object(
            'venda_id', v_venda.id::text,
            'valor_amortizado', v_abatido,
            'saldo_restante_venda', v_venda.saldo_devedor - v_abatido
        )::jsonb;

    END LOOP;

    -- Retornar JSON com sucesso
    RETURN jsonb_build_object(
        'pagamento_id', v_pagamento_id::text,
        'valor_pago', p_valor_pagamento,
        'saldo_troco_credito', v_saldo_restante,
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
-- 🎉 Pronto! Teste no app!
-- ================================================================================
