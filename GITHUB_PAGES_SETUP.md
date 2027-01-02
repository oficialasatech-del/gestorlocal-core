# 📄 Configuração do GitHub Pages — Caderninho Digital

O site não está no no ar (retorna 404). Este guia te leva do zero até o `https://oficialasatech-del.github.io/gestorlocal-core/` publicado.

## O que já está pronto localmente

A pasta `gh-pages-staging/` contém tudo que precisa subir para o GitHub Pages:

| Arquivo | Destino na branch `gh-pages` |
|---------|------------------------------|
| `index.html` | Página inicial (WhatsApp, Pix, preços, links legais) |
| `privacidade.html` | Política de Privacidade (LGPD) |
| `termos.html` | Termos de Uso |
| `.nojekyll` | Evita que o GitHub tente processar com Jekyll |
| `screenshots/*.png` | Imagens da landing |

O `index.html` já tem as URLs corrigidas para apontar para:
- `https://oficialasatech-del.github.io/gestorlocal-core/privacidade.html`
- `https://oficialasatech-del.github.io/gestorlocal-core/termos.html`

---

## Passo a passo (faça no seu computador)

### 1. Entre na pasta do projeto
```powershell
cd C:\Users\Andre\Documents\claude_projetos\credito_local
```

### 2. Crie a branch `gh-pages` a partir do conteúdo do staging
```powershell
# Cria e troca para a branch gh-pages (sem histórico)
git checkout --orphan gh-pages

# Remove tudo da branch (vamos subir apenas a landing)
git rm -rf .

# Copia os arquivos do staging para a raiz
cp -r gh-pages-staging/* .

# (ou no Windows PowerShell)
Copy-Item gh-pages-staging\* -Destination . -Recurse -Force
```

### 3. Commit e push
```powershell
git add .
git commit -m "chore: publish landing page via GitHub Pages"
git push origin gh-pages
```

> ⚠️ Se o Git pedir usuário/senha, use seu **Personal Access Token (PAT)** do GitHub como senha. O usuário é seu usuário do GitHub (`oficialasatech-del`).

### 4. Ative o GitHub Pages no repositório
1. Acesse: https://github.com/oficialasatech-del/gestorlocal-core/settings/pages
2. Em **Build and deployment** > **Source**, selecione:
   - **Deploy from a branch**
   - **Branch:** `gh-pages` / pasta `/(root)`
3. Clique em **Save**.
4. Aguarde 1–2 minutos. O site ficará disponível em:
   > https://oficialasatech-del.github.io/gestorlocal-core/

### 5. Volte para a branch `main`
```powershell
git checkout main
```

---

## Depois do site estar no ar

Com a URL da landing confirmada, atualize o build do app injetando `SITE_VENDAS`:

```bash
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://tormhalnwuzvlxyripye.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=SUA_ANON_KEY \
  --dart-define=SITE_VENDAS=https://oficialasatech-del.github.io/gestorlocal-core/ \
  --dart-define=WHATSAPP_VENDAS=55SEUNUMERO
```

---

## Voltar ao estado anterior (se quiser desfazer)

A branch `main` não foi alterada. O único arquivo modificado na `main` é o `landing/index.html` (URLs corrigidas). Você pode commitá-lo quando quiser:

```powershell
git add landing/index.html
git commit -m "fix: corrige URLs de privacidade/termos para gestorlocal-core"
git push origin main
```

---

## ⚠️ Sobre o tablet via USB (scrcpy / APK)

Eu **não consigo acessar o tablet conectado via USB** na sua máquina através deste ambiente OpenCode (o shell roda no servidor, não no seu desktop com o dispositivo USB). 

Para instalar o APK no tablet você precisa fazer localmente:

```powershell
# 1. Verifique se o tablet é reconhecido
adb devices

# 2. Instale o APK de release (caminho ajustado para onde você gerou)
adb install -r build\app\outputs\bundle\release\app-release.aab

# Ou, se preferir APK em vez de AAB:
flutter build apk --release
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

O `scrcpy.exe` que você mencionou é para espelhar a tela do tablet no seu PC — você pode rodá-lo localmente para acompanhar a instalação e os testes.

---

Próximos passos depois do GitHub Pages no ar:
- Gerar o AAB final com `SITE_VENDAS` injetado
- Submeter na Play Console (descrição, screenshots, data safety já estão prontos)
