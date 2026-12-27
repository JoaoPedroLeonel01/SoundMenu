# Ficha da App Store (português do Brasil)

## Nome
SoundMenu

## Subtítulo
Volume de cada app no Mac

## Texto promocional
Baixe a música sem baixar a chamada. O SoundMenu dá a cada app do seu Mac o seu próprio volume, direto na barra de menus.

## Palavras-chave
mixer,áudio,som,mudo,silenciar,barra de menus,saída,fone,música,chamada,controle

## Descrição
O Mac tem um volume só. O SoundMenu dá um para cada app.

Clique no S da barra de menus e ajuste: a música mais baixa, a chamada no máximo, o navegador no mudo.

O QUE DÁ PARA FAZER
• Ajustar o volume de cada app separadamente
• Silenciar um app sem mexer nos outros
• Ver primeiro quem está tocando
• Trocar a saída de áudio, como fones ou alto-falantes
• Voltar tudo para 100% com um clique

Os volumes ficam salvos: ao reabrir um app, ele volta do jeito que você deixou.

SEU ÁUDIO NÃO SAI DO MAC
O macOS pede a permissão de gravação de áudio do sistema porque o SoundMenu precisa receber o som de um app para mudar o volume dele. O ajuste é feito na hora. Nada é gravado nem enviado, e o app não se conecta à internet.

SÓ PARA MAC
O SoundMenu funciona apenas no Mac, com macOS 27 ou posterior. Não há versão para iPhone ou iPad.

## Preço
US$ 0,99, compra única.

## Categoria
Utilitários

## Privacidade no App Store Connect
"Dados não coletados".

## Endereços
O App Store Connect usa por enquanto os links da branch `teste/app-sandbox`. Não apague essa branch antes de trocá-los por estes, que funcionam depois do merge na `main`:
- Política de privacidade: https://github.com/JoaoPedroLeonel01/SoundMenu/blob/main/docs/loja/politica-de-privacidade.md
- Suporte: https://github.com/JoaoPedroLeonel01/SoundMenu/blob/main/docs/loja/suporte.md

## Nota ao revisor
SoundMenu is a menu bar app (no Dock icon) that sets a separate volume for each running app. No account is needed.

Why it asks for system audio recording: macOS has no per-app volume control. SoundMenu uses Core Audio process taps to receive an app's audio, apply a gain, and play it on the current output device. Audio is processed in memory in real time. It is never stored or transmitted, and the app makes no network connections.

How to test:
1. Open SoundMenu, click "Continuar" and allow system audio recording.
2. Play audio in any app.
3. Click the S icon in the menu bar and drag that app's slider. The volume of that app changes; other apps are not affected.
