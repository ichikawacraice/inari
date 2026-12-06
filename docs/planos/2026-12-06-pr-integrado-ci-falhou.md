# INA-F93 · PR integrado e CI que falhou — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa o comportamento (transição entre duas leituras → reação uma vez; primeira leitura não dispara) e a arte já existe; a única escolha técnica está em "Decisões assumidas".

**Objetivo:** as cenas `pr-mergeado` e `testes-falharam` (arte v1.8) passam a tocar quando um PR do operador é integrado ou o CI de um PR aberto dele passa a falhar.
**Arquitetura:** as notificações do GitHub não trazem estado de merge nem de CI, então o Inari faz, a cada leitura, uma consulta GraphQL pelo `gh` com os PRs do operador (abertos com o estado do CI do último commit; integrados recentes). O núcleo compara o retrato com o da leitura anterior (`VigiaDePRs`) e devolve eventos; o `ModeloDoGitHub` repassa ao humor.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f93-pr-integrado-ci-falhou` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Identificadores em português sem acento; textos de interface PT-BR (este item não tem texto novo).
- O token nunca passa pelo Inari: só o `gh` fala com a API (`RodadorDeGh`).
- Nunca confiar na resposta: JSON malformado vira `nil` (sem eventos), nunca crash.

## Foco de revisão
- Primeira leitura ao abrir (ou ao religar, ou depois de `semGh`/`deslogado`) não dispara nada por estado antigo.
- PR que continua integrado nas leituras seguintes não toca de novo.
- CI que continua falhando não toca de novo; falhou → pendente (push novo) → falhou toca outra vez.
- PR que aparece pela primeira vez já falhando (entrou na janela dos 30 mais recentes) não toca.
- Leitura de PRs que falha (`nil`) não apaga o retrato anterior: a seguinte compara com o último bom.

## Decisões assumidas
- *Assumida, a confirmar:* "PR acompanhado" = PR de autoria da conta do `gh` (o `viewer`), os 30 abertos atualizados por último e os 10 integrados atualizados por último. Custo se errado: PR de outra pessoa não dispara; ampliar é trocar a consulta.
- *Assumida, a confirmar:* uma consulta GraphQL a mais por ciclo (o ciclo é ≥ 60 s; ~60 pontos/h de 5 000). Sem ETag no GraphQL.
- *Assumida, a confirmar:* integrado conta só quando a leitura anterior viu o PR aberto. PR aberto e integrado dentro de um mesmo ciclo (< 60 s) não toca.
- CI falhou = `statusCheckRollup.state` `FAILURE` ou `ERROR`; `SUCCESS` passou; `PENDING`/`EXPECTED` pendente; `null` nenhum.
- Dois eventos na mesma leitura: um de cada tipo no máximo, CI falhou antes de PR integrado (a última cena vence no humor).

## Mapa de arquivos
- Criar `Sources/InariNucleo/PRsDoGitHub.swift`: tipos, interpretação do JSON, `VigiaDePRs`, `LeitorDePRs`.
- Criar `Tests/InariNucleoTests/PRsDoGitHubTests.swift`.
- Mudar `Sources/InariNucleo/Reacao.swift` (~linha 548): dois eventos no humor.
- Mudar `Tests/InariNucleoTests/HumorComEventosTests.swift` (lista `casos`).
- Mudar `Sources/Inari/ModeloDoGitHub.swift`: lê PRs no laço e chama `aoEventoDePR`.
- Mudar `Sources/Inari/ReacoesAosEventos.swift`: liga `aoEventoDePR` ao humor.
- Mudar `docs/raposinha/biblia.md` (~linha 286) e `docs/raposinha/pedidos-de-arte.md` (~linha 464): tirar o "sem gatilho ainda" e pôr as duas linhas na tabela.

## Tarefas

### Tarefa 1: núcleo — retrato, vigia e leitor de PRs

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/PRsDoGitHub.swift`
- Teste: `Tests/InariNucleoTests/PRsDoGitHubTests.swift`

**Interfaces:**
- Produz:
  - `public enum CIDoPR: Sendable, Equatable { case passou, falhou, pendente, nenhum }`
  - `public enum SituacaoDoPR: Sendable, Equatable { case aberto(CIDoPR), integrado }`
  - `public struct RetratoDosPRs: Sendable, Equatable { public var situacoes: [String: SituacaoDoPR]; public init(_ situacoes: [String: SituacaoDoPR]) }` (chave = `id` do nó GraphQL)
  - `public enum EventoDePR: Sendable, Equatable { case ciFalhou, prIntegrado }`
  - `public func retratoDosPRs(deJSON dados: Data) -> RetratoDosPRs?` — `nil` se não houver `data.viewer`; PR sem `id` é ignorado. Integrado vence se o mesmo id vier nas duas listas.
  - `public struct VigiaDePRs: Sendable { public init(); public mutating func ver(_ agora: RetratoDosPRs) -> [EventoDePR]; public mutating func esquecer() }`
  - `public actor LeitorDePRs { public init(rodador: (any RodadorDeGh)?); public func ler() async -> RetratoDosPRs? }` — roda `["api", "graphql", "-f", "query=\(consulta)"]`; sem rodador, `nil` da execução ou status ≠ 0 → `nil`.
  - Consulta (estática, `static let consulta`):
    ```graphql
    query { viewer {
      abertos: pullRequests(states: OPEN, first: 30, orderBy: {field: UPDATED_AT, direction: DESC}) {
        nodes { id commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } } }
      integrados: pullRequests(states: MERGED, first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
        nodes { id } }
    } }
    ```

Regra do `ver` (anterior = último retrato visto, `nil` no começo e depois de `esquecer`): guarda `agora` como anterior e, se havia anterior, devolve
- `.ciFalhou` se algum id está `.aberto(.falhou)` agora e estava `.aberto(x)` antes com `x != .falhou`;
- `.prIntegrado` se algum id está `.integrado` agora e estava `.aberto(_)` antes;
nessa ordem, cada um no máximo uma vez.

- [ ] **Passo 1: testes que falham** em `@Suite struct PRsDoGitHubTests`:
  - `primeiraLeituraNaoDispara`: vigia novo, `ver(["a": .integrado, "b": .aberto(.falhou)])` → `[]`.
  - `abertoQueViraIntegradoDisparaUmaVez`: `["a": .aberto(.passou)]` → `[]`; `["a": .integrado]` → `[.prIntegrado]`; `["a": .integrado]` de novo → `[]`.
  - `ciQuePassaAFalharDisparaPorMudanca`: `.pendente` → `.falhou` dá `[.ciFalhou]`; `.falhou` → `.falhou` dá `[]`; → `.pendente` dá `[]`; → `.falhou` dá `[.ciFalhou]`.
  - `prNovoJaFalhandoNaoDispara`: anterior `["a": .aberto(.passou)]`, agora `["a": .aberto(.passou), "b": .aberto(.falhou)]` → `[]`.
  - `doisPRsDoMesmoTipoDisparamUmaVezEOsDoisTiposNaOrdem`: anterior `a,b,c` abertos `.passou`; agora `a,b .integrado` e `c .aberto(.falhou)` → `[.ciFalhou, .prIntegrado]`.
  - `esquecerVoltaAPrimeiraLeitura`: `["a": .aberto(.passou)]`, `esquecer()`, `["a": .integrado]` → `[]`.
  - `interpretaAsDuasListas`: JSON com abertos `p1` `SUCCESS`, `p2` `FAILURE`, `p3` `ERROR`, `p4` `PENDING`, `p5` `statusCheckRollup: null`, `p6` `commits.nodes` vazio, e integrado `m1` → situações `passou, falhou, falhou, pendente, nenhum, nenhum, integrado`.
  - `jsonSemViewerEhNil`: `{"errors":[{"message":"x"}]}` e `nao é json` → `nil`.
  - `leitorDevolveNilQuandoOGhFalha`: `RodadorFalso` (cópia privada do de `LeitorDoGitHubTests`) com `SaidaDeProcesso(status: 1, …)` → `nil`; sem rodador → `nil`.
  - `leitorChamaGraphql`: rodador com status 0 e o JSON do teste acima → retrato não nil; `chamadas.first?.prefix(3) == ["api", "graphql", "-f"]`.
- [ ] **Passo 2: ver falhar** — `swift test --filter PRsDoGitHubTests` → falha de compilação (tipos não existem).
- [ ] **Passo 3: implementar em `Sources/InariNucleo/PRsDoGitHub.swift`** — decodificação com `Decodable` opcional em cada nível (no padrão tolerante de `GitHub.swift`).
- [ ] **Passo 4: ver passar** — `swift test --filter PRsDoGitHubTests` + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: núcleo percebe PR integrado e CI que falhou entre duas leituras (INA-F93)`

### Tarefa 2: humor ganha os dois eventos

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (perto de `donaEntregou`, ~548)
- Teste: `Tests/InariNucleoTests/HumorComEventosTests.swift`

**Interfaces:**
- Produz: `public mutating func prIntegrado(em instante: Date)` → `evento(.prMergeado, …)`; `public mutating func ciFalhou(em instante: Date)` → `evento(.testesFalharam, …)`.

- [ ] **Passo 1: teste que falha** — acrescentar à lista `casos` de `eventosDoAppTocamASuaCena`: `("prIntegrado", { $0.prIntegrado(em: agora) }, .prMergeado)` e `("ciFalhou", { $0.ciFalhou(em: agora) }, .testesFalharam)`.
- [ ] **Passo 2: ver falhar** — `swift test --filter HumorComEventosTests` → erro de compilação.
- [ ] **Passo 3: implementar** as duas funções.
- [ ] **Passo 4: ver passar** — `swift test --filter HumorComEventosTests` + `swift build`.
- [ ] **Passo 5: commit** — `feat: humor toca pr-mergeado e testes-falharam (INA-F93)`

### Tarefa 3: app liga a leitura dos PRs ao humor + docs

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoGitHub.swift`, `Sources/Inari/ReacoesAosEventos.swift`, `docs/raposinha/biblia.md`, `docs/raposinha/pedidos-de-arte.md`

**Interfaces:**
- Consome: `LeitorDePRs`, `VigiaDePRs`, `EventoDePR`, `HumorDaRaposinha.prIntegrado(em:)`, `.ciFalhou(em:)`.
- Produz: `ModeloDoGitHub.aoEventoDePR: (EventoDePR) -> Void` (`@ObservationIgnored`, padrão `{ _ in }`).

- [ ] **Passo 1:** em `ModeloDoGitHub`: `@ObservationIgnored private var vigiaDePRs = VigiaDePRs()`. No laço de `comecar()`, um `LeitorDePRs` criado junto com o `LeitorDoGitHub` (mesmo `localizarGh()`), recriado junto quando `semGh`. Depois de `aplicar(leitura)`, se a leitura foi `.novidades` ou `.semMudanca`, `await leitorDePRs.ler()`; se veio retrato e não cancelou, `for e in vigiaDePRs.ver(retrato) { aoEventoDePR(e) }`. Em `desligar()` e no caso `.semGh, .deslogado` de `aplicar`, `vigiaDePRs.esquecer()`.
- [ ] **Passo 2:** em `ligarReacoesAosEventos()`: `github.aoEventoDePR = { [weak self] evento in switch evento { case .prIntegrado: self?.humor.prIntegrado(em: Date()); case .ciFalhou: self?.humor.ciFalhou(em: Date()) } }`; atualizar o comentário do arquivo (GitHub entra na lista).
- [ ] **Passo 3: docs** — `biblia.md`: duas linhas na tabela de eventos (`PR do operador integrado entre duas leituras do GitHub (não na primeira)` → `pr-mergeado`; `CI de um PR aberto do operador passa a falhar (de novo só depois de sair de falhou)` → `testes-falharam`) e trocar o parágrafo "Com arte e sem gatilho ainda…" por uma frase dizendo como o Inari percebe (consulta GraphQL pelo `gh` a cada ciclo, PRs de autoria da conta, INA-F93). `pedidos-de-arte.md` ~464: "sem gatilho ainda" → "gatilho em INA-F93".
- [ ] **Passo 4: verificar** — `swift build` + `swift test` (suíte inteira < 1 min) → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: Inari lê os PRs do operador e a raposinha reage a merge e CI falho (INA-F93)`

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3

## Andamento
- Pré-voo: Tarefa 3 consome as interfaces das 1 e 2, batem com o plano.
- Decisão: Tarefa 2 e a ligação/docs da Tarefa 3 feitas pela coordenadora (poucas linhas); Tarefa 1 pelo executor — mandar custava mais que fazer.
- Decisão: no laço, os PRs só são lidos quando a leitura das notificações respondeu (`.novidades`/`.semMudanca`); `semGh`/`deslogado`/desligar esquecem o retrato — sem `gh` ou sem login não faz sentido a segunda chamada.
- Medido (06/12): a consulta real pelo `gh` devolve 30 abertos e 10 integrados; os 30 abertos estão em repositórios sem CI (`statusCheckRollup` nulo) e o PR #106 do inari tem 0 checks. Logo, hoje "CI falhou" só toca em repositório com CI; "PR integrado" toca nos merges do inari.
- Autorrevisão: limpa. Ressalva: o vermelho da Tarefa 2 não foi visto (implementei antes de rodar, para não quebrar a compilação do executor em paralelo); o teste falharia por membro inexistente.
