# Modo reunião detecta chamada e tela compartilhada por câmera, microfone por processo e o indicador do Window Server

**Data:** 2026-12-04
**Status:** superseded por [Modo reunião liga só com a tela compartilhada, lida pelo SkyLight](2026-12-04-modo-reuniao-so-com-tela-compartilhada.md)

## Contexto
A ilha abre sozinha, toca som e mostra o texto dos avisos (nome de cliente, trecho de código). Num compartilhamento de tela isso vaza e atrapalha a reunião (INA-F49). O Inari não tem, e não deve pedir, permissão de Gravação de Tela, Câmera ou Microfone só para isso. Medimos em 04/12/2026, com um app de teste sem nenhuma dessas permissões (`CGPreflightScreenCaptureAccess() == false`), o que o macOS entrega: câmera via CMIO, microfone por aparelho e por processo via CoreAudio, e a lista de janelas na tela. O detalhe está em `docs/planos/2026-12-04-modo-reuniao.md`, seção "Medição".

## Decisão
O modo reunião entra quando qualquer um destes sinais acende, lidos a cada 2 s, e sai 10 s depois do último:
1. **Câmera:** `kCMIODevicePropertyDeviceIsRunningSomewhere` em qualquer aparelho de vídeo.
2. **Microfone por processo:** algum processo (menos o próprio Inari) com `kAudioProcessPropertyIsRunningInput` na lista `kAudioHardwarePropertyProcessObjectList`.
3. **Indicador de privacidade:** janela do dono `"Window Server"` com nome `"StatusIndicator"` em `CGWindowListCopyWindowInfo`. Ela acende com gravação ou compartilhamento de tela (e também com câmera e microfone), e o nome chega mesmo sem permissão de Gravação de Tela.

Há também o modo manual de 1 h (botão na ilha) e o ajuste `reuniaoAutomatica` para desligar a detecção.

## Medido por app de reunião (04/12/2026, 22:55 SP)
- **Google Meet (Chrome), tela de entrada do meet.new:** câmera `true`, microfone `["com.google.Chrome.helper", ""]` (o áudio sai de um processo auxiliar do Chrome, que conta como qualquer outro), indicador aceso. No build do Inari: a ilha não abriu com um aviso novo, a pílula ficou só com "● 1", aberta à mão mostrou o véu, e ~15 s depois de fechar a aba a ilha abriu uma vez.
- **Gravação de tela sozinha** (`screencapture -v`, sem câmera nem microfone): indicador aceso → modo `.tela`; pílula sem título.
- **Microsoft Teams:** não está instalado nesta máquina (sobrou só o aparelho de áudio virtual "Microsoft Teams Audio", parado). Não medido. Pela mesma via, uma chamada no Teams liga câmera ou microfone e é pega; o aparelho virtual dele não interfere porque o microfone é lido por processo.
- **Compartilhar uma aba ou janela pelo Chrome** sem câmera nem microfone: não medido (Claude in Chrome desconectado na prova). A captura de aba é feita dentro do Chrome e, até onde se sabe, não acende o indicador do sistema; numa chamada do Meet o microfone ou a câmera normalmente seguem ligados e cobrem o caso. Sem nenhum dos dois, o botão manual é o caminho.

## Alternativas consideradas
### Microfone por aparelho (`kAudioDevicePropertyDeviceIsRunningSomewhere`)
- **Prós:** uma leitura por aparelho, API mais antiga.
- **Contras:** o aparelho "roda" se qualquer lado dele roda: um fone Bluetooth com entrada e saída acende só por tocar música.
- **Por que não:** falso positivo comum. A lista por processo diz exatamente quem grava (`com.apple.QuickTimePlayerX` medido; `afplay` tocando não aparece).
### ScreenCaptureKit (`SCShareableContent`, `SCContentSharingPicker`)
- **Prós:** API oficial de captura.
- **Contras:** exige a permissão de Gravação de Tela e não diz se *outro* app está capturando.
- **Por que não:** permissão nova e não responde à pergunta.
### Detectar o app de reunião (Zoom, Teams, Meet no navegador)
- **Prós:** sabe o nome da reunião.
- **Contras:** lista de bundle ids e títulos de janela que envelhece; Meet roda dentro do navegador; títulos de janela pedem Gravação de Tela.
- **Por que não:** câmera, microfone e o indicador já cobrem qualquer app, sem lista.
### `NSWindow.sharingType = .none` na ilha
- **Prós:** a ilha some da captura sem detectar nada.
- **Contras:** há relatos de desenvolvedores de que o ScreenCaptureKit do macOS 15 deixou de respeitar esse ajuste (não medimos); a ilha também sumiria dos prints do próprio operador.
- **Por que não:** proteção incerta no sistema-alvo e atrapalha as provas. Fica como complemento possível, não como base.

## Consequências
- **Melhora:** a ilha fica discreta em qualquer app de chamada sem permissão nova; custo medido < 0,5% de um núcleo (≈ 8 ms por leitura a cada 2 s).
- **Piora:** qualquer uso do microfone conta (ditado do macOS, gravador de reunião), e o indicador também acende numa gravação curta de tela (print com vídeo): a ilha fica discreta nesses momentos. O ajuste desliga.
- **Riscos:** o nome `"StatusIndicator"` não é API documentada e pode mudar numa versão do macOS. Mitigação: câmera e microfone (APIs públicas) seguem valendo sozinhos; o nome é uma constante (`LeitorDeReuniao.nomeDoIndicador`) e o teste do leitor fixa o formato esperado. Compartilhar só a tela, sem câmera nem microfone, depende desse sinal.
