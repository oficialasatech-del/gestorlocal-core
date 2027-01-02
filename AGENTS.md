# AGENTS.md — Caderninho Digital (credito_local)

> App móvel Flutter para controle de caderninho de fiado de microcomerciantes locais.
> Stack: Flutter + Riverpod + Supabase (PostgreSQL) + Firebase Crashlytics.
> Idioma dos comentários e mensagens: **Português do Brasil**.

---

## 1. Visão geral do produto

O **Caderninho Digital** substitui o caderninho de papel do pequeno comércio (mercadinho, padaria, açougue, farmácia popular, salão, etc.).

Funcionalidades principais:
- **Autenticação** de comerciante (Supabase Auth: login, cadastro, reset de senha, exclusão de conta).
- **Clientes**: cadastro, listagem paginada, saldo devedor acumulado, arquivamento/restauração.
- **Vendas**: lançamento de fiado ou à vista, com juros, parcelamento e uso de crédito positivo do cliente.
- **Pagamentos**: recebimento em dinheiro com **amortização em cascata (FIFO)** executada via Stored Procedure no Supabase (atômico, concorrência segura).
- **Empréstimos**: com juros rotativos por ciclo de 30 dias (quitar total, pagar só juros, ou juros + abatimento principal).
- **Dashboard**: total a receber, clientes, vendas vencidas.
- **Relatórios PDF**: extrato de contas a receber.
- **WhatsApp**: notificação de saldo em aberto com um toque.
- **Loja**: dados do estabelecimento exibidos em mensagens e comprovantes.
- **Plano**: gratuito (limite de 10 clientes ativos) e Premium (vendido fora do app via Pix/WhatsApp).

---

## 2. Stack técnica

| Camada | Tecnologia | Versão | Notas |
|--------|-----------|--------|-------|
| UI | Flutter | 3.41.7 | Material 3, tema escuro por padrão |
| Idioma | Dart | 3.11.5 | |
| Gerenciamento de estado | Riverpod | 2.6.1 | `StateNotifierProvider` + `AsyncValue` |
| Banco & Auth | Supabase Flutter | 2.8.3 | PostgreSQL, RLS, Stored Procedures |
| Crashlytics | Firebase Core + Crashlytics | 4.x / 5.x | Apenas Android configurado |
| PDF | pdf + printing | 3.x / 5.x | Relatórios offline |
| Conectividade | connectivity_plus | 6.x | Banner offline no app |
| Variáveis de ambiente | flutter_dotenv | 5.x | `.env` no dev, `--dart-define` no release |
| Ícones | flutter_launcher_icons | 0.14.3 | Android apenas |

---

## 3. Estrutura de pastas (Flutter)

```
lib/
├── main.dart                 # Inicialização: Firebase, Supabase, Crashlytics, dotenv
├── firebase_options.dart     # Firebase (Android configurado)
├── src/
│   ├── app.dart              # MaterialApp, rotas nomeadas, tema escuro premium, AuthGate
│   │
│   ├── core/                 # Infraestrutura compartilhada (ver AGENTS.md em lib/src/core/)
│   │   ├── config/           # app_config.dart (valores via --dart-define)
│   │   ├── exceptions/       # AppException personalizadas
│   │   ├── formatters/       # Moeda, decimal, WhatsApp
│   │   ├── plano/            # Controle gratuito vs premium
│   │   ├── providers/        # supabase_provider, connectivity_provider
│   │   └── utils/            # whatsapp_utils, etc.
│   │
│   └── features/             # Arquitetura feature-first (ver AGENTS.md em lib/src/features/)
│       ├── auth/
│       ├── clientes/
│       ├── dashboard/
│       ├── emprestimos/
│       ├── loja/
│       ├── movimentacoes/
│       ├── pagamentos/
│       ├── relatorios/
│       ├── vendas/
│       └── whatsapp/
```

Cada `feature/` segue o padrão:
```
feature/
├── data/          # Repositório (chamadas Supabase RPC/tabelas)
├── domain/        # Modelos de Dart (fromJson/toJson/copyWith)
└── presentation/  # Controllers (Riverpod StateNotifier) + telas/dialogs
```

---

## 4. Banco de dados (Supabase)

Scripts SQL na raiz do projeto:
- `supabase_setup.sql` — schema base (tabelas, índices, RLS, políticas)
- `supabase_stored_procedure.sql` — `registrar_pagamento_cascata`
- `supabase_tests.sql` — verificações pós-deploy
- `migracao_*.sql` — migrações incrementais (campos adicionais, crédito cliente, empréstimo, loja)
- `correcao_rpc_*.sql` — correções da stored procedure
- `atualizacao_*.sql` — atualizações de dados
- `supabase_producao_final.sql` — **script consolidado definitivo para produção** (tudo em um arquivo, ordem correta)

Pontos críticos:
- **RLS habilitado** em todas as tabelas; políticas filtram por `auth.uid() = user_id` (isolamento por comerciante).
- **Stored procedures** (`SECURITY DEFINER`) executam lógica transacional no banco (cascata de pagamentos, empréstimos, uso de crédito).
- O app chama as RPCs via `_supabase.rpc('nome_funcao', params: {...})`.

---

## 5. Como rodar (desenvolvimento)

Pré-requisitos: Flutter 3.41.7, Android Studio / Xcode, Supabase configurado.

1. Copie `.env.example` para `.env` e preencha:
   ```
   SUPABASE_URL=https://seu-projeto.supabase.co
   SUPABASE_ANON_KEY=sua-anon-key
   ```
2. Rode o script SQL `supabase_producao_final.sql` no SQL Editor do Supabase.
3. Instale dependências:
   ```bash
   flutter pub get
   ```
4. Rode em dev:
   ```bash
   flutter run
   ```

> O `.env` está no `.gitignore` — nunca commite credenciais reais.

---

## 6. Como buildar release (Play Store)

O app é assinado com keystore próprio (não debug key).

1. Keystore já gerado em `android/release-keystore.jks`.
2. Senhas em `android/key.properties` (ignorado pelo git).
3. `build.gradle.kts` lê `key.properties` e assina o `release`.
4. `targetSdk = maxOf(flutter.targetSdkVersion, 34)` (requisito Play Store).
5. Injetar credenciais sensíveis via `--dart-define` (não usar `.env` no release):
   ```bash
   flutter build appbundle --release \
     --dart-define=SUPABASE_URL=https://...supabase.co \
     --dart-define=SUPABASE_ANON_KEY=... \
     --dart-define=SITE_VENDAS=https://fiado.asatechbr.com.br \
     --dart-define=WHATSAPP_VENDAS=55SEUNUMERO
   ```
6. Artefato: `build/app/outputs/bundle/release/app-release.aab`.

---

## 7. Convenções de código

- Comentários, nomes de variáveis e mensagens de erro: **Português do Brasil**.
- Estado: `StateNotifier<AsyncValue<T>>` com `loading` / `data` / `error`.
- Modelos: `fromJson`, `toJson`, `copyWith`, imutáveis.
- Repositórios: recebem `SupabaseClient` via construtor; provedor exposto via `Provider`.
- Controllers: invalidam provedores relacionados após mutação (`_ref.invalidate(...)`).
- Arquivos: `snake_case`, uma classe por arquivo, pasta `data/`/`domain/`/`presentation/`.
- Avisos de lint aceitáveis: `withOpacity` deprecated, `print` em dev, imports não usados (não bloqueiam build).

---

## 8. Play Store & Landing

- **Aplicativo**: `Caderninho Digital`, package `com.creditolocal.credito_local`.
- **Screenshots**: `play_store/screenshots/` (6 PNGs).
- **Feature graphic**: `play_store/feature_graphic.png`.
- **Descrição**: `store_assets/play_store.md`.
- **Data Safety**: `play_store/data_safety_respostas.html` (dados não compartilhados, criptografia em trânsito, exclusão de conta disponível).
- **Landing page**: `landing/` (HTML estático, deploy em Cloudflare Pages com domínio `fiado.asatechbr.com.br`).
- **Política de privacidade**: `landing/privacidade.html`.
- **Termos de uso**: `landing/termos.html`.

---

## 9. Pendentes / próximos passos

- [ ] Configurar Cloudflare Pages para `fiado.asatechbr.com.br` (domínio de venda/suporte).
- [ ] Enviar AAB no Play Console e completar metadados.
- [ ] (Futuro) Configurar Firebase para iOS se publicar na App Store.
- [ ] (Futuro) Adicionar testes de repositório e integração (atualmente só `test/widget_test.dart`).
