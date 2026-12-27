# SoundMenu: visão do projeto

_Atualizado em 24/12/2026. Baseado na leitura do código e em um teste de captura com sandbox._

## O que é

App de barra de menus para macOS que controla o volume de cada app separadamente, algo que o sistema não oferece. Dá para baixar a música sem baixar a chamada, silenciar só o navegador e trocar a saída de áudio, tudo no mesmo menu.

**Objetivo:** publicar na Mac App Store.

## Como funciona

1. O app lista os apps abertos e descobre quais processos de áudio pertencem a cada um.
2. Um app em 100% toca direto, sem interferência.
3. Abaixo de 100% ou no mudo, o SoundMenu cria um *process tap*: captura o som do app, silencia o original e o toca de novo na saída atual com o volume escolhido.
4. Os volumes ficam salvos em `UserDefaults`, por bundle ID.

A captura exige a permissão "Gravação de Áudio do Sistema". O código não grava nem envia áudio.

## Arquitetura (AppKit, MVC)

| Arquivo | Responsabilidade |
|---|---|
| `Controller/AppDelegate` | Inicia o app e pede a permissão |
| `Controller/StatusMenuController` | Ícone, menu e ações |
| `View/AppVolumeRowView` | Linha de um app (grande ou compacta), com os estados normal, mudo, sem permissão e falha |
| `View/VolumeSliderCell` | Barra do slider na cor da marca |
| `View/PermissionNoticeView` | Aviso de permissão negada |
| `Controller/WelcomeWindowController`, `View/WelcomeView` | Janela da primeira abertura |
| `View/EmptyAppsView` | Mensagem de nenhum app aberto |
| `Model/AppVolumeModel` | Estado central: apps, volumes, saída e taps |
| `Model/ProcessTap` | Captura e reprodução com ganho |
| `Model/AudioProcess` | Processos conhecidos pelo Core Audio |
| `Model/OutputDevice` | Dispositivos de saída |
| `Model/AudioPermission` | Consulta e pedido da permissão |
| `Model/CoreAudioHelpers` | Leitura e escrita de propriedades do Core Audio |

## Estado atual

**Pronto no código**
- Volume e mudo por app, com persistência, e "Restaurar todos para 100%"
- Indicador de quem está tocando
- Troca da saída de áudio
- Aviso no menu quando a permissão é negada

**Em andamento, sem commit**
- Ícones do app e da barra de menus
- Diagnóstico temporário do problema de app mudo (trechos marcados `DIAGNÓSTICO TEMPORÁRIO` e logs `[diag]`)

## Problemas conhecidos

### App fica mudo ao mudar o volume (causa não confirmada)

Não sabemos em quais apps ou saídas acontece. Quando ocorrer, anote o app, a saída e a linha `[diag]` do Console:

| O que o log mostra | Hipótese |
|---|---|
| `callbacks=0` | O dispositivo de áudio interno não está rodando |
| `processPlaying=[1]` e `inputPeak=0.0` | A captura vem vazia; verificar primeiro a permissão. Há relatos de que o macOS não devolve erro quando ela é negada [1] |
| `inputPeak` acima de 0, mas sem som | Canal errado: `render` lê a partir do canal 0, que pode ser o microfone em saídas como headsets USB |

### Outros, vistos no código e não reproduzidos
- Com duas instâncias do mesmo app, só a primeira é controlada.

## Mac App Store

**Tecnicamente viável até aqui.** Já há apps de volume por app na loja, e o VolumeHub declara usar a mesma API de Audio Tap [2]. Não encontrei confirmação oficial da Apple sobre taps no sandbox, mas o teste local funcionou.

### Teste de sandbox (24/12/2026, branch `teste/app-sandbox`)

| Item | Resultado |
|---|---|
| Captura de um tom gerado por outro app, a 50% | Funcionou: pico capturado igual ao gerado (0,01) |
| Listar saídas e chamar a troca de saída | Aceito; a chamada regravou a saída atual, sem mudar de dispositivo |
| Salvar preferências (`UserDefaults`) | Funcionou |
| Entitlements | Só `com.apple.security.app-sandbox`, além do de depuração dos builds de desenvolvimento |
| Processos auxiliares sem a função privada | O prefixo do bundle ID resolveu 6 de 8; faltaram 2 `com.apple.WebKit.GPU` |

Não testado: conferir de ouvido o volume resultante, trocar para outro dispositivo, pedir a permissão sem o framework TCC e enviar um build à Apple.

### Bloqueios no código
- [x] **Ativar o App Sandbox**, exigido pela loja [3]. Feito na branch `teste/app-sandbox`, ainda sem commit.
- [x] **Remover o framework privado TCC.** O app toca um sinal mínimo, já silenciado, e tenta capturá-lo: se volta, há permissão; se vem silêncio, não há. Falta testar o pedido inicial e a recusa com uma pessoa respondendo.
- [x] **Remover `responsibility_get_pid_responsible_for_pid`.** O dono vem do caminho do executável, do bundle ID ou, no WebKit, do nome público do processo ("Safari Graphics and Media"). Acertou 10 de 10 no teste. Esse nome não é documentado pela Apple e pode mudar.

### Preparação para o envio
- [x] Conta paga no Apple Developer Program
- [x] Bundle ID definitivo: `br.com.SoundMenu` (registrado na conta Apple; não pode mudar depois da publicação)
- [x] Nome "SoundMenu" reservado no App Store Connect (app 6852622082, só macOS)
- [x] Preço de US$ 0,99, 174 países ou regiões (sem a China continental), classificação 4+ e "dados não coletados"
- [ ] Assinar o Acordo de apps pagos e informar banco e impostos
- [ ] Declarar a situação de comerciante na União Europeia
- [ ] Contato para a revisão (nome, telefone e e-mail)
- [x] Categoria (Utilitários), copyright e declaração de criptografia
- [ ] Política de privacidade: publicada; o link usa a branch `teste/app-sandbox` e deve passar para `main` depois do merge
- [x] Descrição, capturas de tela e página de suporte, em `docs/loja/`
- [x] Nota ao revisor, em `docs/loja/ficha-da-loja.md`
- [ ] Avaliar reduzir o macOS mínimo de 27.0 para 15, para alcançar mais gente (requer teste)

## Design (Figma)

Pranchas na página "SoundMenu" do arquivo do Figma. Situação:

- [x] **Menu principal:** linha de app nos estados normal, tocando, mudo e erro; claro e escuro
- [ ] **Saída de áudio:** item e lista de dispositivos
- [x] **Estados especiais:** nenhum app aberto, permissão negada, falha de captura
- [x] **Primeira abertura:** explicar a permissão antes do pedido do sistema
- [ ] **Ajustes:** abrir no login, sobre, privacidade (se entrarem no escopo)
- [x] **App Store:** capturas em `docs/loja/capturas/` (2880x1800)
- [x] **Ícones:** Onda S dupla, já aplicada no Xcode

## Próximos passos

1. ~~Provar a viabilidade do sandbox.~~ Feito.
2. ~~Substituir as APIs privadas.~~ Feito.
3. **Resolver o app mudo** e remover o diagnóstico temporário.
4. ~~Tratar permissão e erros na interface.~~ Feito e testado em uso real.
5. ~~Aplicar o design do Figma ao menu.~~ Feito e testado em uso real.
6. **Testes, README e envio à loja.**

**Ideias para depois:** abrir no login, atalhos de teclado, volume acima de 100%, saída diferente por app, tradução para inglês.

## Fontes

1. [Apple Developer Forums: detecção de permissão negada em taps](https://developer.apple.com/forums/thread/863750) (relato de desenvolvedor)
2. [VolumeHub na App Store](https://apps.apple.com/us/app/volumehub/id6758415969)
3. [App Review Guidelines, itens 2.4.5 e 2.5.1](https://developer.apple.com/app-store/review/guidelines/)
