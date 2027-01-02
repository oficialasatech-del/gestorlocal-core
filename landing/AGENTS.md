# AGENTS.md — landing (Página de Vendas Estática)

Landing page única (HTML/CSS/JS puro, sem build) para divulgar o app e vender o plano Premium via Pix + WhatsApp.

---

## Estrutura

```
landing/
├── index.html        # Página inicial (bloco CONFIG no topo com dados reais)
├── privacidade.html  # Política de Privacidade (LGPD)
├── termos.html       # Termos de Uso
├── screenshots/      # Imagens usadas na landing
└── README.md         # Instruções de deploy
```

---

## Bloco CONFIG (index.html, linhas 14-29)

Todos os dados configuráveis ficam num único bloco JavaScript no topo do `index.html`:

```javascript
const CONFIG = {
  whatsapp: "5599999999999",        // DDI 55, somente dígitos
  pixChave: "oficialasatech@gmail.com",
  pixNome: "André Nery da Silva Pinheiro",
  playStore: "#",                    // Atualizar com link da Play Store após publicar
  politicaPrivacidade: "https://fiado.asatechbr.com.br/privacidade.html",
  termosUso: "https://fiado.asatechbr.com.br/termos.html",
  precoMensal: "R$ 19,90",
  precoAnual: "R$ 159",
};
```

**Regras:** sempre editar apenas esse bloco para alterar contatos, preços e URLs. Não mexer no restante do HTML/CSS/JS a menos que seja necessário.

---

## Deploy

### Cloudflare Pages (recomendado — domínio próprio `fiado.asatechbr.com.br`)

1. Cloudflare Dashboard → Workers & Pages → Create application → Connect to Git.
2. Selecionar repositório `oficialasatech-del/gestorlocal-core`.
3. Build settings: Framework `None`, Build command vazio, Output directory `landing` (ou raiz se os arquivos forem movidos para lá).
4. Custom domain: adicionar `fiado.asatechbr.com.br`.
5. Deploy automático a cada push na branch conectada.

### Vercel (alternativa)

```bash
cd landing
vercel          # deploy preview
vercel --prod   # deploy produção
```

---

## Integração com o app Flutter

A URL da landing é injetada no app via `--dart-define=SITE_VENDAS=https://fiado.asatechbr.com.br` e lida por `AppConfig.siteVendas`.

A política de privacidade (`privacidade.html`) é a URL obrigatória informada no Play Console.

---

## Regras

- Arquivos estáticos: HTML sem build, CSS inline ou estilo próprio, JS vanilla.
- Imagens em `screenshots/` (PNG otimizados).
- Não commitar dados reais sensíveis no `index.html` se forem segredos (chaves Pix são aceitáveis pois são públicas para recebimento).
- O `.gitignore` já ignora `.env` e outros arquivos de ambiente.
