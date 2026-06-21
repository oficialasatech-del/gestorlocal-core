# Landing page — Caderninho Digital

Página única de vendas (HTML estático, sem build) para divulgar o app e vender o plano Premium via Pix + WhatsApp, conforme a estratégia de monetização (sem compra dentro do app).

## Antes de publicar — preencher os dados reais

Tudo fica num único bloco `CONFIG` no topo do `index.html` (procure por `const CONFIG`). Troque os placeholders:

| Campo | O que é | Placeholder atual |
|---|---|---|
| `whatsapp` | WhatsApp de vendas da oficialasatech, só dígitos com DDI 55 | `5599999999999` |
| `pixChave` | Chave Pix da oficialasatech (e-mail, telefone, CNPJ ou aleatória) | `PREENCHER-CHAVE-PIX` |
| `pixNome` | Nome do recebedor exibido | `OficialAsaTech` |
| `playStore` | Link do app na Play Store (quando publicado) | `#` |
| `politicaPrivacidade` / `termosUso` | URLs das páginas legais | `#` |
| `precoMensal` / `precoAnual` | Preços exibidos | `R$ 19,90` / `R$ 159` |

Os botões de WhatsApp, o Pix (com botão "Copiar") e os preços são montados a partir desse bloco — não precisa mexer em mais nada.

## Deploy na Vercel

1. Instale a CLI (uma vez): `npm i -g vercel`
2. Dentro da pasta `landing/`: `vercel` (siga o assistente; para publicar em produção: `vercel --prod`)

Ou, pelo site da Vercel: novo projeto → importar o repositório → **Root Directory = `landing`** → framework "Other" → deploy. Por ser estático, não precisa de build command.

## Depois do deploy

A URL gerada (ex.: `https://caderninhodigital.vercel.app` ou domínio próprio) deve ir para `SITE_VENDAS` no app:

```
flutter build appbundle --dart-define=SITE_VENDAS=https://SUA-URL --dart-define=WHATSAPP_VENDAS=5599999999999
```

(ver `lib/src/core/config/app_config.dart`).
