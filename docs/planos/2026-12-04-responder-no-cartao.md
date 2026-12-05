# Responder pela ilha no cartão "Esperando você" (INA-F56) — plano

Desenho: dispensado — o brief da orquestradora já decide o que construir (campo, Enter/Esc, botões rápidos, Codex fora, foco no clique).

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** o cartão "Esperando você" ganha um campo "Responder…" (e botões rápidos quando a pergunta tem opções claras) que manda o texto à sessão pela peça de envio da F47, sem roubar o foco do app do operador.
**Arquitetura:** o núcleo decide se o cartão aceita resposta, quais respostas rápidas oferecer, o texto de cada desfecho e serializa os envios (`EnvioEmSerie`). O app liga o campo ao `EnviadorDoClaude` (o mesmo da retomada, agora dentro do `EnvioEmSerie`) e mostra "Enviando…", "Enviado" ou o motivo da falha.
**Stack:** Swift 6, SwiftPM, SwiftUI/AppKit, swift-testing.
**Branch:** `f56-responder-no-cartao` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Reaproveitar `EnviaMensagem`/`EnviadorDoClaude` (F47); não refazer o envio.
- O campo só pega o teclado no clique (padrão do `CartaoDaCaixaView`: `onTapGesture` → `aoPedirTeclado()` → `campoComFoco = true`).
- Codex e sessões do CLI (sem `sessaoDoApp` `local_<uuid>`): sem campo — a F47 não envia para eles.

## Foco de revisão
- Duas respostas (ou retomada + resposta) ao mesmo tempo: o segundo envio só começa quando o primeiro termina → teste do `EnvioEmSerie` (Tarefa 1).
- Falha do envio (sem permissão, rascunho no Claude, operador digitando, não achou): o cartão fica, com o motivo, e o texto não se perde → `mensagemDoEnvio` (Tarefa 1) + prova real.
- Cartão do Codex ou de sessão sem `local_<uuid>`: nem campo nem botões rápidos → teste em `ModeloDeCartaoTests` (Tarefa 2).
- Pergunta "Quer A ou B?" não vira Sim/Não → teste em `RespostasRapidasTests` (Tarefa 2).
- Enter/Esc com o campo focado são do campo, não do cartão do topo (o `sendEvent` já ignora `NSText`) → prova real.

## Decisões assumidas
- *Assumida, a confirmar:* botões rápidos com envio direto no clique (protegidos pela trava `aceitaClique`). Opções: letras `A)`/`(A)`/`A.`/`A:` em linhas seguidas a partir de A (2 a 4) → botões `A`, `B`…; pergunta com `A` e `B` soltos e ` ou ` → `A`, `B`; pergunta com `(sim/não)` ou começando por verbo de sim/não (lista fixa) e sem ` ou ` → `Sim`, `Não`. Custo se errado: botões a mais ou a menos; o campo continua lá.
- *Assumida, a confirmar:* falha deixa o cartão com o motivo numa linha laranja e o texto no campo; só o sucesso tira o cartão ("Enviado").
- *Assumida, a confirmar:* Esc no campo limpa o texto e tira o foco do campo (a ilha segue aberta; outro Esc fecha e devolve o teclado, como hoje).

### Tarefa 1: núcleo do envio — série e mensagens

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/EnvioDeMensagem.swift`
- Teste: `Tests/InariNucleoTests/EnvioDeMensagemTests.swift`

**Interfaces:**
- Produz: `public final class EnvioEmSerie: EnviaMensagem` (`init(_ base: any EnviaMensagem)`; envia um por vez, na ordem de chegada); `public func mensagemDoEnvio(_ r: ResultadoDoEnvio) -> String?` (`nil` para `.enviou`).

- [ ] **Passo 1: testes** — `envioEmSerieNaoSobrepoe`: base falsa (actor) que conta envios simultâneos; duas chamadas concorrentes → máximo simultâneo 1. `mensagensDoEnvio`: `.enviou` → nil; `.semPermissao` → "Sem permissão de Acessibilidade: responda no app."; `.rascunho` → "Há um rascunho na sessão: responda no app."; `.ocupado` → "Você estava digitando no Claude: tente de novo."; `.naoAchou` → "Não achei a sessão no app: responda por lá."; `.sessaoInvalida` → "Esta sessão não aceita resposta pela ilha."
- [ ] **Passo 2: ver falhar** — `swift test --filter EnvioDeMensagemTests` → FAIL (símbolos ausentes)
- [ ] **Passo 3: implementar** — `EnvioEmSerie` com a `Task` anterior guardada sob `Mutex` (cada envio espera a anterior).
- [ ] **Passo 4: ver passar** + `swift build`

### Tarefa 2: o cartão aceita resposta e oferece respostas rápidas

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/RespostasRapidas.swift`, `Tests/InariNucleoTests/RespostasRapidasTests.swift`
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift` (campos novos + `case .sessaoParada`), `Sources/InariNucleo/Interacao.swift` (`Desfecho.enviado`)
- Teste: `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

**Interfaces:**
- Produz: `public func respostasRapidas(fala: String, pergunta: String?) -> [String]`; em `ModeloDeCartao`: `public var aceitaResposta = false`, `public var respostasRapidas: [String] = []`; `Desfecho.enviado` (rótulo "Enviado").

- [ ] **Passo 1: testes** — letras em linhas (`**A)** x`, `- B) y`, `(C) z`) + "Qual?" → `["A","B","C"]`; uma letra só → `[]`; "Vou de A ou B?" → `["A","B"]`; "Posso mergear?" → `["Sim","Não"]`; "Quer que eu faça X ou Y?" → `[]`; "Sigo (sim/não)?" → `["Sim","Não"]`; sem pergunta → `[]`. Cartão `.sessaoParada` Claude com `local_<uuid>` → `aceitaResposta`; Codex, sem `sessaoDoApp`, `local_abc` → falso e sem rápidas.
- [ ] **Passo 2: ver falhar** — `swift test --filter "RespostasRapidasTests|ModeloDeCartaoTests"`
- [ ] **Passo 3: implementar** — `aceitaResposta = p.produto == .claude && linkSeguroDaSessao(p.sessaoDoApp ?? "") != nil` (também no cartão sem fala); rápidas só quando aceita resposta.
- [ ] **Passo 4: ver passar** + `swift build`

### Tarefa 3: campo na tela e envio no modelo

**Risco:** não
**Depende de:** Tarefas 1, 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Ilha/IlhaView.swift`

**Interfaces:**
- Consome: Tarefas 1 e 2.
- Produz: `ModeloDoApp.responderNaSessao(_ p: Pendencia, texto: String, mudouEm: Date?) -> Bool`; `ModeloDoApp.envios: [UUID: EstadoDoEnvio]` com `enum EstadoDoEnvio { case enviando, falhou(String) }`.

- [ ] **Passo 1:** `ModeloDoApp`: `let enviador = EnvioEmSerie(EnviadorDoClaude())`, usado também pela `ModeloDeRetomada`. `responderNaSessao`: trava `aceitaClique`, texto limpo não vazio, um envio por cartão; marca `.enviando`; `await enviador.enviar`; `.enviou` → `caixa.decidido(p.id, .enviado)`, `agendarLimpeza()`, `coordenador.decidir(p.id, .semDecisao)`, humor `.aprovou`; senão `.falhou(mensagemDoEnvio(r)!)`.
- [ ] **Passo 2:** `CartaoView` (cartão normal, `aceitaResposta` e sem desfecho): botões rápidos (contorno) acima do campo; `TextField("Responder…", axis: .vertical)` `lineLimit(1...4)` no estilo do `CartaoDaCaixaView`, foco só no clique, `onSubmit` envia, `onExitCommand` limpa e tira o foco; desabilitado em `.enviando` ("Enviando…"); `.falhou` em laranja. No compacto o "Esperando você" segue linha única (sem campo).
- [ ] **Passo 3:** `swift build` + `swift test --filter "ModeloDeCartaoTests|EnvioDeMensagemTests|RespostasRapidasTests"`

### Tarefa 4: docs

**Risco:** não · **Depende de:** Tarefa 3
**Arquivos:** `docs/contratos.md` (seção "Responder pela ilha (INA-F56)"; menção ao `EnvioEmSerie` na F47)
- [ ] Escrever: quem tem o campo, por que o Codex não tem, foco, Enter/Esc, respostas rápidas, desfechos.

## Ondas
Onda 1: Tarefas 1, 2 · Onda 2: Tarefa 3 · Onda 3: Tarefa 4

## Andamento
- Tarefa 1: feita (onda 1, commit 6d9725f, `swift test --filter EnvioDeMensagemTests` → 8 passando)
- Tarefa 2: feita (onda 1, commit 2ebb03f, `swift test --filter "RespostasRapidasTests|ModeloDeCartaoTests"` → 42 passando)
- Decisão: o cartão fica segurado em "Enviando…" (`Caixa.segurar`/`soltar`) em vez de só um estado no modelo — o `UserPromptSubmit` da própria resposta tira a pendência da lista (`Coordenador.swift:66`) antes do envio terminar, e o "Enviado" nunca apareceria — custo se errado: nenhum além de duas funções na `Caixa`.
- Decisão: Tarefa 3 feita pela coordenadora (UI pequena, presa a detalhes de foco já lidos) — custo: nenhum.
- Tarefa 3: feita (commit abaixo, `swift test --filter "CaixaTests|…"` + `swift build`)
- Tarefa 4: feita (mesmo commit)
