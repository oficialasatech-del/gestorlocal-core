# AGENTS.md — lib/src/core (Infraestrutura Compartilhada)

Pasta com recursos transversais usados por todas as features do app.

---

## Estrutura

```
core/
├── config/           # Valores de produto/monetização (injetáveis via --dart-define)
├── exceptions/       # Classes de erro customizadas do app
├── formatters/       # Formatação de moeda, decimal, WhatsApp
├── plano/            # Controle gratuito vs Premium (limite de clientes)
├── providers/        # Provedores globais de infraestrutura (Supabase, conectividade)
└── utils/            # Utilitários diversos (WhatsApp, etc.)
```

---

## core/config/ — app_config.dart

Classe `AppConfig` com constantes lidas via `String.fromEnvironment` (permitindo sobrescrita em build de release):

```dart
class AppConfig {
  static const String whatsappVendas = String.fromEnvironment(
    'WHATSAPP_VENDAS',
    defaultValue: '5599999999999',
  );
  static const String siteVendas = String.fromEnvironment(
    'SITE_VENDAS',
    defaultValue: 'https://fiado.asatechbr.com.br',
  );
  static const int limiteClientesGratis = 10;
  static const String precoMensal = 'R\$ 19,90/mês';
  static const String precoAnual = 'R\$ 159/ano';
}
```

**Convenção:** nunca hardcodear valores que mudam entre ambientes (URL de venda, WhatsApp, preços). Usar `String.fromEnvironment` com `defaultValue` para debug e `--dart-define` para release.

---

## core/providers/

- `supabase_provider.dart` — expõe `SupabaseClient` via `Provider<SupabaseClient>`.
- `connectivity_provider.dart` — expõe `isOfflineProvider` (boolean) para o banner de "Sem conexão".

---

## core/exceptions/

`AppException` e subclasses personalizadas. Usar `use_super_parameters` (parâmetros super) ao criar novas exceções.

---

## core/plano/

Controle do plano gratuito vs Premium:
- `plano_provider.dart` — provedor de plano do comerciante.
- `upgrade_dialog.dart` — tela de upgrade quando atinge o limite de clientes grátis (10 ativos).

---

## Regras de código nesta pasta

- Comentários e mensagens em **Português do Brasil**.
- Arquivos em `snake_case`, uma classe por arquivo.
- Não importar pacotes de `features/` aqui (dependência inverteda: features dependem de core, não o contrário).
- Avisos de lint conhecidos (`withOpacity` deprecated, `print`) são aceitáveis e não bloqueiam o build.
