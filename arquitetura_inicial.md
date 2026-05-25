# Arquitetura e Modelagem: App de Controle de Fiado (Crédito Local)

Este documento apresenta a especificação técnica completa, modelagem de banco de dados, lógica do algoritmo de cascata e a arquitetura do projeto Flutter com Riverpod e Supabase.

---

## 1. Modelagem do Banco de Dados (Supabase SQL)

### Análise: Flutter vs. Supabase (Onde rodar o algoritmo de cascata?)
**Recomendação Técnica: Stored Procedure no Supabase (PL/pgSQL)**

Para garantir a **integridade dos dados**, **concorrência segura** e **alta performance**, a lógica de amortização em cascata deve rodar no banco de dados através de uma transação.
*   **Atomicidade (Tudo ou Nada):** Se o app Flutter falhar ou perder conexão no meio de múltiplos updates em tabelas diferentes (Vendas, Pagamentos, Amortizações), o banco ficaria inconsistente. Executando no banco via RPC, a operação é atômica.
*   **Concorrência:** Se dois caixas registrarem pagamentos ao mesmo tempo para o mesmo cliente, o PostgreSQL gerencia o bloqueio de linhas (`FOR UPDATE`), evitando que o saldo seja calculado incorretamente.
*   **Performance:** Reduz a transferência de dados na rede. Em vez de baixar todas as vendas em aberto, calcular no Flutter e subir vários updates/inserts, o Flutter faz apenas 1 chamada RPC com `cliente_id` e `valor_pago`.

### Script SQL para o Supabase (Tabelas e Relacionamentos)

```sql
-- Habilitar a extensão de UUID se não estiver ativa
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. TABELA DE CLIENTES
CREATE TABLE public.clientes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE, -- Dono do comércio
    nome VARCHAR(255) NOT NULL,
    telefone VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Índices para otimização
CREATE INDEX idx_clientes_user_id ON public.clientes(user_id);

-- 2. TABELA DE VENDAS (CONTAS DE FIADO)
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

-- Índices para busca rápida e ordenação cronológica das dívidas
CREATE INDEX idx_vendas_cliente_saldo ON public.vendas(cliente_id) WHERE (saldo_devedor > 0);
CREATE INDEX idx_vendas_created_at ON public.vendas(created_at ASC);

-- 3. TABELA DE HISTÓRICO DE PAGAMENTOS
CREATE TABLE public.pagamentos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cliente_id UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
    valor_total NUMERIC(10, 2) NOT NULL CHECK (valor_total > 0),
    data_pagamento TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. TABELA DE AMORTIZAÇÕES (Mapeia qual pagamento abateu qual venda e quanto)
CREATE TABLE public.amortizacoes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pagamento_id UUID NOT NULL REFERENCES public.pagamentos(id) ON DELETE CASCADE,
    venda_id UUID NOT NULL REFERENCES public.vendas(id) ON DELETE CASCADE,
    valor_amortizado NUMERIC(10, 2) NOT NULL CHECK (valor_amortizado > 0),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Habilitar RLS (Row Level Security) para segurança multi-inquilino
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vendas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pagamentos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.amortizacoes ENABLE ROW LEVEL SECURITY;

-- Políticas de Segurança (RLS) baseadas no user_id autenticado
-- Exemplo para Clientes:
CREATE POLICY "Comerciantes podem gerenciar seus próprios clientes" 
ON public.clientes 
FOR ALL 
TO authenticated 
USING (auth.uid() = user_id) 
WITH CHECK (auth.uid() = user_id);

-- Para Vendas, Pagamentos e Amortizações, ligamos através do cliente_id correspondente
CREATE POLICY "Comerciantes gerenciam vendas dos seus clientes" 
ON public.vendas 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.vendas.cliente_id AND c.user_id = auth.uid()
));

CREATE POLICY "Comerciantes gerenciam pagamentos dos seus clientes" 
ON public.pagamentos 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.clientes c 
    WHERE c.id = public.pagamentos.cliente_id AND c.user_id = auth.uid()
));

CREATE POLICY "Comerciantes gerenciam amortizacoes dos seus clientes" 
ON public.amortizacoes 
FOR ALL 
TO authenticated 
USING (EXISTS (
    SELECT 1 FROM public.pagamentos p
    JOIN public.clientes c ON c.id = p.cliente_id
    WHERE p.id = public.amortizacoes.pagamento_id AND c.user_id = auth.uid()
));
```

---

## 2. O Algoritmo de Cascata em SQL (Stored Procedure)

Esta função realiza a amortização em cascata de forma totalmente transacional dentro do banco de dados do Supabase.

```sql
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
        v_detalhes_amortizacoes := v_detalhes_amortizacoes || jsonb_build_obj(
            'venda_id', v_venda.id,
            'valor_amortizado', v_abatido,
            'saldo_restante_venda', (v_venda.saldo_devedor - v_abatido)
        );

    END LOOP;

    -- Retornar um JSON com o resumo do que foi processado
    RETURN jsonb_build_obj(
        'pagamento_id', v_pagamento_id,
        'valor_pago', p_valor_pagamento,
        'saldo_troco_credito', v_saldo_restante,
        'amortizacoes', v_detalhes_amortizacoes
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

---

## 3. Arquitetura de Pastas (Flutter/Riverpod)

Seguindo as melhores práticas do Riverpod e uma arquitetura orientada a features (**Feature-First**), a estrutura de pastas é desenhada da seguinte forma:

```text
lib/
├── main.dart                      # Inicialização do App e do Supabase
├── src/
│   ├── app.dart                   # Widget principal, rotas, MaterialApp
│   │
│   ├── core/                      # Recursos compartilhados e infraestrutura
│   │   ├── exceptions/            # Classes de erros personalizados
│   │   ├── theme/                 # Paleta de cores, tipografia (Estilo Premium)
│   │   ├── utils/                 # Extensões, formatadores (Moeda, WhatsApp)
│   │   └── providers/             # Provedores globais de infraestrutura
│   │       └── supabase_provider.dart # Provedor do SupabaseClient
│   │
│   └── features/                  # Módulos de negócio do aplicativo
│       │
│       ├── auth/                  # Autenticação do Comerciante
│       │   ├── data/
│       │   │   └── auth_repository.dart
│       │   ├── domain/
│       │   │   └── comerciante.dart
│       │   └── presentation/
│       │       └── login_screen.dart
│       │
│       ├── clientes/              # Cadastro e Visualização de Clientes
│       │   ├── data/
│       │   │   └── cliente_repository.dart
│       │   ├── domain/
│       │   │   └── cliente.dart
│       │   └── presentation/
│       │       ├── clientes_controller.dart
│       │       ├── clientes_list_screen.dart
│       │       └── cadastrar_cliente_screen.dart
│       │
│       ├── vendas/                # Lançamento e Histórico de Vendas
│       │   ├── data/
│       │   │   └── venda_repository.dart
│       │   ├── domain/
│       │   │   └── venda.dart
│       │   └── presentation/
│       │       ├── vendas_controller.dart
│       │       ├── registrar_venda_screen.dart
│       │       └── cliente_detalhe_screen.dart # Onde vê o saldo acumulado
│       │
│       └── pagamentos/            # Registro de Amortizações e Cascata
│           ├── data/
│           │   └── pagamento_repository.dart
│           ├── domain/
│           │   ├── pagamento.dart
│           │   └── amortizacao.dart
│           └── presentation/
│               ├── pagamentos_controller.dart
│               └── receber_pagamento_dialog.dart
```

---

## 4. Esboço dos Models em Dart

Abaixo estão os modelos de dados em Dart com suporte completo à conversão do/para o formato JSON do Supabase.

### Cliente Model (`lib/src/features/clientes/domain/cliente.dart`)

```dart
class Cliente {
  final String id;
  final String userId;
  final String nome;
  final String telefone;
  final DateTime createdAt;

  Cliente({
    required this.id,
    required this.userId,
    required this.nome,
    required this.telefone,
    required this.createdAt,
  });

  factory Cliente.fromJson(Map<String, dynamic> json) {
    return Cliente(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      nome: json['nome'] as String,
      telefone: json['telefone'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nome': nome,
      'telefone': telefone,
      'user_id': userId,
      // O 'id' e 'created_at' são gerados automaticamente pelo Supabase
    };
  }

  Cliente copyWith({
    String? id,
    String? userId,
    String? nome,
    String? telefone,
    DateTime? createdAt,
  }) {
    return Cliente(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      nome: nome ?? this.nome,
      telefone: telefone ?? this.telefone,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
```

### Venda Model (`lib/src/features/vendas/domain/venda.dart`)

```dart
enum TipoPagamento { aVista, fiado }
enum StatusVenda { aberta, parcial, paga }

class Venda {
  final String id;
  final String clienteId;
  final String descricao;
  final int quantidade;
  final double valorTotal;
  final double saldoDevedor;
  final TipoPagamento tipoPagamento;
  final StatusVenda status;
  final DateTime dataVencimento;
  final DateTime createdAt;

  Venda({
    required this.id,
    required this.clienteId,
    required this.descricao,
    required this.quantidade,
    required this.valorTotal,
    required this.saldoDevedor,
    required this.tipoPagamento,
    required this.status,
    required this.dataVencimento,
    required this.createdAt,
  });

  factory Venda.fromJson(Map<String, dynamic> json) {
    return Venda(
      id: json['id'] as String,
      clienteId: json['cliente_id'] as String,
      descricao: json['descricao'] as String,
      quantidade: json['quantidade'] as int,
      valorTotal: (json['valor_total'] as num).toDouble(),
      saldoDevedor: (json['saldo_devedor'] as num).toDouble(),
      tipoPagamento: json['tipo_pagamento'] == 'a_vista' 
          ? TipoPagamento.aVista 
          : TipoPagamento.fiado,
      status: _parseStatus(json['status'] as String),
      dataVencimento: DateTime.parse(json['data_vencimento'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cliente_id': clienteId,
      'descricao': descricao,
      'quantidade': quantidade,
      'valor_total': valorTotal,
      'saldo_devedor': saldoDevedor,
      'tipo_pagamento': tipoPagamento == TipoPagamento.aVista ? 'a_vista' : 'fiado',
      'status': status.name,
      'data_vencimento': dataVencimento.toIso8601String().substring(0, 10),
    };
  }

  static StatusVenda _parseStatus(String statusStr) {
    switch (statusStr) {
      case 'paga':
        return StatusVenda.paga;
      case 'parcial':
        return StatusVenda.parcial;
      case 'aberta':
      default:
        return StatusVenda.aberta;
    }
  }

  Venda copyWith({
    String? id,
    String? clienteId,
    String? descricao,
    int? quantidade,
    double? valorTotal,
    double? saldoDevedor,
    TipoPagamento? tipoPagamento,
    StatusVenda? status,
    DateTime? dataVencimento,
    DateTime? createdAt,
  }) {
    return Venda(
      id: id ?? this.id,
      clienteId: clienteId ?? this.clienteId,
      descricao: descricao ?? this.descricao,
      quantidade: quantidade ?? this.quantidade,
      valorTotal: valorTotal ?? this.valorTotal,
      saldoDevedor: saldoDevedor ?? this.saldoDevedor,
      tipoPagamento: tipoPagamento ?? this.tipoPagamento,
      status: status ?? this.status,
      dataVencimento: dataVencimento ?? this.dataVencimento,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
```

### Pagamento Model (`lib/src/features/pagamentos/domain/pagamento.dart`)

```dart
class Pagamento {
  final String id;
  final String clienteId;
  final double valorTotal;
  final DateTime dataPagamento;

  Pagamento({
    required this.id,
    required this.clienteId,
    required this.valorTotal,
    required this.dataPagamento,
  });

  factory Pagamento.fromJson(Map<String, dynamic> json) {
    return Pagamento(
      id: json['id'] as String,
      clienteId: json['cliente_id'] as String,
      valorTotal: (json['valor_total'] as num).toDouble(),
      dataPagamento: DateTime.parse(json['data_pagamento'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cliente_id': clienteId,
      'valor_total': valorTotal,
    };
  }
}
```

---

## 5. Implementação da Lógica de Cascata em Dart

Caso o app venha a suportar um **modo offline** ou o processamento precise ser simulado em tela antes da confirmação, aqui está o algoritmo puramente em Dart.

```dart
class ResultadoAmortizacaoLocal {
  final List<Venda> vendasAtualizadas;
  final List<Map<String, dynamic>> historicoAmortizacoes;
  final double saldoCreditoRestante;

  ResultadoAmortizacaoLocal({
    required this.vendasAtualizadas,
    required this.historicoAmortizacoes,
    required this.saldoCreditoRestante,
  });
}

/// Aplica o pagamento de forma cronológica às vendas com saldo devedor pendente.
ResultadoAmortizacaoLocal processarAmortizacaoCascata({
  required List<Venda> vendasAtivas,
  required double valorPagamento,
}) {
  // 1. Garantir que as vendas estejam ordenadas cronologicamente (FIFO)
  final List<Venda> vendasOrdenadas = List.from(vendasAtivas)
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  double saldoRestante = valorPagamento;
  final List<Venda> vendasAtualizadas = [];
  final List<Map<String, dynamic>> historico = [];

  for (var venda in vendasOrdenadas) {
    if (venda.saldoDevedor <= 0) continue;
    if (saldoRestante <= 0) break;

    double valorAmortizado = 0.0;

    if (saldoRestante >= venda.saldoDevedor) {
      valorAmortizado = venda.saldoDevedor;
      saldoRestante -= valorAmortizado;
      
      vendasAtualizadas.add(venda.copyWith(
        saldoDevedor: 0.0,
        status: StatusVenda.paga,
      ));
    } else {
      valorAmortizado = saldoRestante;
      saldoRestante = 0.0;

      vendasAtualizadas.add(venda.copyWith(
        saldoDevedor: venda.saldoDevedor - valorAmortizado,
        status: StatusVenda.parcial,
      ));
    }

    historico.add({
      'venda_id': venda.id,
      'descricao_venda': venda.descricao,
      'valor_amortizado': valorAmortizado,
      'saldo_anterior': venda.saldoDevedor,
      'saldo_atual': venda.saldoDevedor - valorAmortizado,
    });
  }

  // Qualquer venda que não foi afetada mantém seu estado original
  final Set<String> idsAtualizados = vendasAtualizadas.map((v) => v.id).toSet();
  for (var venda in vendasAtivas) {
    if (!idsAtualizados.contains(venda.id)) {
      vendasAtualizadas.add(venda);
    }
  }

  return ResultadoAmortizacaoLocal(
    vendasAtualizadas: vendasAtualizadas,
    historicoAmortizacoes: historico,
    saldoCreditoRestante: saldoRestante,
  );
}
```

---

## 6. Provedores e Repositórios (Flutter/Riverpod)

Exemplo de como estruturar os Providers de acesso ao Supabase e de controle de estado.

### Provedor do Supabase Client (`lib/src/core/providers/supabase_provider.dart`)
```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});
```

### Exemplo do PagamentoRepository chamando a RPC (`lib/src/features/pagamentos/data/pagamento_repository.dart`)
```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/providers/supabase_provider.dart';

class PagamentoRepository {
  final SupabaseClient _supabase;

  PagamentoRepository(this._supabase);

  /// Executa o algoritmo de pagamento em cascata de forma atômica no banco de dados.
  Future<Map<String, dynamic>> registrarPagamentoCascata({
    required String clienteId,
    required double valor,
  }) async {
    try {
      final response = await _supabase.rpc(
        'registrar_pagamento_cascata',
        params: {
          'p_cliente_id': clienteId,
          'p_valor_pagamento': valor,
        },
      );
      
      return response as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Erro ao processar pagamento em cascata: $e');
    }
  }
}

final pagamentoRepositoryProvider = Provider<PagamentoRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return PagamentoRepository(supabase);
});
```
