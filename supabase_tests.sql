-- ================================================================================
-- TESTES DE VERIFICAÇÃO - FASE 2
-- ================================================================================
-- Use estes scripts para verificar se tudo foi criado corretamente no Supabase

-- ================================================================================
-- TESTE 1: Verificar se as 4 tabelas foram criadas
-- ================================================================================
-- Resultado esperado: 4 linhas (amortizacoes, clientes, pagamentos, vendas)

SELECT table_name 
FROM information_schema.tables 
WHERE table_schema = 'public' 
ORDER BY table_name;

-- ================================================================================
-- TESTE 2: Verificar se a Stored Procedure foi criada
-- ================================================================================
-- Resultado esperado: 1 linha (registrar_pagamento_cascata)

SELECT routine_name, routine_type
FROM information_schema.routines 
WHERE routine_schema = 'public'
ORDER BY routine_name;

-- ================================================================================
-- TESTE 3: Verificar se RLS está ativado em todas as tabelas
-- ================================================================================
-- Resultado esperado: 4 linhas com rowsecurity = true

SELECT tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'public'
ORDER BY tablename;

-- ================================================================================
-- TESTE 4: Verificar índices criados
-- ================================================================================
-- Resultado esperado: 4 índices (1 para clientes, 2 para vendas, 1 para cada política)

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

-- ================================================================================
-- TESTE 5: Verificar políticas de RLS
-- ================================================================================
-- Resultado esperado: 4 políticas (uma para cada tabela)

SELECT policyname, tablename
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

-- ================================================================================
-- TESTE 6: Testar INSERT em clientes (com erro esperado)
-- ================================================================================
-- Este teste falhará porque você não está autenticado como 'auth.uid()'
-- Isso é ESPERADO e prova que RLS está funcionando!
-- Resultado esperado: ERROR new row violates row-level security policy

-- INSERT INTO public.clientes (user_id, nome, telefone) 
-- VALUES ('00000000-0000-0000-0000-000000000000', 'Teste', '11999999999');

-- ================================================================================
-- TESTE 7: Verificar estrutura da tabela vendas
-- ================================================================================

SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'vendas'
ORDER BY ordinal_position;

-- ================================================================================
-- TESTE 8: Verificar estrutura da tabela amortizacoes
-- ================================================================================

SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'amortizacoes'
ORDER BY ordinal_position;

-- ================================================================================
-- ✅ SE TODOS OS TESTES PASSARAM, O BANCO ESTÁ PRONTO!
-- ================================================================================
-- Próximo passo: Voltar para o app Flutter e testar conexão com Fase 3 (Auth)
