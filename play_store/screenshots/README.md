# Screenshots da Play Store — Caderninho Digital

6 screenshots prontos (1080×1920, proporção 9:16 de celular), no estilo "mockup emoldurado" com legenda de marketing. Use os arquivos `.png` direto no Play Console.

| Ordem | Arquivo | Legenda |
|---|---|---|
| 1 | `01_dashboard.png` | Tudo que você tem a receber |
| 2 | `02_clientes.png` | Seus clientes organizados |
| 3 | `03_detalhe.png` | Histórico completo do cliente |
| 4 | `04_relatorio_pdf.png` | Relatório em PDF |
| 5 | `05_novo_fiado.png` | Lance um fiado na hora |
| 6 | `06_whatsapp.png` | Cobre pelo WhatsApp |

> O Google Play exige no mínimo 2 e aceita até 8. Estão na ordem recomendada de conversão.

## Como foram gerados / como regenerar

Os `.png` são renderizações dos `.html` (que usam o `frame.css` compartilhado) via Microsoft Edge headless:

```bash
EDGE="/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
WIN="C:/Users/Andre/Documents/claude_projetos/credito_local/play_store/screenshots"
for f in 01_dashboard 02_clientes 03_detalhe 04_relatorio_pdf 05_novo_fiado 06_whatsapp; do
  "$EDGE" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --window-size=1080,1920 --screenshot="$WIN/$f.png" "file:///$WIN/$f.html"
done
```

Para ajustar textos/valores, edite o `.html` correspondente e rode o comando de novo. Dados são fictícios mas realistas (loja "Mercadinho do João").
