-- ================================================================================
-- DIAGNÓSTICO: TESTE DA RPC registrar_pagamento_cascata
-- ================================================================================
-- Use este script para testar se a Stored Procedure está funcionando corretamente
-- Execute um teste por vez e verifique os resultados

-- ================================================================================
-- TESTE 1: Verificar se a função foi criada
-- ================================================================================
-- Resultado esperado: 1 linha com registrar_pagamento_cascata

SELECT routine_name, routine_type
FROM information_schema.routines 
WHERE routine_schema = 'public' AND routine_name = 'registrar_pagamento_cascata'
ORDER BY routine_name;

-- ================================================================================
-- TESTE 2: Listar todos os clientes (para pegar um ID válido para teste)
-- ================================================================================
-- Pegue um cliente_id que tenha vendas em aberto

SELECT id, nome, telefone, user_id
FROM public.clientes
LIMIT 5;

-- ================================================================================
-- TESTE 3: Verificar vendas abertas de um cliente específico
-- ================================================================================
-- INSTRUÇÕES:
-- 1. Substitua 'CLIENTE_ID_AQUI' pelo ID de um cliente real
-- 2. Execute e verifique se há vendas com saldo_devedor > 0

SELECT id, cliente_id, descricao, valor_total, saldo_devedor, status, created_at
FROM public.vendas
WHERE cliente_id = 'CLIENTE_ID_AQUI' AND saldo_devedor > 0
ORDER BY created_at ASC;

-- ================================================================================
-- TESTE 4: Executar a RPC manualmente (teste funcional completo)
-- ================================================================================
-- INSTRUÇÕES:
-- 1. Substitua 'CLIENTE_ID_AQUI' pelo ID de um cliente com vendas
-- 2. Substitua '50.00' pelo valor que deseja testar
-- 3. Execute e copie o resultado

SELECT * FROM public.registrar_pagamento_cascata(
  p_cliente_id := 'CLIENTE_ID_AQUI'::uuid,
  p_valor_pagamento := 50.00::numeric
);

-- ================================================================================
-- TESTE 5: Verificar se pagamento foi registrado
-- ================================================================================
-- Execute após TESTE 4 para confirmar que o pagamento foi criado

SELECT id, cliente_id, valor_total, data_pagamento, created_at
FROM public.pagamentos
WHERE cliente_id = 'CLIENTE_ID_AQUI'
ORDER BY created_at DESC
LIMIT 1;

-- ================================================================================
-- TESTE 6: Verificar amortizações registradas
-- ================================================================================
-- Execute para ver como o pagamento foi distribuído

SELECT a.id, a.pagamento_id, a.venda_id, a.valor_amortizado, a.created_at,
       v.descricao, v.saldo_devedor
FROM public.amortizacoes a
JOIN public.vendas v ON v.id = a.venda_id
WHERE a.pagamento_id IN (
  SELECT id FROM public.pagamentos
  WHERE cliente_id = 'CLIENTE_ID_AQUI'
  ORDER BY created_at DESC
  LIMIT 1
)
ORDER BY a.created_at ASC;

-- ================================================================================
-- TESTE 7: Verificar saldo atualizado das vendas
-- ================================================================================
-- Verifique se o saldo_devedor foi diminuído corretamente

SELECT id, cliente_id, descricao, valor_total, saldo_devedor, status
FROM public.vendas
WHERE cliente_id = 'CLIENTE_ID_AQUI'
ORDER BY created_at ASC;

-- ================================================================================
-- DIAGNÓSTICO COMPLETO EM UMA QUERY
-- ================================================================================
-- Se tudo estiver funcionando, este resultado mostrará o panorama completo

SELECT 
  'Clientes' as tipo, COUNT(*) as total
FROM public.clientes
UNION ALL
SELECT 'Vendas Abertas', COUNT(*) 
FROM public.vendas WHERE saldo_devedor > 0
UNION ALL
SELECT 'Pagamentos', COUNT(*) 
FROM public.pagamentos
UNION ALL
SELECT 'Amortizações', COUNT(*) 
FROM public.amortizacoes;

-- ================================================================================
-- FIM DO DIAGNÓSTICO
-- ================================================================================
-- Compartilhe os resultados para ajudar a debugar o problema!
