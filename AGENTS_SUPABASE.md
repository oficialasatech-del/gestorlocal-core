# AGENTS_SUPABASE.md — Banco de Dados (Supabase / PostgreSQL)

Documentação técnica do schema, stored procedures e segurança do banco do Caderninho Digital.

---

## Scripts SQL na raiz

| Arquivo | Propósito |
|---------|-----------|
| `supabase_setup.sql` | Schema base: tabelas, índices, RLS, políticas |
| `supabase_stored_procedure.sql` | Stored procedure `registrar_pagamento_cascata` (versão inicial) |
| `supabase_tests.sql` | Verificações pós-deploy (tabelas, procedures, RLS, índices) |
| `migracao_campos_adicionais.sql` | Colunas adicionais (data_processamento, juros, parcelas, saldo_credito) |
| `migracao_credito_cliente.sql` | Saldo positivo de cliente + `usar_credito_na_venda` + modificação da cascata |
| `migracao_modulo_emprestimo.sql` | Tabelas e procedures de empréstimos com juros rotativos |
| `migracao_criar_loja.sql` | Tabela de lojas |
| `migracao_crud_clientes.sql` | CRUD de clientes |
| `correcao_rpc_*.sql` | Correções incrementais da stored procedure de pagamento |
| `atualizacao_*.sql` | Atualizações de dados (juros, saldo devedor) |
| `diagnostico_rpc.sql` | Diagnóstico da RPC |
| `supabase_producao_final.sql` | **Script consolidado definitivo para produção** (tudo em um arquivo, ordem correta) |

---

## Tabelas principais

### `clientes`
- `id` (UUID PK), `user_id` (UUID → auth.users), `nome`, `telefone`, `telefone_secundario`, `email`, `endereco`, `saldo_credito` (NUMERIC, default 0), `status` ('ativo'/'arquivado'), `deleted_at`, `updated_at`, `created_at`.

### `vendas`
- `id`, `cliente_id`, `descricao`, `quantidade`, `valor_total`, `saldo_devedor`, `tipo_pagamento` ('a_vista'/'fiado'), `status` ('aberta'/'parcial'/'paga'), `data_vencimento`, `percentual_juros`, `credito_utilizado`, `numero_parcela`, `total_parcelas`, `venda_parcelada_id`, `created_at`.

### `pagamentos`
- `id`, `cliente_id`, `valor_total`, `data_pagamento`, `data_processamento`, `valor_amortizado`, `valor_troco_credito`, `created_at`.

### `amortizacoes`
- `id`, `pagamento_id`, `venda_id`, `valor_amortizado`, `valor_juros`, `data_processamento`, `created_at`.

### `lojas`
- `id`, `user_id`, `nome`, `telefone`, `endereco`, `created_at`, `updated_at`.

### `emprestimos` (módulo isolado)
- `id`, `cliente_id`, `descricao`, `valor_principal_original`, `valor_principal_atual`, `percentual_juros`, `juros_ciclo_atual`, `data_vencimento`, `ciclo_atual`, `status` ('aberto'/'quitado'), `created_at`, `updated_at`.

### `emprestimo_movimentos`
- Histórico de lançamentos, quitações, pagamentos de juros e abatimentos de empréstimos.

---

## Segurança (RLS)

- **Row Level Security habilitado** em todas as tabelas.
- Políticas filtram por `auth.uid() = user_id` (para clientes e lojas) ou por vínculo através do `cliente_id` (vendas, pagamentos, amortizações, empréstimos, movimentos).
- Cada comerciante vê apenas seus próprios dados.

---

## Stored Procedures (SECURITY DEFINER)

### `registrar_pagamento_cascata(p_cliente_id, p_valor_pagamento, p_valor_credito)`
- Registra pagamento em dinheiro e aplica amortização em cascata FIFO nas vendas em aberto do cliente.
- Suporta uso de `saldo_credito` do cliente.
- Retorna JSONB com `pagamento_id`, `valor_pago`, `credito_utilizado`, `credito_gerado`, `novo_saldo_credito`, `amortizacoes`, etc.
- Chamada do Dart: `_supabase.rpc('registrar_pagamento_cascata', params: {...})`.

### `usar_credito_na_venda(p_cliente_id, p_valor_venda, p_usar_credito)`
- Calcula quanto do crédito positivo pode ser usado em uma nova venda.
- Atualiza o `saldo_credito` do cliente.
- Retorna JSONB com `credito_utilizado`, `saldo_devedor_final`, `status_venda`, `novo_saldo_credito`.

### `registrar_emprestimo(...)` / `receber_emprestimo(...)`
- Módulo de empréstimos com juros rotativos (ciclo 30 dias).
- `registrar_emprestimo`: cria empréstimo e primeiro movimento.
- `receber_emprestimo`: aceita 'total', 'juros' ou 'juros_abatimento'.

---

## Como aplicar em produção

```sql
-- No SQL Editor do Supabase, executar o script completo:
-- supabase_producao_final.sql
```

Depois verificar com `supabase_tests.sql`.

---

## Regras

- Nunca expor o `service_role` key no app; usar apenas `anon key` com RLS.
- Lógica transacional (cascata de pagamentos) deve ficar no banco via RPC, não no Flutter.
- Stored procedures usam `FOR UPDATE` para evitar race conditions.
- Todos os scripts usam `CREATE OR REPLACE` / `DROP FUNCTION IF EXISTS` / `ADD COLUMN IF NOT EXISTS` para ser idempotente.
