# Modo reunião liga só com a tela compartilhada, lida pelo SkyLight

**Data:** 2026-12-04
**Status:** accepted

Substitui [Modo reunião detecta chamada e tela compartilhada por câmera, microfone por processo e o indicador do Window Server](2026-12-04-sinais-do-modo-reuniao.md).

## Contexto
A primeira versão (PR #52) ligava o modo reunião com câmera, microfone ou o indicador de privacidade. Depois da prova, o operador decidiu (04/12/2026): "o modo reunião só ativa se compartilhar a tela … só a camera estando ativa não precisa esconder nada", e esclareceu: "o problema é quando compartilha a tela inteira e não a aba do chrome". Ninguém vê a ilha numa chamada só com câmera. O indicador `StatusIndicator` do Window Server não serve para separar os casos: medimos com um app sem permissões que FaceTime só com câmera, QuickTime só com microfone e `screencapture -v` acendem as mesmas 4 janelas `StatusIndicator` e o mesmo item do Control Center. A função privada `SLSIsScreenWatcherPresent` (SkyLight), lida sem permissão, separa: `false` sem nada e só com câmera; `true` só com tela e com câmera + tela (cerca de 1 s de atraso); custo de cerca de 0,001 ms. Mas ele **não separa tela inteira de janela**: uma captura ScreenCaptureKit de uma janela só (`SCContentFilter(desktopIndependentWindow:)`) também o acende (medido 04/12/2026, 23:06 SP). Procuramos outra fonte sem permissão que separe: as notificações globais do SkyLight (`SLSRegisterNotifyProc`, tipos 0–2999) disparam 1502 ao começar e 1503/1507 ao parar nos dois casos, e as demais são ruído de janelas comuns; as notificações por conexão não disparam; o indicador e a lista de janelas ficam idênticos. A API que listaria as janelas capturadas (`SLSScreenWatcherNotificationItemCopyWindowIDs`) não tem um caminho de registro conhecido.

## Decisão
O modo reunião automático entra só quando `SLSIsScreenWatcherPresent()` devolve verdadeiro, lido a cada 2 s, e sai 10 s depois. O símbolo é resolvido uma vez por `dlopen`/`dlsym`; se faltar, o modo automático fica desligado (só o botão manual liga) e o ajuste mostra "indisponível nesta versão do macOS". Não há reserva pelo indicador `StatusIndicator`: ele acende com a câmera e traria de volta o que o operador recusou. Câmera e microfone saem do gatilho e do código. O modo manual de 1 h e o ajuste `reuniaoAutomatica` (agora "Discreta ao compartilhar a tela") ficam.

## Alternativas consideradas
### Indicador `StatusIndicator` sozinho
- **Prós:** nome de janela visível sem permissão, sem API privada.
- **Contras:** acende igual com câmera ou microfone (medido).
- **Por que não:** ligaria o modo numa chamada só com câmera, justo o que o operador não quer. Nem como reserva.
### ScreenCaptureKit (`SCShareableContent`)
- **Prós:** API pública.
- **Contras:** pede a permissão de Gravação de Tela e não diz se *outro* app está capturando.
- **Por que não:** permissão nova e não responde à pergunta.
### Manter câmera e microfone como gatilho
- **Prós:** já mergeado e provado.
- **Contras:** esconde os avisos em chamada sem tela compartilhada, quando ninguém vê a ilha.
- **Por que não:** decisão do operador.

## Consequências
- **Melhora:** chamada com câmera não muda nada na ilha; o modo liga em qualquer app que compartilhe ou grave a tela, sem permissão nova; leitura mais barata (uma chamada em vez de CMIO + CoreAudio + lista de janelas).
- **Piora:** compartilhar uma janela só (não a tela inteira) também liga o modo, sem necessidade: a ilha não aparece nessa captura. O erro é para o lado discreto (esconde, não vaza). Gravar a tela (print com vídeo) também liga.
- **Riscos:** API privada. A Apple pode tirar, renomear ou mudar o sentido de `SLSIsScreenWatcherPresent` em qualquer versão do macOS, sem aviso; app com API privada não passa na revisão da Mac App Store (o Inari não é distribuído por ela). Mitigação: o símbolo é procurado em tempo de execução, nunca ligado no build; se sumir, o modo automático desliga e o ajuste avisa, sem travar o app; um teste (`LeitorDeReuniaoTests.lerNaoTrava`) falha se o símbolo faltar na máquina que roda a suíte; o botão manual segue valendo. Compartilhar só uma aba pelo Chrome não foi medido: a captura de aba é feita dentro do navegador e pode não acionar o SkyLight; o botão manual cobre esse caso.
