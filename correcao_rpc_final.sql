-- ================================================================================
-- CORREÇÃO SIMPLIFICADA: Bug de Recebimento
-- ================================================================================
-- A solução mais simples: usar format() para construir JSON como string
-- Isso evita completamente problemas de type inference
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
    v_amortizacoes_json TEXT := '[]';
BEGIN
    IF p_valor_pagamento <= 0 THEN
        RAISE EXCEPTION 'O valor do pagamento deve ser maior que zero.';
    END IF;

    INSERT INTO public.pagamentos (cliente_id, valor_total)
    VALUES (p_cliente_id, p_valor_pagamento)
    RETURNING id INTO v_pagamento_id;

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

        -- Construir JSON como string e depois parsear
        v_amortizacoes_json := v_amortizacoes_json || format(
            E'{"venda_id":"%s","valor_amortizado":%s,"saldo_restante_venda":%s},',
            v_venda.id::text,
            v_abatido,
            v_venda.saldo_devedor - v_abatido
        );

    END LOOP;

    -- Remover última vírgula e fechar array
    IF v_amortizacoes_json != '[]' THEN
        v_amortizacoes_json := '[' || rtrim(v_amortizacoes_json, ',') || ']';
    END IF;

    -- Retornar JSON bem formado
    RETURN format(
        E'{"pagamento_id":"%s","valor_pago":%s,"saldo_troco_credito":%s,"amortizacoes":%s}',
        v_pagamento_id::text,
        p_valor_pagamento,
        v_saldo_restante,
        v_amortizacoes_json
    )::jsonb;

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- Verificar se foi criada
-- ================================================================================
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata';

-- ================================================================================
-- Teste manual (remova -- abaixo se quiser testar)
-- ================================================================================
-- SELECT * FROM public.registrar_pagamento_cascata(
--   '2e712f62-73bf-4f59-86b0-0a7a590b0d98'::uuid, 
--   100.00::numeric
-- );
