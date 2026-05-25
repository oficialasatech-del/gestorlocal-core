-- ================================================================================
-- MIGRAÇÃO: Adicionar data_processamento e campos necessários
-- ================================================================================

-- 1. Adicionar data_processamento nas tabelas (se não existir)
ALTER TABLE pagamentos 
ADD COLUMN IF NOT EXISTS data_processamento TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS valor_amortizado NUMERIC(10, 2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS valor_troco_credito NUMERIC(10, 2) DEFAULT 0;

ALTER TABLE amortizacoes
ADD COLUMN IF NOT EXISTS data_processamento TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS valor_juros NUMERIC(10, 2) DEFAULT 0;

-- 2. Adicionar campos de juros e parcelamento em vendas
ALTER TABLE vendas
ADD COLUMN IF NOT EXISTS percentual_juros NUMERIC(5, 2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS numero_parcela INTEGER DEFAULT 1,
ADD COLUMN IF NOT EXISTS total_parcelas INTEGER DEFAULT 1,
ADD COLUMN IF NOT EXISTS venda_parcelada_id UUID;

-- 3. Criar índices para melhor performance
CREATE INDEX IF NOT EXISTS idx_pagamentos_cliente_data ON pagamentos(cliente_id, data_processamento DESC);
CREATE INDEX IF NOT EXISTS idx_amortizacoes_venda_data ON amortizacoes(venda_id, data_processamento DESC);
CREATE INDEX IF NOT EXISTS idx_vendas_parcelas ON vendas(venda_parcelada_id) WHERE venda_parcelada_id IS NOT NULL;

-- ================================================================================
-- VERIFICAR ESTRUTURA
-- ================================================================================
-- SELECT column_name, data_type, column_default 
-- FROM information_schema.columns 
-- WHERE table_name IN ('pagamentos', 'amortizacoes', 'vendas')
-- ORDER BY table_name, ordinal_position;
