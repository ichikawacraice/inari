# "Tocando agora" lido pelo MediaRemote dentro do `/usr/bin/perl`, comandos direto do app

**Data:** 2026-12-04
**Status:** accepted

## Contexto
A ilha deve mostrar a música que toca (Music, Spotify ou navegador), com capa, título, artista e os botões tocar/pausar e próxima, e a raposinha dança enquanto ela toca (INA-F53). O Inari não pede permissão nova para isso. O macOS não tem API pública que diga o que *outro* app está tocando: o "tocando agora" do sistema mora no framework privado MediaRemote, que desde o macOS 15.4 só entrega a leitura a processos da própria Apple.

Medimos em 04/12/2026, 23:10 (SP), no macOS 26.5.2 da máquina do operador, com um tocador de teste (AVPlayer + `MPNowPlayingInfoCenter`) e com uma aba do navegador tocando um `<audio>` com `navigator.mediaSession`. Os programas de medição ficaram fora do repositório; os números estão abaixo.

## Decisão
1. **Leitura:** um processo filho `/usr/bin/perl` carrega, por `DynaLoader`, a nossa `libInariMidia.dylib` (em `Contents/Helpers/`) e chama `inari_midia_rodar`. Dentro do perl, que é binário da Apple, o MediaRemote entrega título, artista, álbum, estado, pid do app e a capa. A dylib lê a cada 1 s e escreve no stdout uma linha JSON por mudança (contrato em `docs/contratos.md`, "Tocando agora"). O filho sai no EOF do stdin, quando o Inari fecha.
2. **Comandos:** `MRMediaRemoteSendCommand` (tocar/pausar = 2, próxima = 4) chamado direto pelo Inari. Enviar comando não exige o entitlement.
3. **Reserva:** se o perl não sobe ou morre 3 vezes seguidas sem nenhuma linha válida, o Inari ouve as notificações distribuídas `com.apple.Music.playerInfo` e `com.spotify.client.PlaybackStateChanged` (sem capa e sem navegador).
4. **Ajuste** `musica` (ligado por padrão, *a confirmar*): desligado, nenhum perl roda e a ilha não mostra nada de música.

## Medido
| Caminho | Resultado |
|---|---|
| `MRMediaRemoteGetNowPlayingInfo` no próprio processo, com o tocador de teste tocando | dicionário vazio, `isPlaying = false`, pid 0 |
| o mesmo dentro de `/usr/bin/perl` | título, artista, duração, taxa, id do conteúdo e pid corretos; 0,29 s de relógio para subir o perl e ler uma vez |
| o mesmo com uma aba do navegador tocando (Chromium do app do Claude) | título e artista da `mediaSession`, pid do app dono da aba |
| `MRMediaRemoteSendCommand` no próprio processo | tocar/pausar e próxima chegaram ao tocador de teste; "próxima" chegou ao `nexttrack` da página |
| **Spotify app** (1.3.12, 23:18 SP, operador tocando) | "Stand by Me" e "Tangerina - Ao Vivo" com título, artista, álbum, duração, taxa, pid do Spotify e capa JPEG 600×600 (~135–143 KB) |
| **Spotify Web** no Chrome, com o app aberto e o navegador escolhido como dispositivo (23:21 SP) | o som saía do `com.google.Chrome.helper` (lista de processos do CoreAudio), e o "tocando agora" vinha do **app** Spotify, que espelha a sessão do Spotify Connect: "What's My Age Again?" com capa. `MRMediaRemoteSendCommand(2)` pausou e retomou (taxa 1 → ausente → 1) |
| Spotify Web sem o app aberto | não medido nesta rodada; a mesma via da aba de teste no navegador (linha acima) cobre: o Chrome publica a `mediaSession` |
| notificações do Music e do Spotify | **não medido**: o Music desta máquina não começou a tocar por comando e o controle de tela do Music é bloqueado por política; a notificação do Spotify não foi registrada nesta rodada. O formato usado é o conhecido das versões atuais (`Name`, `Artist`, `Album`, `Player State`). |

## Alternativas consideradas
### MediaRemote no próprio processo do Inari
- **Prós:** sem processo extra.
- **Contras:** desde o macOS 15.4 a leitura volta vazia sem o entitlement da Apple (medido no 26.5).
- **Por que não:** não funciona.
### AppleScript no Music e no Spotify
- **Prós:** API documentada dos dois apps; dá capa (Music em dado, Spotify em URL).
- **Contras:** pede a permissão de Automação, uma por app; não cobre navegador; a capa do Spotify vem por rede.
- **Por que não:** permissão nova e cobertura menor. O brief aceita permissão só se ela aparecer quando o operador ligar o recurso, e o recurso vem ligado.
### Só as notificações distribuídas
- **Prós:** sem permissão e sem brecha; cada app publica sozinho.
- **Contras:** só Music e Spotify; sem capa; sem navegador; nada no início (só avisa na próxima mudança).
- **Por que não como principal:** fica como reserva.
### JavaScript na aba pelo AppleScript do Chrome
- **Prós:** lê e controla o Spotify Web direto na página.
- **Contras:** pede Automação do Chrome e a opção "Permitir JavaScript de Eventos Apple" ligada pelo operador; depende do HTML do open.spotify.com, que muda sem aviso.
- **Por que não:** permissão nova e frágil; o "tocando agora" já cobre a web (medido acima).
### Teclas de mídia (evento de sistema)
- **Prós:** chegam ao app que toca.
- **Contras:** postar evento de teclado pede Acessibilidade; não lê nada.
- **Por que não:** o `MRMediaRemoteSendCommand` faz o mesmo sem permissão.
### Volume do player
- **Por que fica de fora:** o volume do Spotify só sai por AppleScript (Automação) e não existe para a aba do navegador; o volume do sistema não é o que se pede.
### Pacote pronto `mediaremote-adapter` (mesma técnica)
- **Prós:** mantido por terceiros.
- **Contras:** dependência externa num projeto sem dependências; traz mais do que usamos.
- **Por que não:** a parte que importa cabe em ~150 linhas nossas.

## Consequências
- **Melhora:** a ilha mostra o que toca em qualquer app que publica no "tocando agora" do sistema, navegador incluso, com capa, sem permissão nova.
- **Piora:** um processo `perl` a mais enquanto o ajuste está ligado (uma leitura por segundo); um alvo C/ObjC no pacote e um arquivo a mais para assinar em `montar-app.sh`.
- **Riscos:** a leitura depende de o MediaRemote confiar no `/usr/bin/perl`. Uma versão do macOS pode fechar isso (ou tirar o perl do sistema). Mitigação: a reserva pelas notificações mantém Music e Spotify, sem capa; os comandos não dependem disso. Se a Apple fechar a brecha, a troca é só de leitor, porque o contrato da linha JSON isola o resto do app.
