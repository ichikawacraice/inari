# Auditoria A2 · Concorrência no Swift 6

**Commit lido** `2c3ce6d`. O manifesto `Package.swift:1` usa Swift Tools 6.0. **Escopo** inclui o caminho do hook até o socket, o `Coordenador` e a interface, os vigias e seus consumidores, a execução de processos filhos, os leitores de cotas e do GitHub, o ciclo de vida das tarefas, dos observadores e dos timers, além das anotações que dispensam verificações do compilador em `Sources/`. Consultei os testes correspondentes e o contrato local da troca de contas. A implementação da página de contas externa, os binários do sistema e as garantias internas das APIs privadas do macOS ficaram fora. Os achados foram confirmados por leitura dos chamadores e análise da sequência de execução, sem executar o app ou reproduzir chamadas ao GitHub, à rede, ao Keychain ou a contas.

**Compilação e testes.** `swift build --disable-automatic-resolution --skip-update` passou em 14,88 s. `swift test --disable-automatic-resolution` passou com 1.153 testes, em 3,692 s de execução após 16,69 s de compilação. O build reportou quatro avisos distintos.

- A opção `--skip-update` está obsoleta.
- `Sources/InariNucleo/LeitorDeReuniao.swift:11:13` usa `nonisolated(unsafe)` em um ponteiro de função C opcional que já satisfaz `Sendable`.
- `Sources/InariNucleo/Coordenador.swift:312:49` aplica o `where` apenas a `Interrupt` no `case` com múltiplos padrões. O comentário e os testes de ofertas dão respaldo ao tratamento de `Stop` e `StopFailure` em ambos os produtos.
- `Sources/inari-cofre/main.swift:19:1` chama `SecKeychainSetUserInteractionAllowed`, obsoleta desde o macOS 10.10.

| Severidade | Confirmados |
| --- | ---: |
| Crítico | 0 |
| Importante | 6 |
| Menor | 4 |
| **Total** | **10** |

## Achados confirmados

### 1. Importante · Sair do Inari durante “Adicionar conta” pode deixar o Claude na tela de login

`Sources/Inari/AppInari.swift:96` · `Sources/Inari/ModeloDeContas.swift:347` · `Sources/Inari/ModeloDeContas.swift:182` · `Sources/InariNucleo/AdicionarConta.swift:63` · `Sources/InariNucleo/AdicionarConta.swift:104`

**Efeito e sequência.** A inclusão de uma conta guarda o perfil anterior e abre o Claude sem login para a pessoa entrar na outra conta. A restauração do perfil anterior só acontece na parte final da tarefa em segundo plano. Se a pessoa encerra o Inari durante a espera ou antes de completar a volta, `applicationShouldTerminate` só examina `trocando`, que fica falso durante a inclusão. A saída pode interromper o trabalho com o perfil anterior ainda guardado e o Claude sem login, na conta recém-informada ou fechado durante a volta.

**Correção sugerida.** Adiar o encerramento enquanto a adição do Claude estiver ativa. Quando a operação ainda espera o novo login, solicitar o cancelamento previsto pelo fluxo e responder ao AppKit somente depois que a restauração terminar.

### 2. Importante · Os prazos para fechar o Claude deixam de valer enquanto um comando está pendurado

`Sources/InariNucleo/ControleDoApp.swift:19` · `Sources/InariNucleo/ControleDoApp.swift:33` · `Sources/InariNucleo/ControleDoApp.swift:45` · `Sources/InariNucleo/TrocaDeConta.swift:124` · `Sources/InariNucleo/AdicionarConta.swift:87` · `Sources/Inari/AppInari.swift:97`

**Efeito e sequência.** Tanto a troca como a adição usam `ControleRealDoApp`. Se `osascript` ficar esperando o pedido de encerramento do Claude, a chamada bloqueia em `waitUntilExit()` antes de começar a espera de 20 s ou chegar à alternativa de fechamento. `pgrep`, `pkill` e `open` também passam pela mesma espera sem prazo. O app pode ficar na fase de fechamento ou abertura além do previsto. Durante uma troca, até o pedido para sair do Inari espera indefinidamente o fim dessa fase. Os três canais do subprocesso vão para `/dev/null`, então o bloqueio dessa função decorre da espera pelo término.

**Correção sugerida.** Limitar cada subprocesso e compartilhar um prazo monotônico na operação completa de fechamento. Encerrar e recolher o subprocesso quando vencer seu prazo, mantendo o tratamento de recuperação da troca.

### 3. Importante · Um aviso do hook pode surgir depois que a sessão já avançou

`Sources/InariNucleo/Socket.swift:211` · `Sources/InariNucleo/Socket.swift:221` · `Sources/Inari/ModeloDoApp.swift:354` · `Sources/inari-hook/main.swift:20` · `Sources/InariNucleo/Coordenador.swift:375`

**Efeito e sequência.** O servidor lê em fila serial, confirma o recebimento no socket e cria uma `Task` por envelope. Cada tarefa passa pelo `MainActor` antes de entrar no `Coordenador`. Se um `PreToolUse` de controle da tela já foi lido mas sua tarefa demora, o hook sem espera de decisão pode sair após 200 ms. O `PostToolUse` pode então ser processado primeiro. Ele tenta remover um aviso que ainda não existe, e o `PreToolUse` atrasado agenda o cartão dois segundos depois, mesmo com a chamada já encerrada. A proteção de `abandonar` em `Coordenador.swift:154` cobre o desencontro entre chegada e queda do mesmo pedido.

**Correção sugerida.** Aplicar a parte inicial de cada evento na ordem de aceitação e desvincular do processamento serial a espera pela decisão humana. Exercitar essa separação com dois eventos da mesma chamada e suspensão controlada do primeiro.

### 4. Importante · Um subprocesso pode sair dentro do prazo e deixar a leitura presa

`Sources/InariNucleo/Processo.swift:16` · `Sources/InariNucleo/Processo.swift:58` · `Sources/InariNucleo/LeitorDoGitHub.swift:66` · `Sources/InariNucleo/LeitorDoGitHub.swift:85` · `Sources/InariNucleo/LeitorDoGitHub.swift:95` · `Sources/Inari/ModeloDoGitHub.swift:81` · `Sources/InariNucleo/Cofre.swift:186`

**Efeito e sequência.** Os dois executores drenam a saída em paralelo e descartam `stderr`, o que permite saída grande. Se o processo principal sair enquanto um filho mantém aberta a ponta de escrita do pipe, a corrida cancela o temporizador e fica em `await leitura.value`, que só termina no fim do arquivo. Um `gh` disponível no `PATH` pode ser um wrapper e criar essa condição. Se o temporizador ou cancelamento vencer primeiro, o executor retorna depois de solicitar `terminate()` ao processo direto e deixa a leitura bloqueante em curso caso a escrita siga aberta. O GitHub pode manter os avisos antigos e “Ler agora” cancela somente a tarefa do modelo, sem liberar uma leitura que já espera o fim do arquivo. O executor comum também atende o `security`, o ajudante do cofre e `ps`. Desse conjunto, a leitura comprova a lacuna de prazo no executor, e o caso de descendente foi identificado na configuração que admite um `gh` do `PATH`.

**Correção sugerida.** Aplicar o mesmo prazo à saída do filho e ao fim da leitura, com um mecanismo de I/O que possa ser interrompido. No cancelamento, finalizar a coleta, fechar os descritores e prever encerramento definitivo do processo, com escalada de sinal se necessário.

### 5. Importante · A retomada automática continua depois que a opção é desmarcada

`Sources/Inari/Configuracoes/SecaoContas.swift:39` · `Sources/Inari/ModeloDoApp.swift:103` · `Sources/Inari/ModeloDoApp.swift:330` · `Sources/Inari/ModeloDeRetomada.swift:75` · `Sources/Inari/ModeloDeRetomada.swift:100` · `Sources/InariNucleo/EnvioDeMensagem.swift:58`

**Efeito e sequência.** Ao acabar a contagem, o modelo tira as sessões da lista e cria uma tarefa para ler cada transcrição e mandar a mensagem. Se a pessoa desmarca “Retomar sessões quando a cota voltar” enquanto a primeira transcrição é lida, um envio está na fila ou um lote já começou, a tarefa pode enviar mesmo assim. O relógio verifica o ajuste no próximo passo, mas `cancelar()` só atua sobre uma contagem existente. A fila é compartilhada com as respostas pela ilha, então um envio automático pode esperar atrás de uma resposta manual e começar já com o ajuste desligado.

**Correção sugerida.** Dar ao lote um cancelamento próprio e conferir o ajuste e a condição da sessão quando cada mensagem sair da fila, imediatamente antes de iniciar o envio. Definir o que acontece com sessões que ficaram no lote sem tentativa.

### 6. Importante · Uma troca externa pode fazer a leitura marcar um login guardado como vencido

`Sources/InariNucleo/LeitorDeCotas.swift:182` · `Sources/InariNucleo/LeitorDeCotas.swift:262` · `Sources/InariNucleo/Cofre.swift:121` · `Sources/Inari/ModeloDeContas.swift:507` · `Sources/Inari/ModeloDeContas.swift:539` · `docs/contratos.md:294`

**Efeito e sequência.** O leitor registra qual conta estava em uso e pode suspender entre contas enquanto espera a rede. Se a conta em uso mudar externamente antes de o leitor chegar à conta que a lista dizia estar ativa, ele ainda escolhe o `config.json` em uso. A função `tokenDaConta` só aceita uma entrada do id pedido. Se o arquivo já contiver apenas o token da nova conta, a leitura marca o login anterior como vencido, mesmo com o perfil ainda válido salvo em disco. O modelo impede a troca iniciada no Inari durante a leitura. O contrato da página externa permite a troca em outro processo, e o próprio plano de Contas registra esse cenário (`docs/planos/2026-12-03-inari-contas.md:334`). A linha pode permanecer com o aviso até uma nova leitura da conta.

**Correção sugerida.** Verificar a identidade da conta e extrair o token do mesmo instantâneo do `config.json`. Se a ativa mudou, ler o perfil guardado ou reagendar após a troca, evitando publicar “vencido” com base em outro perfil.

### 7. Menor · Leituras de Sessões e Perguntas continuam em paralelo e podem adiar a atualização visível

`Sources/Inari/ModeloDeSessoes.swift:84` · `Sources/Inari/ModeloDeSessoes.swift:109` · `Sources/Inari/ModeloDeSessoes.swift:143` · `Sources/Inari/ModeloDePerguntas.swift:64` · `Sources/Inari/ModeloDePerguntas.swift:77`

**Efeito e sequência.** Cada lote aceito pelo vigia cria outra leitura descartável em `Task.detached`. O número de geração impede uma leitura antiga de sobrescrever a mais nova, mas as anteriores continuam lendo o disco. Se uma sequência de mudanças chegar mais depressa do que a leitura consegue terminar, os resultados são descartados sucessivamente e o painel pode manter a lista antiga até uma pausa. O desligamento dos modelos invalida a publicação pelo campo `parado`, enquanto o trabalho iniciado continua até o fim.

**Correção sugerida.** Manter no máximo uma leitura em andamento por modelo e agrupar as mudanças recebidas nesse intervalo em uma releitura pendente. Em Sessões, preservar o pedido de uma leitura completa quando ele se misturar com um pedido de leitura leve.

### 8. Menor · A lista de sessões da Agenda continua sendo lida depois que a tela sai

`Sources/Inari/Ilha/IlhaView.swift:430` · `Sources/Inari/Telas/AgendaView.swift:86` · `Sources/Inari/Telas/AgendaView.swift:208` · `Sources/InariNucleo/SessaoNova.swift:65`

**Efeito e sequência.** Ao mudar de aba durante a carga, o SwiftUI cancela a `.task` da Agenda, mas a varredura em `Task.detached` continua coletando datas e lendo arquivos. A tarefa da view ainda aguarda e aplica o resultado depois de cancelada. Em acervos grandes, abrir e tirar o formulário várias vezes pode sobrepor trabalho e atrasar a lista que continua aberta.

**Correção sugerida.** Ligar o cancelamento da tela à tarefa de leitura, verificar o cancelamento entre lotes de arquivos e evitar publicar depois que a tarefa da view foi cancelada.

### 9. Menor · Cancelar a espera pela trava do Codex acelera o laço de tentativas

`Sources/InariNucleo/LojaDoCodex.swift:245` · `Sources/InariNucleo/LeitorDoCodex.swift:195` · `Sources/Inari/ModeloDeContas.swift:148` · `Sources/Inari/ModeloDeContas.swift:182`

**Efeito e sequência.** O leitor periódico pode chegar a `renovarGuardado` enquanto outra operação segura a trava do `auth.json`. Se a tarefa for cancelada com a trava ainda ocupada, `Task.sleep` lança imediatamente e `try?` suprime o cancelamento. O laço passa a tentar `flock` sem pausa até a trava liberar ou vencerem os 20 s, usando CPU durante o cancelamento. A mesma tarefa do modelo é cancelada no encerramento.

**Correção sugerida.** Tratar o cancelamento como fim da aquisição e conferir o estado de cancelamento antes de chamar o corpo protegido. Usar prazo monotônico para a espera pela trava.

### 10. Menor · Uma anotação de isolamento desnecessária gera aviso de compilação

`Sources/InariNucleo/LeitorDeReuniao.swift:11` · `Sources/Inari/ModeloDoApp.swift:394`

**Efeito e sequência.** O código resolve o símbolo do SkyLight uma vez e a tarefa de leitura chama o ponteiro de função C fora do ator principal. O build em modo Swift 6 avisa que o ponteiro opcional já é `Sendable`. Para quem usa o app, o aviso por si só não provoca efeito em execução.

**Correção sugerida.** Remover `nonisolated(unsafe)` e manter a verificação em modo Swift 6. A restrição de execução da função privada do macOS é uma questão separada, registrada em Suspeitas.

## Anotações, filas e observadores verificados

O inventário abaixo cobre as ocorrências em código de produção. `@preconcurrency` não apareceu no código Swift pesquisado. As marcações em auxiliares de teste ficaram fora do inventário de produção.

| Ocorrência | Justificativa no código e avaliação |
| --- | --- |
| `@unchecked Sendable` em `Sources/InariNucleo/Socket.swift:245` | `Conexao` guarda descritor, buffer e flags. Seus campos mutáveis são acessados nos handlers da mesma fila serial, inclusive o callback de cancelamento. A `Task` devolve a escrita para a fila. A ordem da entrega ao ator, fora dessa fila, tem a lacuna do achado 3. |
| `@unchecked Sendable` em `Sources/InariNucleo/VigiaDePasta.swift:5` | O estado da fonte fica na fila fornecida. `ModeloDoApp.swift:684` usa fila serial própria e o callback só agenda trabalho no `MainActor`; iniciar e parar vêm do modelo. `parar()` cancela a fonte, que fecha o descritor no cancelamento. O contrato depende de fila serial e de não reentrar em `iniciar()` ou `parar()` pelo callback, pois ambos usam `fila.sync`. |
| `@unchecked Sendable` em `Sources/InariNucleo/VigiaRecursiva.swift:7` | A trava cobre instalação e desmontagem do `FSEventStream`. O callback usa configuração imutável e funções `@Sendable`, e os três consumidores conhecidos passam para o `MainActor` antes de tocar o modelo. A vida do ponteiro C precisa da garantia descrita em Suspeitas. |
| `@unchecked Sendable` em `Sources/InariNucleo/Processo.swift:10` e `Sources/InariNucleo/LeitorDoGitHub.swift:29` | Cada caixa contém um `Process` novo por invocação. Não há justificativa explícita para a declaração: a configuração acontece antes do lançamento, o handler recebe seu próprio parâmetro de `Process` para publicar o status e nenhuma das duas caixas é capturada pelos filhos do grupo. A fila global serve para tirar a leitura bloqueante do executor cooperativo. O ciclo de vida dessa leitura falha no achado 4. |
| `@unchecked Sendable` em `Sources/InariNucleo/ProcessoDaMidia.swift:14` | Supervisão em `Thread` própria e timer em fila global. A trava cobre o estado mutável, inclusive `ultimaLinha` e o indicador local de silêncio. `ModeloDaMusica.swift:61` cria um processo com um único consumidor, verifica a identidade após a suspensão e chama `parar()` ao desligar. O efeito de um processo que não encerra com `terminate()` está em Suspeitas. |
| `@unchecked Sendable` em `Sources/InariNucleo/Cofre.swift:13` | `NSLock` cobre tamanho, empréstimo síncrono do ponteiro e descarte. Cópias compartilham a mesma caixa por desenho, e os chamadores lidos usam os bytes dentro da função de empréstimo. |
| `@unchecked Sendable` em `Sources/InariNucleo/Idioma.swift:62` | O idioma é protegido por `Mutex`, e o override de teste usa `@TaskLocal`. As gravações do app vêm de `ComIdioma.swift:17` e `ComIdioma.swift:29`, no ator principal. |
| `@unchecked Sendable` em `Sources/InariNucleo/PerguntasDoKit.swift:75`, `Sources/InariNucleo/ItensDoKit.swift:99` e `Sources/Inari/ModeloDeSessoes.swift:164` | As tabelas compartilhadas são copiadas ou atualizadas sob `NSLock`. A trava protege a memória. As leituras que acessam os caches em paralelo ainda podem fazer trabalho redundante, como no achado 7. |
| `@unchecked Sendable` em `Sources/InariNucleo/CargaDoSistema.swift:49` | `NSLock` protege os ticks anteriores. `ModeloDeUso.swift:64` cria um leitor por ciclo da barra e o consulta em um laço único. Como o Mach é consultado antes da trava, a classe isoladamente admitiria duas amostras publicadas fora da ordem em chamadas concorrentes. Não encontrei esse chamador no app. |
| `nonisolated(unsafe)` em `Sources/InariNucleo/LeitorDeReuniao.swift:11` | A intenção é acessar de qualquer executor um ponteiro C resolvido uma vez. O aviso confirma que a anotação é dispensável, conforme o achado 10. |
| `MainActor.assumeIsolated` em `Sources/Inari/Lembretes/RelogioDeLembretes.swift:26`, `Sources/Inari/Raposinha/CorpoVivoView.swift:195`, `Sources/Inari/Raposinha/JanelaDaRaposinha.swift:40`, `Sources/Inari/ModeloDaMusica.swift:107` e `:115`, `Sources/Inari/Ilha/JanelaDaIlha.swift:71` | Cada observador pede `queue: .main`. Isso sustenta o acesso síncrono ao ator principal nesses caminhos. Os tokens de lembretes e música saem ao parar ou desligar, o do corpo é substituído ao trocar de janela e a janela da raposinha solta remove o seu ao fechar. A ilha descarta o token; a janela é criada uma vez pelo delegado, e não encontrei um ciclo atual que acumule registros. |
| `MainActor.assumeIsolated` em `Sources/Inari/Raposinha/CorpoVivoView.swift:210` | O timer entra no `RunLoop.main` e é invalidado quando a vista sai da janela ou o movimento é desativado. |
| `MainActor.assumeIsolated` em `Sources/Inari/Ilha/AtalhoGlobal.swift:56` | O comentário vincula a entrega à thread principal ao instalar no alvo de eventos da aplicação. O delegado mantém a instância durante a operação do app, e a troca de atalho remove o registro anterior. A garantia do callback Carbon e a remoção do handler são tratadas em Suspeitas. |

**Reentrância dos leitores.** `LeitorDeCotas.swift:103`, `:136` e `:146` protegem a entrada com `lendo` até o resultado, e `ModeloDeContas.swift:509` confere estado novamente após o `await`. O ator não impede alterações feitas por outro processo, como no achado 6. `LeitorDoGitHub.swift:125` pode suspender com validadores HTTP em mãos, mas o único chamador de produção lê serialmente por instância. O comando “Ler agora” cria outro leitor, e o modelo verifica o cancelamento antes de publicar uma leitura antiga (`ModeloDoGitHub.swift:85`).

## Suspeitas

- **Vida do contexto do FSEvents.** `Sources/InariNucleo/VigiaRecursiva.swift:40` usa `passUnretained` e `parar()` desmonta o fluxo com `Stop`, `Invalidate` e `Release` sob trava, sem barreira explícita na fila de callback. Para confirmar um acesso após a liberação, falta estabelecer se o macOS garante o término de callbacks em curso antes da volta de `Invalidate` com fluxo associado a uma fila de despacho.
- **Processo de mídia que não reage ao encerramento.** `Sources/InariNucleo/ProcessoDaMidia.swift:148` solicita `terminate()` e espera EOF, seguido de `waitUntilExit()`. Se o Perl da integração continuar vivo e com a saída aberta, a supervisão fica presa e a reserva pode não assumir. Os testes do vigia exercitam um processo padrão que aceita o sinal. Falta verificar o comportamento do Perl e da integração de mídia na falha real.
- **Acesso concorrente à chave descartada.** `Sources/InariNucleo/LeitorDeCotas.swift:164` pode apagar a chave durante uma suspensão de `retomar()` ou `relerTodas()`. Entretanto, a busca em produção encontrou `esquecerChave()` apenas no próprio leitor, durante `relerTodas()` e sob a guarda `lendo`. Falta um chamador externo alcançável para tratar isso como falha atual.
- **Arquivo da trava de troca visível antes do PID.** `Sources/InariNucleo/TrocaDeConta.swift:259` cria o arquivo com `O_EXCL` e só depois escreve o PID. Outro chamador do mesmo protocolo pode observar o arquivo ainda vazio e removê-lo como órfão. Os comandos da interface do Inari se excluem, e `docs/contratos.md:294` documenta a página como participante. Falta conferir a aquisição na implementação externa e sua reação a um arquivo recém-criado sem PID.
- **Callback Carbon e funções privadas.** `Sources/Inari/Ilha/AtalhoGlobal.swift:41` registra um ponteiro sem retenção e não chama `RemoveEventHandler`; o risco durante a vida útil atual depende da possível entrega após a destruição do delegado, ou da entrega fora da fila principal pelo alvo da aplicação. `Sources/InariNucleo/LeitorDeReuniao.swift:11` permite chamar a função privada do SkyLight fora da thread principal; seu contrato de execução não está coberto pelo tipo do ponteiro nem pelos testes com função injetada.
