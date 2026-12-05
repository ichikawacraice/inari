# Retomar as sessões quando a cota volta (INA-F47) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa o que fazer (detectar, cartão com contagem e Cancelar, mandar "continue", ajuste ligado); as medições abaixo fixam o como.

**Objetivo:** quando a cota renova ou o operador troca de conta, o Inari mostra "Retomando N sessões em 30 s" com Cancelar e, ao fim, manda "A cota voltou. Continue de onde parou." a cada sessão do app do Claude que parou por cota.
**Arquitetura:** o núcleo ganha (1) a peça reaproveitável "enviar mensagem a uma sessão" — protocolo `EnviaMensagem` e as regras puras de conferência — e (2) `RetomadaPorCota`, máquina de estado pura (relógio injetado) que registra as paradas pelos envelopes de hook, decide quando estão prontas e conduz a contagem. O app ganha `EnviadorDoClaude` (Acessibilidade) e `ModeloDeRetomada` (liga eventos, cotas, troca, disco e cartão).
**Stack:** Swift 6, SwiftPM, swift-testing, ApplicationServices (AXUIElement).
**Branch:** `f47-retomar-por-cota` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (04/12, 22:45–23:05 SP)

- **Evento:** o Claude Code 2.1.335 manda `StopFailure` com `error` ∈ {`authentication_failed`, `oauth_org_not_allowed`, `account_on_hold`, `verification_required`, `billing_error`, `rate_limit`, `overloaded`, `invalid_request`, `model_not_found`, `server_error`, `unknown`, `max_output_tokens`, `cloud_credential_error`}, mais `error_details` e `last_assistant_message` (esquema lido no binário). Cota acabada = `rate_limit`.
- **Texto:** 978 mensagens `"error":"rate_limit"` nas transcrições (`~/.claude/projects`), todas `You've hit your <session|5-hour|weekly> limit · resets <hora> (America/Sao_Paulo)`. Formatos da hora: `3pm`, `9:30am`, `Dec 9 at 9am`, `Nov 30 at 9pm`.
- **Codex:** nenhum rollout em `~/.codex/sessions` tem erro de cota acabada. Sem medição, o Codex fica fora (ver Decisões).
- **Envio pela Acessibilidade** (sonda em `scratchpad`, alvo a própria sessão desta dona):
  - A área web do app expõe `AXWebArea.AXURL = https://claude.ai/epitaxy/local_<uuid>` da conversa na tela.
  - Campo de mensagem: `AXTextArea` com título `Prompt`; vazio, o valor é `"\n"`.
  - Deep link `claude://claude.ai/epitaxy/<local_…>` → URL e campo da sessão em 468–485 ms; o Claude **não** veio para a frente (o Codex seguiu na frente).
  - `AXUIElementSetAttributeValue(campo, kAXValue, texto)` funciona e faz aparecer o `AXButton` título `Enviar` (antes dele há só o botão de gravar); `AXPress` em `Enviar` mandou a mensagem (chegou à sessão, 895 ms no total) e o campo voltou a `"\n"`.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode: `swift build`, `swift test`, scripts.
- Nunca `AXRaise`, foco, posição ou tamanho de janela: só deep link, `AXValue` no campo `Prompt` e `AXPress` no `Enviar`.
- Nunca escrever num campo que não seja o da sessão-alvo (URL conferida) nem num campo com rascunho do operador.
- Mensagem enviada: `A cota voltou. Continue de onde parou.`
- Contagem: 30 s.

## Foco de revisão

- Sessão que o operador retomou sozinho (`UserPromptSubmit`) durante a contagem não recebe nada (teste `retomadaAMaoSaiDaContagem`).
- A mesma sessão nunca recebe duas vezes, mesmo com dois gatilhos seguidos (troca + cota) (teste `naoMandaDuasVezes`).
- Campo com rascunho → não escreve (teste `rascunhoNaoEscreve` em `EnvioDeMensagemTests`).
- Conversa na tela diferente da pedida (`/epitaxy/local_x` vs `local_xy`) → não escreve (teste `urlDeOutraSessaoNaoServe`).
- Leitura de cota antiga (lida antes da parada) não dispara (teste `leituraAntigaNaoDispara`).

## Decisões assumidas

- *Assumida, a confirmar:* só sessões do app do Claude (com `sessaoDoApp`). CLI no terminal e Codex ficam fora: o CLI não tem como receber texto de fora, e o Codex não teve o evento medido. Custo: essas continuam à mão.
- *Assumida, a confirmar:* qualquer `StopFailure` `rate_limit` conta como "parada por cota", mesmo um 429 passageiro; nesse caso a leitura seguinte (uso < 100%) dispara a contagem e a sessão é retomada — o que também serve.
- *Assumida, a confirmar:* gatilhos — (a) troca de conta do Claude concluída depois da parada; (b) leitura da conta ativa feita depois da parada, sem erro, com 5 h e semana abaixo de 100%; (c) sem leitura, a hora de renovação do texto da mensagem + 1 min.
- *Assumida, a confirmar:* Cancelar tira as sessões da lista (não voltam a ser retomadas); se a cota voltar a acabar, um `StopFailure` novo as registra de novo.
- *Assumida, a confirmar:* enviado ou não, a sessão sai da lista depois da tentativa (nunca duas vezes). O cartão mostra o resultado por 6 s ("Retomei 2 de 3 sessões; 1 não achei").
- *Assumida, a confirmar:* depois dos envios, o Inari reabre pelo deep link a conversa que estava na tela antes (se era uma `/epitaxy/…`).
- *Assumida, a confirmar:* parada com mais de 8 dias sai da lista (a janela mais longa é a semanal).
- *Assumida, a confirmar:* a lista de paradas vive em `~/Library/Application Support/Inari/paradas-por-cota.json` (0600), para sobreviver a reabrir o Inari.

### Tarefa 1: núcleo — enviar mensagem a uma sessão (regras puras)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/EnvioDeMensagem.swift`
- Teste: `Tests/InariNucleoTests/EnvioDeMensagemTests.swift`

**Interfaces:**
- Produz:
  - `public enum ResultadoDoEnvio: Sendable, Equatable { case enviou, semPermissao, naoAchou, rascunho, sessaoInvalida }`
  - `public protocol EnviaMensagem: Sendable { func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio }`
  - `public func linkSeguroDaSessao(_ sessaoDoApp: String) -> URL?` — só `^local_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$` → `claude://claude.ai/epitaxy/<id>`; senão `nil`.
  - `public func mostraSessao(urlDaTela: String, sessaoDoApp: String) -> Bool` — `URL(string:)?.path == "/epitaxy/<id>"`, host `claude.ai`.
  - `public func campoVazio(_ valor: String) -> Bool` — vazio depois de tirar espaços e quebras de linha.
  - `public func linkDeVolta(urlDaTela: String) -> URL?` — `https://claude.ai/epitaxy/<id válido>` → `claude://claude.ai/epitaxy/<id>`; outra coisa → `nil`.
  - `public let tituloDoCampoDeMensagem = "Prompt"`, `public let titulosDoBotaoEnviar: Set<String> = ["Enviar", "Send"]`

- [ ] **Passo 1: testes que falham** — `linkSoDeSessaoValida` (`local_` + uuid → link; `local_../x`, `abc`, vazio → nil); `urlDeOutraSessaoNaoServe` (`…/epitaxy/local_A` não serve para `local_AB` nem o inverso; host `evil.com` não serve); `rascunhoNaoEscreve` (`campoVazio("\n")` true, `" \n "` true, `"oi"` false); `voltaSoParaConversa` (`https://claude.ai/epitaxy/local_<uuid>` → `claude://…`; `https://claude.ai/new` → nil).
- [ ] **Passo 2: ver falhar** — `swift test --filter EnvioDeMensagemTests` → FAIL (símbolos ausentes)
- [ ] **Passo 3: implementar** em `EnvioDeMensagem.swift`
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS
- [ ] **Passo 5: commit** — `feat: regras do envio de mensagem a uma sessão (INA-F47)`

### Tarefa 2: núcleo — paradas por cota e contagem

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (campos `erro` = `error`, `detalhesDoErro` = `error_details`; init com default `nil`)
- Mudar: `Sources/InariNucleo/Caminhos.swift` (`paradasPorCota`)
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (`retomarPorCota = true`, chave nova, ausente = `true`)
- Criar: `Sources/InariNucleo/RetomadaPorCota.swift`
- Teste: `Tests/InariNucleoTests/RetomadaPorCotaTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift` (um caso: JSON sem a chave → `true`)

**Interfaces:**
- Consome: `Envelope`, `Cota`, `Janela`.
- Produz:
  - `public struct ParadaPorCota: Codable, Sendable, Equatable { sessao: String; sessaoDoApp: String; pasta: String; paradaEm: Date; renovaEm: Date? }`
  - `public struct ContagemDeRetomada: Sendable, Equatable { sessoes: [ParadaPorCota]; terminaEm: Date; func segundosRestantes(agora: Date) -> Int /* ceil, >= 0 */; var texto(agora:) -> String }` — `"Retomando 1 sessão em 30 s"` / `"Retomando 3 sessões em 12 s"`.
  - `public struct RetomadaPorCota: Sendable, Equatable`:
    - `public static let duracaoDaContagem: TimeInterval = 30`, `margemDaRenovacao: TimeInterval = 60`, `validade: TimeInterval = 8 * 86_400`
    - `public private(set) var paradas: [ParadaPorCota]`, `public private(set) var contagem: ContagemDeRetomada?`, `public init(paradas: [ParadaPorCota] = [])`
    - `public mutating func registrar(_ e: Envelope, agora: Date) -> Bool` — `true` se `paradas` ou `contagem` mudou. `StopFailure` + `erro == "rate_limit"` + produto Claude + `sessaoDoApp != nil` → põe/substitui a parada da sessão (`renovaEm` = `horaDaRenovacao` de `ultimaMensagem` ou `detalhesDoErro`, depois de `agora`). `UserPromptSubmit`, `Stop` ou `SessionEnd` com `motivo != "other"` da sessão → tira a parada e tira a sessão da contagem (contagem vazia → `nil`).
    - `public mutating func avaliar(cotaDaContaAtiva: Cota?, contaTrocouEm: Date?, agora: Date) -> Bool` — descarta paradas vencidas (`validade`); sem contagem aberta, junta as prontas e abre `ContagemDeRetomada(terminaEm: agora + 30)`. Pronta se: `contaTrocouEm > paradaEm`; ou `cota.lidaEm > paradaEm` com `cota.erro == nil`, `semana.uso < 100` e `cincoHoras?.uso ?? 0 < 100`; ou `renovaEm + margem <= agora`.
    - `public mutating func cancelar()` — tira da lista as sessões da contagem e fecha a contagem.
    - `public mutating func concluir(agora: Date) -> [ParadaPorCota]?` — com contagem vencida: devolve as sessões dela, tira-as da lista e fecha a contagem; senão `nil`.
  - `public func horaDaRenovacao(_ texto: String, depoisDe: Date) -> Date?` — regex `resets (?:([A-Z][a-z]{2}) (\d{1,2}) at )?(\d{1,2})(?::(\d{2}))?(am|pm) \(([^)]+)\)`; fuso pelo nome; sem data → próxima ocorrência depois de `depoisDe`; com data → no ano de `depoisDe`, ou no seguinte se já passou.
  - `Caminhos.paradasPorCota` = `pastaDeDados/paradas-por-cota.json`.

- [ ] **Passo 1: testes que falham** em `RetomadaPorCotaTests` (relógio fixo, envelopes montados à mão):
  - `registraSoRateLimitDoApp` — `rate_limit` com `sessaoDoApp` registra; `server_error`, sem `sessaoDoApp` ou produto Codex não.
  - `trocaDeContaAbreContagem` — troca depois da parada → contagem com a sessão, `terminaEm = agora + 30`; troca antes da parada → nada.
  - `leituraAntigaNaoDispara` — `lidaEm` antes da parada não abre; depois, com 5 h 40 e semana 60, abre; semana 100 não abre; `erro: .rede` não abre.
  - `renovacaoDoTextoDispara` — `"You've hit your session limit · resets 3pm (America/Sao_Paulo)"` parada às 13:00 SP → contagem às 15:01 SP, não às 15:00:30.
  - `retomadaAMaoSaiDaContagem` — `UserPromptSubmit` da sessão durante a contagem tira só ela; da última, contagem `nil`.
  - `naoMandaDuasVezes` — `concluir` devolve as sessões uma vez; `avaliar` com troca nova depois não reabre para elas; `concluir` antes do fim → `nil`.
  - `cancelarTiraDaLista` — depois de `cancelar`, `paradas` sem as sessões e `avaliar` não reabre.
  - `paradaVencidaSai` — parada de 9 dias some no `avaliar`.
  - `horaDaRenovacaoFormatos` — `3pm`, `9:30am`, `Dec 9 at 9am`, `Nov 30 at 9pm` (com `depoisDe` em 04/12 → 30/11 do ano seguinte), texto sem `resets` → nil.
  - `textoDaContagem` — "Retomando 1 sessão em 30 s", "Retomando 3 sessões em 12 s".
- [ ] **Passo 2: ver falhar** — `swift test --filter RetomadaPorCotaTests` → FAIL
- [ ] **Passo 3: implementar** `RetomadaPorCota.swift`, campos novos no `EventoDeHook`, `Caminhos.paradasPorCota`, `AjustesDoInari.retomarPorCota`
- [ ] **Passo 4: ver passar** — `swift test --filter "RetomadaPorCotaTests|AjustesDoInariTests|EventoDeHook"` + `swift build` → PASS
- [ ] **Passo 5: commit** — `feat: registra sessões paradas por cota e conduz a contagem (INA-F47)`

### Tarefa 3: app — enviador pela Acessibilidade, modelo, cartão e ajuste

**Risco:** não
**Depende de:** Tarefa 1, Tarefa 2
**Arquivos:**
- Criar: `Sources/Inari/EnviadorDoClaude.swift`, `Sources/Inari/ModeloDeRetomada.swift`, `Sources/Inari/Telas/CartaoDeRetomadaView.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift` (criar o modelo, repassar envelopes, troca, cotas, contagem na pílula e na trava), `Sources/Inari/Ilha/IlhaView.swift` (cartão antes da troca sugerida), `Sources/Inari/Configuracoes/SecaoContas.swift` (Toggle "Retomar sessões quando a cota voltar")

**Interfaces:**
- Consome: `EnviaMensagem`, regras da Tarefa 1; `RetomadaPorCota`, `ContagemDeRetomada`, `Caminhos.paradasPorCota`, `AjustesDoInari.retomarPorCota`.
- Produz:
  - `struct EnviadorDoClaude: EnviaMensagem` — sem `AXIsProcessTrusted` → `.semPermissao`; `linkSeguroDaSessao` nil → `.sessaoInvalida`; guarda a URL da tela; abre o link; a cada 150 ms por até 8 s procura `AXWebArea` com `mostraSessao` e o `AXTextArea` `Prompt` (senão `.naoAchou`); valor não vazio → `.rascunho`; `AXValue` = texto; por até 2 s procura, subindo 6 pais do campo, o `AXButton` com título ou descrição em `titulosDoBotaoEnviar`; `AXPress`; por até 2 s espera o campo vazio → `.enviou` (senão `.naoAchou`); reabre `linkDeVolta(urlAntes)` quando a conversa de antes era outra. A varredura roda fora do main actor, como no `ApertadorDoClaude`.
  - `@MainActor @Observable final class ModeloDeRetomada` — `private(set) var contagem: ContagemDeRetomada?`, `private(set) var resultado: String?`, `var ligado: Bool`; `init(enviador: any EnviaMensagem, arquivo: URL)`; `func receber(_ e: Envelope)`, `func contaTrocou()`, `func cotasMudaram(_ cota: Cota?)`, `func cancelar()`, `func iniciar()` (lê o arquivo; relógio de 1 s que chama `avaliar` e `concluir`), `var aoAbrirContagem: (() -> Void)?`. Grava `paradas` em JSON 0600 (`escreverAtomico`) a cada mudança. Ao concluir, envia em série e põe `resultado` por 6 s: todas → "Retomei N sessões."; parte → "Retomei X de N sessões; Y não achei." (rascunho conta como "não achei"; sem permissão: "Sem permissão de Acessibilidade: retome à mão.").
  - O `ModeloDoApp` repassa cada envelope ao `ModeloDeRetomada.receber` (no `aoReceber` do socket, antes de `coordenador.receber`), chama `contaTrocou()` no `aoTrocarDeConta`, `cotasMudaram(cota da conta ativa do Claude)` no `aoAtualizar` e abre a ilha (`pedirParaAbrir()`) no `aoAbrirContagem`.
  - `CartaoDeRetomadaView(contagem:resultado:modo:mudouEm:aoCancelar:)` — título "A cota voltou", texto `contagem.texto(agora:)` atualizado a cada segundo (`TimelineView(.periodic(from:by: 1))`), botão "Cancelar" (`BotaoContorno`); com `resultado`, só o texto. Compacto: linha como `CartaoDeTrocaView`.

- [ ] **Passo 1:** implementar os três arquivos novos e as ligações (sem teste novo: a lógica testável está no núcleo; a prova é no app).
- [ ] **Passo 2: ver compilar** — `swift build` → 0 erros; `swift test --filter "RetomadaPorCotaTests|EnvioDeMensagemTests"` → PASS
- [ ] **Passo 3: commit** — `feat: retoma as sessões paradas por cota com contagem e Cancelar (INA-F47)`

### Tarefa 4: docs — contrato e ADR

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Mudar: `docs/contratos.md` (seções "Enviar mensagem a uma sessão (INA-F47)" e "Retomar quando a cota volta (INA-F47)"; linha do `StopFailure` na tabela de eventos)
- Criar: `docs/adr/2026-12-04-enviar-mensagem-pela-acessibilidade.md`

- [ ] **Passo 1:** escrever o contrato (o que o código faz: gatilhos, contagem, texto, arquivo, conferências, resultados) e o ADR (contexto, decisão, alternativas: CLI `claude --resume -p`, deep link com texto, teclado sintético; consequências).
- [ ] **Passo 2: commit** — `docs: contrato e ADR do envio de mensagem a uma sessão (INA-F47)`

## Ondas

- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefa 4

## Andamento

- Pré-voo: Tarefa 3 consome as duas da onda 1; nomes conferidos.
- Decisão: a função nova chama `linkSeguroDaSessao` (não `linkDaSessao`) — já existe `linkDaSessao(_: String?)` em `ModeloDeCartao.swift`, a sobrecarga confundiria quem chama — custo: nenhum.
- Tarefa 1: feita (onda 1, commit 8a232b4, `swift test --filter EnvioDeMensagemTests` → 6/6)
- Tarefa 2: feita (onda 1, commit b09bf84, `swift test --filter "RetomadaPorCotaTests|AjustesDoInariTests|EventoDeHookTests|EnvioDeMensagemTests"` → 43/43, `swift build` ok)
- Decisão: `ModeloDeRetomada.ligado` é `var` trocado no `iniciar()` do `ModeloDoApp` (não dá para capturar `self` no inicializador de propriedade) — custo: nenhum.
- Decisão: o enviador espera até 20 s o app do Claude estar aberto (logo depois da troca de conta ele está reabrindo), sem abri-lo — custo: a contagem pode levar até 20 s a mais para terminar.
- Decisão: falhou ao achar ou apertar o `Enviar` depois de escrever → apaga o texto que o Inari pôs no campo — custo: nenhum.
- Tarefa 3: feita (onda 2, commit 20659ed, `swift build` ok, `swift test --filter "RetomadaPorCotaTests|EnvioDeMensagemTests|AjustesDoInariTests"` → verde)
- Tarefa 4: feita (adiantada na onda 2, arquivos disjuntos, commit f5d0360)
- Revisão final (orquestracao:revisor): corrigir antes — 4 Importantes. Consertados num commit, cada um com teste vermelho→verde no núcleo (`swift test --filter RetomadaPorCotaTests` → 18/18; `swift test` → 806/806; `swift build` ok):
  - I1: antes de cada envio, o fim da transcrição (`transcript_path` guardado na parada) tem de terminar no erro `rate_limit`; sem transcrição legível, não manda.
  - I2: campo e botão procurados só dentro da única `AXWebArea` com a URL da sessão, exigindo um só campo `Prompt`.
  - I3: freio do laço — parada até 15 min depois de uma retomada automática não usa o gatilho da leitura; `retomadas` vai ao disco (`EstadoDaRetomada`, lê o formato antigo).
  - I4: `ocupado` — com o Claude na frente e tecla há menos de 5 s, espera até 30 s; confere de novo antes de escrever.
  - Menores feitos: uma vez por `sessaoDoApp`; campo limpo se ainda tiver só o nosso texto; "Retomando…" durante o envio; desligado não registra; concordância no resultado.
- Decisão: sem transcrição legível a sessão não recebe a mensagem — custo se errado: uma sessão parada fica sem retomar (o cartão diz "sem retomar: abra e mande continuar").
- Decisão: o "já seguia" vem só da transcrição (não guardo eventos durante o envio) — ela é conferida logo antes de cada envio, o que cobre também o Inari fechado — custo: nenhum medido.
- Menor (adiado): voltar à conversa de antes uma vez por lote, não por sessão (a tela passa por cada conversa).
- Menor (adiado): conferir a permissão de Acessibilidade antes de abrir a contagem.
- Menor (adiado): log em disco das falhas de envio; carga da varredura AX em árvores grandes; medir `/api/oauth/usage` numa parada real.
- Prova no app (04/12 23:15–23:18, build 17896f8 + injeção de `StopFailure` falso com transcrição de prova e `resets 11:17pm`): parada gravada com transcrição; às 23:18:00 a ilha abriu "A cota voltou · Retomando 1 sessão em 30 s · Cancelar"; às 23:18:30 a mensagem chegou à sessão da dona e `retomadas` foi gravado.
- Decisão: deep link aberto com `OpenConfiguration.activates = false` — `open(_:)` ativa o app por padrão, e a captura do fim da prova mostrava o Claude na frente — custo se errado: nenhum (sem a ativação o link ainda abre a conversa). Não medido com outro app na frente, para não tirar o foco do operador.
