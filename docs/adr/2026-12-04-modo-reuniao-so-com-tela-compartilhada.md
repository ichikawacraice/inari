# Modo reunião liga só com a tela compartilhada, lida pelo SkyLight

**Data:** 2026-12-04
**Status:** accepted

Substitui [Modo reunião detecta chamada e tela compartilhada por câmera, microfone por processo e o indicador do Window Server](2026-12-04-sinais-do-modo-reuniao.md).

## Contexto
A primeira versão (PR #52) ligava o modo reunião com câmera, microfone ou o indicador de privacidade. Depois da prova, o operador decidiu (04/12/2026): "o modo reunião só ativa se compartilhar a tela … só a camera estando ativa não precisa esconder nada". Ninguém vê a ilha numa chamada só com câmera. O indicador `StatusIndicator` do Window Server não serve para separar os casos: medimos com um app sem permissões que FaceTime só com câmera, QuickTime só com microfone e `screencapture -v` acendem as mesmas 4 janelas `StatusIndicator` e o mesmo item do Control Center. A função privada `SLSIsScreenWatcherPresent` (SkyLight), lida sem permissão, separa: `false` sem nada e só com câmera; `true` só com tela e com câmera + tela (cerca de 1 s de atraso); custo de cerca de 0,001 ms.

## Decisão
O modo reunião automático entra só quando `SLSIsScreenWatcherPresent()` devolve verdadeiro, lido a cada 2 s, e sai 10 s depois. O símbolo é resolvido uma vez por `dlopen`/`dlsym`; se faltar, a reserva é o indicador `StatusIndicator` (que também acende com câmera). Câmera e microfone saem do gatilho e do código. O modo manual de 1 h e o ajuste `reuniaoAutomatica` (agora "Discreta ao compartilhar a tela") ficam.

## Alternativas consideradas
### Indicador `StatusIndicator` sozinho
- **Prós:** nome de janela visível sem permissão, sem API privada.
- **Contras:** acende igual com câmera ou microfone (medido).
- **Por que não:** ligaria o modo numa chamada só com câmera, justo o que o operador não quer. Fica só de reserva.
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
- **Piora:** depende de uma função privada do SkyLight. Gravar a tela (print com vídeo) também liga o modo.
- **Riscos:** a Apple pode tirar ou mudar `SLSIsScreenWatcherPresent`. Mitigação: sem o símbolo, o leitor cai no indicador (que liga com câmera também, ou seja, erra para o lado discreto) e o botão manual segue valendo. Compartilhar só uma aba pelo Chrome não foi medido: a captura de aba é feita dentro do navegador e pode não acionar o SkyLight; o botão manual cobre esse caso.
