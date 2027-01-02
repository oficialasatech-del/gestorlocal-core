# AGENTS.md — lib/src/features (Arquitetura Feature-First)

Cada funcionalidade de negócio é um módulo isolado sob `features/`, seguindo a separação **data / domain / presentation**.

---

## Estrutura de cada feature

```
feature_xxx/
├── data/          # Repositório: chama Supabase (tabelas ou RPC)
├── domain/        # Modelos de Dart (fromJson/toJson/copyWith)
└── presentation/  # Controllers (Riverpod StateNotifier) + telas/dialogs
```

### Exemplo completo: `pagamentos/`

```
pagamentos/
├── data/
│   └── pagamento_repository.dart       # _supabase.rpc('registrar_pagamento_cascata', ...)
├── domain/
│   ├── pagamento.dart
│   └── amortizacao.dart
└── presentation/
    ├── pagamentos_controller.dart      # StateNotifier<AsyncValue<Map?>>
    └── recuperar_pagamento_dialog.dart # UI do recebimento
```

---

## Padrão de controllers

- Estendem `StateNotifier<AsyncValue<T>>`.
- Estado exposto como `AsyncValue` (`loading` / `data` / `error`).
- Recebem repositórios e `Ref` via construtor.
- Após mutação bem-sucedida, invalidam provedores relacionados:

```dart
_ref.invalidate(vendasDoClienteProvider(clienteId));
_ref.read(clientesControllerProvider.notifier).carregarClientes();
_ref.read(totalVendasVencidasProvider.notifier).recarregar();
```

- Provedor exposto no final do arquivo:

```dart
final pagamentosControllerProvider =
    StateNotifierProvider<PagamentosController, AsyncValue<Map<String, dynamic>?>>((ref) {
  final repository = ref.watch(pagamentoRepositoryProvider);
  return PagamentosController(repository, ref);
});
```

---

## Padrão de modelos (domain/)

- `fromJson(Map<String, dynamic> json)` — mapeia colunas do Supabase (`snake_case`) para campos Dart (`camelCase`).
- `toJson()` — mapeia de volta para envio ao Supabase (não inclui `id` nem `created_at`, gerados pelo banco).
- `copyWith({...})` — imutabilidade, todos os parâmetros opcionais com `?? this.campo`.
- Enums para campos com valores fixos (`TipoPagamento`, `StatusVenda`, etc.).

---

## Padrão de repositórios (data/)

- Recebem `SupabaseClient` via construtor.
- Métodos públicos retornam `Future<...>` e lançam `Exception` com mensagem descritiva em caso de erro.
- Chamadas a Stored Procedures usam `_supabase.rpc('nome_funcao', params: {...})`.
- Provedor exposto via `Provider<XxxRepository>((ref) {...})`.

---

## Features existentes

| Feature | Responsabilidade |
|---------|------------------|
| `auth` | Login, cadastro, reset de senha, exclusão de conta (Supabase Auth) |
| `clientes` | CRUD de clientes, saldo devedor, arquivamento, listagem paginada |
| `vendas` | Lançar venda (fiado/à vista), juros, parcelamento, edição, cancelamento |
| `pagamentos` | Recebimento com cascata FIFO via RPC, uso de crédito |
| `emprestimos` | Empréstimos com juros rotativos (ciclo 30 dias) |
| `loja` | Dados do estabelecimento |
| `dashboard` | Total a receber, clientes, vendas vencidas |
| `relatorios` | Relatório PDF de contas a receber |
| `movimentacoes` | Histórico de lançamentos/movimentações |
| `whatsapp` | Notificação de saldo via WhatsApp |
| `dashboard` (mock) | Tela inicial com atalhos rápidos |

---

## Regras gerais

- Comentários, nomes e mensagens: **Português do Brasil**.
- Nunca colocar lógica de negócio na `presentation/` direto — usar `data/` (repositório) para acesso ao Supabase.
- Não importar telas de uma feature dentro de outra feature sem motivo (acoplamento baixo).
- Telas usam `Navigator.of(context).push(MaterialPageRoute(...))` ou rotas nomeadas definidas em `app.dart`.
- Avisos de lint (`withOpacity`, `print`, imports não usados) são conhecidos e não bloqueiam o build.
