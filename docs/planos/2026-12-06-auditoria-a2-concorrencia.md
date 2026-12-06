# Auditoria A2 · concorrência e troca de conta (INA-F87) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido é corrigir achados de auditoria já descritos, cada um com causa e correção sugerida; nada de comportamento novo de produto.

**Objetivo:** corrigir os 6 achados importantes da auditoria A2 (`docs/auditorias/2026-12-06-concorrencia.md`, comitada pela INA-F86) e o A1-07 da auditoria A1, cada um com teste que reproduz; menores baratos (A2-9, A2-10).
**Arquitetura:** consertos locais, sem abstração nova: o executor de subprocessos ganha coleta interrompível e passa a servir também o `gh` e o controle do Claude; o servidor do socket entrega os eventos sem espera em ordem; a fila de envio ganha condição conferida na saída da fila; o leitor de cotas lê token e identidade do mesmo instantâneo do `config.json`.
**Stack:** Swift 6, SwiftPM, Swift Testing, macOS 15.
**Branch:** `f87-concorrencia-troca` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos da interface em PT-BR com `tr(pt, en)`; identificadores em português sem acento.
- Nenhum teste executa o `ControleRealDoApp` nem toca login, Keychain ou pastas reais.
- Não tocar `GuardaRoupa.swift`, `Roteiro.swift` nem os testes deles (INA-F85).

## Confirmação dos achados (lidos no código de `2c3ce6d`)
| Achado | Situação | Causa medida |
| --- | --- | --- |
| A2-1 sair durante "Adicionar conta" | confirmado | `applicationShouldTerminate` só olha `trocando`; o adicionar usa `faseDoAdicionar` |
| A2-2 prazos do fechamento | confirmado | `ControleRealDoApp.executar` faz `waitUntilExit()` sem prazo |
| A2-3 ordem dos avisos do hook | confirmado | `ServidorDeSocket.receber` cria uma `Task` por envelope; a ordem de entrada no `Coordenador` não é garantida |
| A2-4 leitura presa no pipe | confirmado | `.terminou` espera `readDataToEndOfFile()`, que só volta no EOF; um neto com o pipe aberto prende |
| A2-5 retomada depois de desmarcar | confirmado | `ligado()` só é conferido antes do lote; `EnvioEmSerie` não confere nada ao sair da fila |
| A2-6 login guardado marcado vencido | confirmado | `tokenDaContaLida` lê o `config.json` do app para a conta que *era* ativa na lista |
| A1-07 troca que falha na última etapa | confirmado | `marcarAtiva` depois de `lista.copiar` lança e só config/cookies voltam |

## Foco de revisão
- Sair do Inari na espera do "Adicionar conta": o Claude tem de voltar à conta de antes antes de o Inari sair.
- `osascript` que nunca volta: o fechamento segue para o `pkill` e termina em tempo finito.
- Cofre (`security`, ajudante) continua lendo a senha pelo executor novo (mesmo contrato de `FimDoProcesso`).
- `PreToolUse` atrasado não pode virar cartão depois do `PostToolUse` da mesma chamada.
- Leitura de cotas durante troca externa não publica "vencido" para conta com perfil válido.

## Decisões assumidas
- *Assumida, a confirmar:* A1-07 se resolve tornando `marcarAtiva` não fatal na troca, como já é no "Adicionar conta" (o contrato diz que a ativa vem do `config.json`; o `estado.json` só a grava). Custo se errado: a página externa pode ver o `ativa` antigo até a próxima gravação.
- *Assumida, a confirmar:* saída do pipe sem EOF até o prazo vira `.semResposta` (não aproveita saída parcial).
- *Assumida, a confirmar:* sessões do lote que não saem porque a retomada foi desligada contam como "sem retomar: abra e mande continuar".
- *Assumida, a confirmar:* eventos que esperam decisão (`PermissionRequest`, perguntas) seguem em paralelo: o hook segura a sessão até a decisão, então o evento seguinte da mesma sessão não chega antes.
- Menores A2-7 e A2-8 ficam como próximo (mexem em Sessões/Agenda, área de desempenho da INA-F88).
- A coordenadora escreve o código (Opus), sem executor Sonnet: concorrência e credencial.

### Tarefa 1: A1-07 · anotar a ativa não desfaz a troca
**Risco:** sim — login/credencial
**Arquivos:** Mudar `Sources/InariNucleo/TrocaDeConta.swift` (`mudar`), `docs/contratos.md`; Teste `Tests/InariNucleoTests/TrocaDeContaTests.swift`
- [ ] Teste `marcarAtivaQueFalhaNaoDesfazATrocaNemALista` (substitui `marcarAtivaQueFalhaVoltaOBackup`): conversas `um`/`dois` em A, estado sabotado na chamada 4 do relógio; troca conclui, `config.json` com o login de B, lista de B com as duas conversas, eventos `["fechar","abrir"]`.
- [ ] Ver falhar; `try? loja.marcarAtiva(id)` com comentário; ver passar.

### Tarefa 2: A2-1 · sair espera o "Adicionar conta" voltar
**Risco:** sim — login
**Arquivos:** Mudar `Sources/InariNucleo/AdicionarConta.swift` (função pura), `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/AppInari.swift`; Teste `Tests/InariNucleoTests/TrocaDeContaTests.swift`
**Produz:** `public enum PedidoDeSaida: Equatable { case agora, esperar(cancelarEspera: Bool) }`, `public func pedidoDeSaida(trocando: Bool, adicionando: Bool) -> PedidoDeSaida`; `ModeloDeContas.prepararSaida() -> Bool` (liga `cancelarEspera` quando adiciona) e `ModeloDeContas.seguraASaida: Bool`.
- [ ] Teste `sairDuranteOAdicionarCancelaAEsperaEAguarda`; implementar; `applicationShouldTerminate` usa `prepararSaida()` e espera `seguraASaida` ficar falso.
- [ ] Teste `canceladoNaHoraDoFechamentoVoltaSemEsperar`: `cancelado` verdadeiro desde o início → `.cancelado`, config de A de volta.

### Tarefa 3: A2-4 + A2-2 · executor com prazo até o fim da leitura
**Risco:** sim — o cofre lê a senha por ele
**Arquivos:** Mudar `Sources/InariNucleo/Processo.swift`, `Sources/InariNucleo/LeitorDoGitHub.swift` (`RodadorDeGhReal` usa `executarComPrazo`), `Sources/InariNucleo/ControleDoApp.swift`; Criar `Tests/InariNucleoTests/ProcessoTests.swift`
**Produz:** `executarComPrazo(_:_:entrada:ambiente:prazo:aoIniciar:)` — `ambiente: [String: String]? = nil`; prazo único cobre saída do processo e EOF; coleta por `readabilityHandler`; prazo/cancelamento: `terminate()`, `SIGKILL` 2 s depois se vivo, leitura fechada.
- [ ] Teste `netoComOPipeAbertoNaoPrendeALeitura`: `/bin/sh -c "sleep 5 & echo oi"`, prazo 1 s → `.semResposta` em menos de 3 s.
- [ ] Teste `saidaGrandeChegaInteira`: `/bin/sh -c "head -c 300000 /dev/zero"` → `.terminou(0, 300000 bytes)`.
- [ ] `ControleRealDoApp`: cada comando por `executarComPrazo` (10 s `osascript`, 5 s os outros); espera por `ContinuousClock`.

### Tarefa 4: A2-3 · eventos sem espera entram em ordem
**Risco:** não
**Arquivos:** Mudar `Sources/InariNucleo/Socket.swift`; Teste `Tests/InariNucleoTests/SocketTests.swift`
- [ ] Teste `eventosSemEsperaEntramNaOrdemDeChegada`: `PreToolUse` preso num portão, `PostToolUse` enviado depois; ao abrir, ordem de conclusão `[Pre, Post]`.
- [ ] Fila de entrega (`AsyncStream`) consumida por uma tarefa criada em `iniciar()` e encerrada em `parar()`; sem espera → `await aoReceber` em linha; com espera → `Task` própria.

### Tarefa 5: A2-5 · retomada confere o ajuste na saída da fila
**Risco:** não
**Arquivos:** Mudar `Sources/InariNucleo/EnvioDeMensagem.swift`, `Sources/Inari/ModeloDeRetomada.swift`; Teste `Tests/InariNucleoTests/EnvioDeMensagemTests.swift`
**Produz:** requisito `enviar(_:para:se:) async -> ResultadoDoEnvio?` em `EnviaMensagem` (padrão na extensão); `EnvioEmSerie` confere a condição depois do anterior; `Desfecho.desligado`.
- [ ] Teste `envioNaFilaNaoSaiSeACondicaoCaiu`.

### Tarefa 6: A2-6 · token e identidade do mesmo instantâneo
**Risco:** sim — token
**Arquivos:** Mudar `Sources/InariNucleo/LeitorDeCotas.swift` (`tokenDaContaLida`); Teste `Tests/InariNucleoTests/LeitorDeCotasTests.swift`
- [ ] Teste `trocaExternaDuranteALeituraNaoVenceOLoginGuardado`: contas `[bbb, aaa(ativa)]`, durante a leitura de B o app passa para B; A tem perfil guardado → A lida sem erro com o token do perfil.
- [ ] Ativa pela lista mas `lastKnownAccountUuid` diferente → perfil guardado; sem perfil → mantém o último uso sem erro.

### Tarefa 7: menores A2-9 e A2-10
**Risco:** não
**Arquivos:** `Sources/InariNucleo/LojaDoCodex.swift` (cancelamento encerra a espera da trava, prazo por `ContinuousClock`), `Sources/InariNucleo/LeitorDeReuniao.swift` (sem `nonisolated(unsafe)`).

## Ondas
Coordenadora escreve em série (concorrência e credencial): 1, 2, 3, 4, 5, 6, 7.

## Revisão (orquestracao:revisor)
- Importante 1 corrigido: `pgrep` com prazo vencido ou que não iniciou contava como "Claude fechado" e a troca gravaria o login com o app aberto; agora só o status 1 quer dizer fechado (`ControleDoAppTests`, vermelho → verde).
- Importante 2 corrigido: o teste do A2-5 passava com a condição conferida na entrada da fila; a condição agora muda entre entrada e saída (visto falhar com o conserto desfeito).
- Menores feitos: `open` com 20 s; o coletor entrega a posse da saída e zera o que sobra; o teste do A1-07 confere que a sabotagem pegou.
- Menores adiados: outro Inari abrindo espera só 10 s pelo antigo, que pode levar até 60 s voltando do "Adicionar conta" (já acontecia na troca); a ligação `prepararSaida` + `applicationShouldTerminate` não tem teste (camada de app), só a regra pura; `SocketTests.semServidorVoltaRapido` tem teto de 200 ms que falha com a máquina carregada.
