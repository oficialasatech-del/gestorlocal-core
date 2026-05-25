-- ================================================================================
-- MIGRAÇÃO: Adicionar campos para CRUD de Clientes
-- ================================================================================
-- Este script adiciona campos para suportar:
-- 1. Edição de clientes
-- 2. Soft delete (arquivar sem perder histórico)
-- 3. Status (ativo/inativo)

-- ================================================================================
-- 1. Adicionar coluna 'status' na tabela clientes
-- ================================================================================
-- status pode ser: 'ativo', 'inativo', 'arquivado'

ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS status VARCHAR(20) DEFAULT 'ativo' CHECK (status IN ('ativo', 'inativo', 'arquivado'));

-- ================================================================================
-- 2. Adicionar coluna 'deleted_at' para soft delete
-- ================================================================================
-- Permite recuperar histórico mesmo de clientes deletados

ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;

-- ================================================================================
-- 3. Adicionar coluna 'updated_at' para auditoria
-- ================================================================================
-- Registra quando o cliente foi atualizado pela última vez

ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());

-- ================================================================================
-- 4. Adicionar campos opcionais de contato
-- ================================================================================
-- Permite armazenar telefone alternativo, email ou endereço do cliente

ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS telefone_secundario VARCHAR(20);
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS email VARCHAR(255);
ALTER TABLE public.clientes ADD COLUMN IF NOT EXISTS endereco TEXT;

-- ================================================================================
-- 5. Criar índice para filtrar clientes ativos
-- ================================================================================
-- Otimiza queries que buscam apenas clientes "ativo"

CREATE INDEX IF NOT EXISTS idx_clientes_status ON public.clientes(status) WHERE status = 'ativo';

-- ================================================================================
-- 5. Criar índice para soft delete
-- ================================================================================
-- Otimiza queries que excluem clientes deletados

CREATE INDEX IF NOT EXISTS idx_clientes_deleted_at ON public.clientes(deleted_at);

-- ================================================================================
-- FIM DA MIGRAÇÃO
-- ================================================================================
-- Próximo passo: Atualizar os modelos Dart e repository
