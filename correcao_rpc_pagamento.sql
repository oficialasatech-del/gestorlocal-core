-- ================================================================================
-- CORREÇÃO: BUG DE RECEBIMENTO - jsonb_build_obj type casting
-- ================================================================================
-- PROBLEMA: jsonb_build_obj estava falhando por falta de type casts
-- SOLUÇÃO: Adicionar ::text e ::numeric explícitos
-- 
-- ERRO ANTERIOR:
-- PostgrestException(message: function jsonb_build_obj(unknown, uuid, unknown, numeric, unknown, numeric) does not exist
--
-- Como aplicar esta correção:
-- 1. Abra Supabase > SQL Editor
-- 2. Cole o conteúdo deste arquivo
-- 3. Clique em "Run"
-- 4. Teste o recebimento novamente no app
-- ================================================================================

-- PASSO 1: Dropar a função antiga
DROP FUNCTION IF EXISTS public.registrar_pagamento_cascata(uuid, numeric) CASCADE;

-- PASSO 2: Criar a função corrigida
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
        -- ⚠️ FIX: Type casts explícitos adicionados
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_obj(
            'venda_id', v_venda.id::text,
            'valor_amortizado', (v_abatido)::numeric,
            'saldo_restante_venda', (v_venda.saldo_devedor - v_abatido)::numeric
        );

    END LOOP;

    -- Retornar um JSON com o resumo do que foi processado
    -- ⚠️ FIX: Type casts explícitos adicionados
    RETURN jsonb_build_obj(
        'pagamento_id', v_pagamento_id::text,
        'valor_pago', (p_valor_pagamento)::numeric,
        'saldo_troco_credito', (v_saldo_restante)::numeric,
        'amortizacoes', v_detalhes_amortizacoes
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ================================================================================
-- ✅ TESTE RÁPIDO: Execute para confirmar que a função foi criada
-- ================================================================================
-- Resultado esperado: 1 linha com "registrar_pagamento_cascata"

SELECT routine_name 
FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata';

-- ================================================================================
-- 🎉 PRONTO! Agora você pode testar o recebimento no app
-- ================================================================================
