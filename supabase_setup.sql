-- ================================================================================
-- SCRIPT DE SETUP DO BANCO DE DADOS - CRÉDITO LOCAL
-- ================================================================================
-- Este script cria todas as tabelas, índices e políticas de segurança necessárias
-- para o funcionamento do app Crédito Local.
--
-- INSTRUÇÕES:
-- 1. Acesse: https://app.supabase.com
-- 2. Selecione seu projeto
-- 3. Vá a: SQL Editor → New Query
-- 4. Cole o conteúdo deste arquivo
-- 5. Clique em "Run"
-- 6. Aguarde a conclusão
--
-- ================================================================================

-- 1. HABILITAR EXTENSÕES
-- ================================================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2. CRIAR TABELA DE CLIENTES
-- ================================================================================
-- Armazena os dados básicos dos clientes (compradores) do comerciante
-- Cada comerciante gerencia seus próprios clientes através do user_id
CREATE TABLE public.clientes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nome VARCHAR(255) NOT NULL,
    telefone VARCHAR(20) NOT NULL,
    telefone_secundario VARCHAR(20),
    email VARCHAR(255),
    endereco TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Índice para otimizar queries por comerciante
CREATE INDEX idx_clientes_user_id ON public.clientes(user_id);

-- 3. CRIAR TABELA DE LOJAS
-- ================================================================================
-- Armazena as informações da loja do comerciante para aparecer nas mensagens e comprovantes.
CREATE TABLE public.lojas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    nome VARCHAR(255) NOT NULL,
    telefone VARCHAR(20),
    endereco TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE
);

CREATE UNIQUE INDEX idx_lojas_user_id ON public.lojas(user_id);

-- 4. CRIAR TABELA DE VENDAS (CONTAS DE FIADO)
-- ================================================================================
-- Armazena cada venda/compra realizada por um cliente
-- Pode ser à vista ou fiado, com saldo devedor que será amortizado
CREATE TABLE public.vendas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    descricao TEXT NOT NULL,
    quantidade INT DEFAULT 1 NOT NULL,
    valor_total NUMERIC(10, 2) NOT NULL CHECK (valor_total > 0),
    saldo_devedor NUMERIC(10, 2) NOT NULL CHECK (saldo_devedor >= 0),
    tipo_pagamento VARCHAR(20) DEFAULT 'fiado' NOT NULL CHECK (tipo_pagamento IN ('a_vista', 'fiado')),
    status VARCHAR(20) DEFAULT 'aberta' NOT NULL CHECK (status IN ('aberta', 'parcial', 'paga')),
    data_vencimento DATE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Índices para otimizar buscas e ordenação
CREATE INDEX idx_vendas_cliente_saldo ON public.vendas(cliente_id) WHERE (saldo_devedor > 0);
CREATE INDEX idx_vendas_created_at ON public.vendas(created_at ASC);

-- 4. CRIAR TABELA DE PAGAMENTOS
-- ================================================================================
-- Armazena histórico de pagamentos realizados pelos clientes
-- Cada pagamento pode ser amortizado em cascata em múltiplas vendas
CREATE TABLE public.pagamentos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    valor_total NUMERIC(10, 2) NOT NULL CHECK (valor_total > 0),
    data_pagamento TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 5. CRIAR TABELA DE AMORTIZAÇÕES
-- ================================================================================
-- Mapeia como cada pagamento foi distribuído entre as vendas (cascata)
-- Exemplo: Pagamento de 250 abate 100 de venda A + 150 de venda B
CREATE TABLE public.amortizacoes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pagamento_id UUID NOT NULL REFERENCES public.pagamentos(id) ON DELETE CASCADE,
    venda_id UUID NOT NULL REFERENCES public.vendas(id) ON DELETE CASCADE,
    valor_amortizado NUMERIC(10, 2) NOT NULL CHECK (valor_amortizado > 0),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 6. HABILITAR ROW LEVEL SECURITY (RLS)
-- ================================================================================
-- Garante que cada comerciante veja apenas seus dados
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vendas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pagamentos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.amortizacoes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lojas ENABLE ROW LEVEL SECURITY;

-- 7. CRIAR POLÍTICAS DE SEGURANÇA (RLS)
-- ================================================================================
-- Política para CLIENTES: Comerciante gerencia apenas seus clientes
CREATE POLICY "Comerciantes podem gerenciar seus próprios clientes" 
ON public.clientes 
FOR ALL 
TO authenticated 
USING (auth.uid() = user_id) 
WITH CHECK (auth.uid() = user_id);

-- Política para LOJAS: Comerciante gerencia sua própria loja
CREATE POLICY "Comerciantes podem gerenciar sua própria loja"
ON public.lojas
FOR ALL
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

-- Política para VENDAS: Comerciante gerencia vendas de seus clientes
CREATE POLICY "Comerciantes gerenciam vendas dos seus clientes" 
ON public.vendas 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.vendas.cliente_id AND c.user_id = auth.uid()
));

-- Política para PAGAMENTOS: Comerciante gerencia pagamentos de seus clientes
CREATE POLICY "Comerciantes gerenciam pagamentos dos seus clientes" 
ON public.pagamentos 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.pagamentos.cliente_id AND c.user_id = auth.uid()
));

-- Política para AMORTIZAÇÕES: Comerciante gerencia amortizações de seus clientes
CREATE POLICY "Comerciantes gerenciam amortizacoes dos seus clientes" 
ON public.amortizacoes 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.pagamentos p
    JOIN public.clientes c ON c.id = p.cliente_id
    WHERE p.id = public.amortizacoes.pagamento_id AND c.user_id = auth.uid()
));

-- ================================================================================
-- FIM DO SCRIPT DE SETUP
-- ================================================================================
-- Se você chegou aqui sem erros, o banco de dados foi configurado com sucesso!
-- Próximo passo: Criar a Stored Procedure registrar_pagamento_cascata()
-- ================================================================================
