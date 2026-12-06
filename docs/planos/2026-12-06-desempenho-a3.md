# INA-F88 · Auditoria A3 (desempenho e energia) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — a auditoria já fixa o problema e a correção de cada achado; o plano só escolhe os localizados.

**Objetivo:** corrigir os custos confirmados da auditoria A3 do Codex (`docs/auditorias/2026-12-06-desempenho.md`, comitado pela INA-F86), medindo antes e depois.
**Arquitetura:** mudanças locais: o player da raposinha para com a janela encoberta ou com "Reduzir movimento" e reaproveita as imagens entre voltas; o leitor de sessões do app troca a busca P × S de transcritos por um índice; dois menores baratos (modo reunião sem polling com a detecção desligada, closure das Configurações sem ciclo).
**Stack:** Swift 6, SwiftPM, SwiftUI/AppKit, swift-testing.
**Branch:** `f88-desempenho` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Não tocar em `GuardaRoupa.swift`, `Roteiro.swift` nem nos testes deles (área da INA-F85).
- Textos da interface em PT-BR; identificadores em português sem acento.
- A bancada `Tests/InariNucleoTests/BancadaF88Tests.swift` é só para medir: não vai no PR.

## Medido antes (06/12, máquina do operador)
- Achado 5: `~/.claude/projects` tem 968 pastas e o app tem 138 sessões vivas com `cliSessionId` → 134.691 `stat` por leitura, ~1,6 s (Python, `os.stat`), a cada 15 s e a cada evento do kit.
- Achado 8: a caixa (`~/Library/Application Support/Inari/caixa`) tem 8 arquivos, 32 KB.
- Bancada Swift (`BANCADA_F88=1 swift test --filter BancadaF88Tests`, 3 voltas, máquina com ~12 `swift test` de outras sessões): `pasta.ler` 15,6 s / 2,4 s / 1,7 s; `leitor.ler` 61 s / 11,8 s / 6,6 s; `relerAppEAusente` 7 ms; `montarPainel` 170 / 126 / 24 ms (hoje no ator principal).

## Foco de revisão
- Raposinha dormindo com a janela encoberta: nenhum quadro novo; ao voltar à vista, o laço segue **sem** repetir a entrada (bocejo).
- Ligar "Reduzir movimento" no meio do laço `dormindo`: o quadro para na pose parada na hora.
- Reação finita (comemoração) com a janela encoberta: termina (o humor anda), não fica presa até a janela voltar.
- Sessão nova cujo transcrito aparece depois da primeira leitura: o índice a acha na leitura seguinte (`rodando` correto).
- Transcrito com turno aberto e cauda inalterada: não relê os 256 KiB.

## Decisões assumidas
- Encoberta = `NSWindow.occlusionState` sem `.visible` (a mesma regra do `VistaDoCorpo`). Encoberta, a reação toca como em "Reduzir movimento" (pose parada; finita termina em 1,5 s). *assumida, a confirmar* — custo se errado: uma comemoração que acontece com a ilha encoberta não é vista inteira ao voltar (já não era vista: tocava sem ninguém ver).
- Ao voltar à vista, o laço recomeça do ciclo (sem a entrada). *assumida, a confirmar*.
- WebP: em vez de cache global com orçamento, o tocador grava os quadros da segunda volta (até 48 quadros) e repete da memória nas seguintes. Só a fala `v13-fala.webp` (5 quadros de 320 px) repete voltas hoje.

### Tarefa 1: Tocador reaproveita os quadros entre voltas (achado 3)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/TocadorDeReacao.swift`
- Teste: `Tests/InariNucleoTests/TocadorDeReacaoTests.swift` (criar se não existir)

**Interfaces:**
- Produz: `TocadorDeReacao.Aberta.semEntrada() -> Aberta` (público: mesma fonte, `quadros` = `reabrir()` ou os atuais se nil); `TocadorDeReacao.tocar(_:mostrar:)` mesma assinatura.

- [x] **Passo 1: teste que falha** — `lacoReabreUmaVezSo`: uma `Aberta` de laço com `reabrir` que conta chamadas e devolve uma fonte falsa de 3 quadros; tocar e cancelar depois de 4 voltas → `#expect(reaberturas == 1)` e as imagens da volta 3 são as mesmas instâncias (`===`) da volta 2.
- [x] **Passo 2: ver falhar** — `swift test --filter TocadorDeReacaoTests` → FAIL (reaberturas == 3).
- [x] **Passo 3: implementar** — a volta que vem de `reabrir()` grava `(imagem, duracao)` mostrados se a fonte tiver ≤ `limiteDeQuadrosGravados = 48`; as voltas seguintes tocam uma fonte privada sobre o gravado, sem pular `trecho.lowerBound`. `semEntrada()`: `Aberta` com `quadros: reabrir() ?? quadros`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.

### Tarefa 2: Raposinha para encoberta ou com "Reduzir movimento"; medida da cabeça em cache (achados 1, 2, 4)

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/Raposinha/ObservadorDeOclusao.swift` — `NSViewRepresentable` que publica `occlusionState.contains(.visible)` da janela num `Binding<Bool>`.
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`

- [x] **Passo 1** — `@State visivel = true`; `.background(ObservadorDeOclusao(visivel: $visivel))`; `parado = reduzirMovimento || !visivel`. `IdDoToque` ganha `parado`; `tocar` usa `parado` para a pose parada e para pular `mover`. Task do diretor: `id` com `parado`, só dirige se `!parado`. De encoberta para visível: o próximo `tocar` de laço usa `aberta.semEntrada()`.
- [x] **Passo 2** — `CacheDeImagens.medida(de:)`: `MedidaDaCabeca` por `ObjectIdentifier(quadro)` (guardando o quadro, limite 64); `mostrar` usa o cache.
- [x] **Passo 3** — `swift build` + `swift test --filter Raposinha`.
- [x] **Passo 4: prova no app** — raposinha solta dormindo (relógio acelerado), coberta × descoberta, CPU do Inari por `top` antes e depois.

### Tarefa 3: Índice dos transcritos no leitor de sessões (achado 5)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/SessoesDoAppClaude.swift:60-76`
- Teste: `Tests/InariNucleoTests/SessoesDoAppClaudeTests.swift`

- [x] **Passo 1: teste** — `transcritoQueApareceDepoisEntraNaLeituraSeguinte`: leitura 1 sem o `.jsonl`; grava o transcrito com turno aberto; leitura 2 → `rodando == true`.
- [x] **Passo 2: implementar** — índice `[cli: URL]` montado listando as subpastas de `transcritos` uma vez; remonta quando falta um cli vivo, no máximo a cada `remontagemMinima = 60 s` (sempre na primeira e quando um caminho do índice sumiu). Cauda em `CacheDeArquivos<Bool>` por caminho, data e tamanho.
- [x] **Passo 3** — `swift test --filter SessoesDoAppClaudeTests` + `swift build`; bancada antes/depois.

### Tarefa 4: Menores baratos (achados 12 e 15)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoApp.swift` (laço `leituraDaReuniao`), `Sources/Inari/AppInari.swift:77-82`

- [x] **Passo 1** — reunião: sem `ajustes.reuniaoAutomatica` ou sem `LeitorDeReuniao.disponivel`, não chama `LeitorDeReuniao.ler()`; aplica `SinaisDeReuniao()`.
- [x] **Passo 2** — Configurações: a closure chama `self?.configuracoes?.abrir()` em vez de capturar `janela`.
- [x] **Passo 3** — `swift build`.

### Tarefa 5: Sessões sem leituras sobrepostas e painel montado fora do ator principal (achados 6 e 7)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeSessoes.swift`

- [x] **Passo 1** — `montarPainel(leitura, agora:)` roda na task destacada de `recarregar`/`recarregarApp`; `aplicar` recebe o painel pronto.
- [x] **Passo 2** — uma leitura completa por vez: evento com leitura completa em voo marca `completaPendente` e a leitura roda de novo uma vez ao terminar a atual (em vez de lançar outra em paralelo).
- [x] **Passo 3** — `swift build` + `swift test --filter Sessoes`.

## Ondas
Onda 1: Tarefas 1, 3, 4, 5 · Onda 2: Tarefa 2

## Andamento
- Tarefa 1: feita (onda 1, `TocadorDeReacaoTests` 19 ✔; vermelho visto: `semEntrada` inexistente).
- Tarefa 3: feita (onda 1, executor; `SessoesDoAppClaudeTests` 10 ✔). Bancada sob a mesma carga, voltas 2–3: antes 3,7 / 4,1 s, depois 0,6 / 0,17 s.
- Decisão: o índice lê data e tamanho por `attributesOfItem`, não `URL.resourceValues` — a URL guardada no índice manteria a data em cache entre leituras — custo se errado: nenhum.
- Tarefa 4: feita (onda 1, `swift build`).
- Tarefa 5: feita (onda 1, `swift test --filter Sessoes` 35 ✔).
- Tarefa 2: feita (onda 2, `swift test --filter "Raposinha|Tocador"` 43 ✔). Prova no app **não medida**: as janelas são `.statusBar` em todos os espaços, só ficam encobertas com a tela apagada; apagar a tela trava a sessão (bloqueio imediato) com o operador ativo, e a INA-F89 provava o build dela no app.
- Gate: `swift test` 1168 ✔, `swift build`, `scripts/montar-app.sh` ✔.
- Não confirmado: achado 8 (caixa com 8 arquivos / 32 KB: reler a cada minuto é desprezível hoje).
- Menor (adiado): 9, 10, 11, 13, 14 — exigem rearmar relógios por prazo ou política de retenção; ficam como próximo.
