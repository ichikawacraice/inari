# Aba Sessões: etapas, entregues, custo, uso do computador e ausente (INA-F60) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** o Inari mostra o que só o painel web do kit (`perguntas pagina`, porta 4747) mostrava — sessões com etapa, entregues, custo por item, uso do computador e o estado do modo ausente — lendo os mesmos arquivos de `~/.claude/ichikawa/`.
**Arquitetura:** três leitores puros no `InariNucleo` (arquivos do kit, montagem do painel, uso pelo `ps`), um modelo `@Observable` no app com vigia de pasta, e uma aba nova "Sessões" na ilha. O uso do computador é uma seção recolhida no fim da aba e só coleta enquanto está aberta e visível.
**Stack:** Swift 6, SwiftPM, SwiftUI, macOS 15+.
**Branch:** `f60-painel-no-inari` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Desenho

- **Uma aba, não três.** Ícone `list.bullet.rectangle`, rótulo "Sessões", entre Perguntas e Música. Só aparece com `<raiz>/itens/` existente (como Perguntas com `perguntas/`).
- **Topo da aba:** linha do ausente ("Ausente ligado · desde 21:15" em laranja, ou "Ausente desligado" em cinza) e os números "N em andamento · M entregues em 30 dias". Status do app velho (> 3 min) ou ausente: uma linha cinza "Sem o status do app: abra uma sessão do Claude com a barra".
- **Sessões, por projeto** (rótulo = sigla, ordem do mais urgente): cartão por item vivo com `INA-F60`, título, selo do estado, esteira de 5 passos (planejamento · execução · revisão · PR · entregue, com ✓ / ● / ○ — forma, não só cor), "Esperando você em INA-Q12", motivo da parada, PR e última atividade. Toque no cartão abre o detalhe: Feito/Falta da dona, tempo por etapa, total e custo. Botão "Abrir sessão" com o `link` `claude://` do app. Itens sem dona: uma linha recolhida "Na fila · sem dona (N)". Sessões sem item rodando: uma linha cada.
- **Entregues:** os dos últimos 30 dias, do mais recente; 10 visíveis e "Ver mais (N)". Cartão: rótulo, título, desfecho, quando (SP), PR; toque abre resultado, medido, não medido, próximos e custo.
- **Uso do computador:** seção recolhida no fim da aba ("Uso do computador · CPU 34% · memória 21,3 GB de 36 GB"). Aberta: até 8 grupos (sessão do Claude pelo título, App Claude, Docker, apps, Sistema, Inari), barra proporcional, CPU %, memória, o que está rodando (teste, build, dev server…) e há quanto tempo. Coleta a cada 5 s só com a ilha aberta, na aba Sessões, com a seção aberta.
- **Ausente:** a barra do mod já liga e desliga (`plugins/barra`, botão `◌ Ficar ausente` / `↩ Estou de volta`); aqui só o estado.

## Restrições globais

- Não muda nenhum arquivo em `~/.claude/ichikawa/`: a aba só lê.
- Raiz do kit: `raizDoKit()` de `PerguntasDoKit.swift` (respeita `ICHIKAWA_HOME`).
- Textos da interface em PT-BR; identificadores em português sem acento.
- Horários em São Paulo (`America/Sao_Paulo`), `HH:mm`; com outro dia, `dd/MM HH:mm`.
- Arquivo JSON acima de 256 KiB ou ilegível fica de fora sem derrubar a leitura (padrão de `PastaDePerguntas.lerJSON`).
- Nada de laço sem evento na thread principal: leitura de disco e `ps` fora dela (padrão de `ModeloDePerguntas.recarregar`).
- Mudança em `IlhaView.swift`, `EstadoDaIlha.swift` e `ModeloDoApp.swift` pequena (outras donas mexem neles).

## Foco de revisão

- Pasta `itens/` com ~800 arquivos (Izanagi): a releitura só reabre o JSON que mudou (cache por data+tamanho) → teste em T1.
- O `item.sessao` gravado não bate com o id do app, mas há sessão aberta do mesmo projeto com título `INA-F60 · …`: vale ela → teste em T2.
- `sessoes-do-app.json` com mais de 3 min: nada vira "parada" (sem status fresco, o estado sai só da etapa) → teste em T2.
- Processo com `CLAUDE_CODE_HOST_SESSION_ID` no ambiente: só o id sai do `ps -E`; o resto do ambiente (tokens) nunca é guardado → teste em T3.
- Etapa que volta (execução → revisão → execução) soma no tempo da etapa → teste em T2.

## Decisões assumidas

- *Assumida, a confirmar:* uma aba "Sessões" com o uso recolhido no fim, em vez de abas separadas para Sessões e Uso. Custo se errado: mover a seção para uma aba própria (só a view).
- *Assumida, a confirmar:* ausente só mostrado; o interruptor fica na barra do mod, que já o tem. Custo se errado: um botão que roda `perguntas ausente on|off`.
- *Assumida, a confirmar:* a regra de estado do item (`sessoes.mjs`) e a coleta do uso (`uso.mjs`) são portadas para Swift, porque o pedido ao ichikawa-plugins tira a página e o que é só dela, e o CLI não tem `--json` para sessões nem para uso. Custo se errado: duas cópias da regra se o kit mantiver as suas. Registrada em ADR.
- *Assumida, a confirmar:* não grava `sessoes-procuradas.json` (era a página pedindo à barra as donas arquivadas). Dona arquivada sem entrega aparece como "parada" pelo motivo "A sessão dona não está aberta no app".

## Tarefas

### Tarefa 1: leitura dos arquivos do kit

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/ItensDoKit.swift`
- Teste: `Tests/InariNucleoTests/ItensDoKitTests.swift`

**Interfaces:**
- Consome: `raizDoKit`, `siglaDoProjeto`, `PastaDePerguntas` (abertas), `JSONOrdenado` (já existem).
- Produz (todos `public`, `Sendable, Equatable`):
  - `struct MarcoDeEtapa { etapa: String; em: Date }`
  - `struct AndamentoDoItem { feito: String?; falta: String?; em: Date? }` (nil se feito e falta vazios)
  - `struct EntregaDoItem { desfecho: String; resultado: String?; medido: String?; naoMedido: String?; proximos: [String]; em: Date? }`
  - `struct ItemDoKit: Identifiable { id: String /* "projeto/F60" */; projeto: String; numero: String /* "F60" */; sigla: String; rotulo: String /* "INA-F60" */; titulo: String; etapa: String?; sessao: String?; pr: Int?; historico: [MarcoDeEtapa]; criadoEm: Date?; atualizadoEm: Date?; andamento: AndamentoDoItem?; entrega: EntregaDoItem? }`
  - `struct CustoDoItem { equivalente: Double; chamadas: Int; compactacoes: Int; contextoMax: Int }` (campos ausentes = 0)
  - `struct SessaoDoApp { id: String; titulo: String; projeto: String?; arquivada: Bool; rodando: Bool; pr: Int?; prEstado: String?; ultimaAtividade: Date?; link: URL? }`
  - `struct SessoesDoApp { lidoEm: Date?; sessoes: [SessaoDoApp] }`
  - `struct ModoAusente { ligado: Bool; desde: Date?; ate: Date?; por: String? }`
  - `struct LeituraDoKit { itens: [ItemDoKit]; custos: [String: CustoDoItem] /* chave ItemDoKit.id */; app: SessoesDoApp; ausente: ModoAusente?; perguntas: [PerguntaDoKit] /* abertas */; projetos: [String] }`
  - `func projetoDaPasta(_ cwd: String?) -> String?` — `…/.claude/worktrees/<n>` conta como o repo; senão o último componente; sem barra final.
  - `struct PastaDeItens { init(raiz: URL); var existe: Bool /* <raiz>/itens é pasta */; func ler() -> LeituraDoKit }`

Formatos (não mudar): `itens/<projeto>/F<n>.json` (campos acima; `historico[].{etapa,em}`, `andamento.{feito,falta,em}`, `entrega.{desfecho,resultado,medido,naoMedido,proximos[],em}`); `custo/<projeto>/F<n>.json` → `totais.{equivalente,chamadas,compactacoes,contextoMax}`; `sessoes-do-app.json` → `{lidoEm, sessoes:[{sessionId,title,cwd,originCwd,isArchived,isRunning,prNumber,prState,lastActivityAt,link}]}` (projeto = `projetoDaPasta(originCwd ?? cwd)`; `link` só se casar `^claude://[\w./-]+$`; sem `sessionId` fica de fora; título ausente = id); `ausente.json` → `{ligado, desde, ate, por}` (datas ISO com fuso, ex. `2026-12-04T00:07:33-03:00`). Projetos = nomes de pasta válidos em `itens/` (mesma validação de `PastaDePerguntas.nomeDePastaValido`). Só `F<dígitos>.json`; a subpasta `arquivo/` não entra. Cache de leitura por caminho+data+tamanho para itens e custos (como `CacheDeLeitura`, genérico ou um segundo cache).

- [ ] **Passo 1: testes que falham** (pasta temporária como em `PerguntasDoKitTests`):
  - `leItensDeTodosOsProjetosComSigla`: `itens/inari/F60.json` e `itens/Izanagi/F7.json` + `siglas.json {"inari":"INA"}` → 2 itens; o de inari com `rotulo == "INA-F60"`, `etapa == "planejamento"`, `historico.count == 1`; o de Izanagi com `sigla == "IZA"`.
  - `ignoraArquivoInvalidoEArquivados`: `F1.json` com `{` quebrado, `Q1.json`, `arquivo/F2.json` → nenhum item, sem crash.
  - `leEntregaEAndamento`: item com `entrega.desfecho == "entregue"`, `proximos` com 1 texto, `andamento.feito == "x"`.
  - `leCustoPeloItem`: `custo/inari/F60.json` com `totais.equivalente 926667.9, chamadas 48, contextoMax 155602` → `custos["inari/F60"]?.chamadas == 48`, `compactacoes == 0` quando ausente.
  - `leSessoesDoApp`: `lidoEm` lido; sessão sem `sessionId` fora; `projeto == "inari"` com `cwd` em `/x/inari/.claude/worktrees/abc`; `link` `javascript:x` vira nil.
  - `leAusente`: ligado com `desde` → `ligado == true`, `desde` não nil; arquivo ausente → `ausente == nil`.
  - `naoRelêArquivoQueNaoMudou`: ler duas vezes; reescrever um item com outro título e `modificationDate` adiantada → só ele muda (prova o cache pela data).
- [ ] **Passo 2: ver falhar** — `swift test --filter ItensDoKitTests` → FAIL, `PastaDeItens` não existe.
- [ ] **Passo 3: implementar** `ItensDoKit.swift` com as interfaces acima.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: lê itens, custo, sessões do app e ausente do kit (INA-F60)`

### Tarefa 2: montagem do painel (regra de `sessoes.mjs`)

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/PainelDeSessoes.swift`
- Teste: `Tests/InariNucleoTests/PainelDeSessoesTests.swift`

**Interfaces:**
- Consome: tipos da Tarefa 1.
- Produz (`public`):
  - `enum EstadoDaSessao: String, CaseIterable, Sendable { case esperando, parada, noPR = "no-pr", revisando, trabalhando, faltaFechar = "falta-fechar"; var rotulo: String }` — a ordem dos `case` é a urgência. Rótulos: "esperando você", "parada", "no PR", "em revisão", "trabalhando", "falta fechar".
  - `enum PassoNaEsteira: Sendable, Equatable { case feito, agora, falta }`; `struct EtapaNaEsteira: Sendable, Equatable { nome: String; passo: PassoNaEsteira }`
  - `func esteira(_ etapa: String?) -> [EtapaNaEsteira]` — nomes "planejamento","execução","revisão","PR","entregue"; posição: planejamento 0, execucao 1, revisao 2, pr 3, outro/nil 0.
  - `func duracaoLegivel(_ segundos: TimeInterval) -> String` — "menos de 1 min", "7 min", "1 h", "1 h 5 min", "1 d", "1 d 2 h".
  - `struct TempoDeEtapa: Sendable, Equatable { etapa: String; segundos: TimeInterval; atual: Bool }`; `struct TemposDoItem: Sendable, Equatable { etapas: [TempoDeEtapa]; total: TimeInterval?; semRegistro: Bool }`
  - `func temposDasEtapas(_ item: ItemDoKit, agora: Date) -> TemposDoItem` — só marcos de planejamento/execucao/revisao/pr; cada marco dura até o próximo (o último até `agora`); a etapa que volta soma; `etapas` na ordem planejamento→pr; `total` desde o menor entre `criadoEm` e o primeiro marco; sem marcos: `semRegistro`.
  - `func estadoDoItem(_ item: ItemDoKit, sessao: SessaoDoApp?, perguntas: [PerguntaDoKit], fresca: Bool, agora: Date) -> (estado: EstadoDaSessao?, motivo: String?)` — `nil` = sem dona. Regras, a primeira que casa: perguntas → esperando; sem `item.sessao` → nil; se `fresca`: arquivada com `prEstado == "MERGED"` → faltaFechar "A dona foi arquivada com o PR #N mergeado, sem gravar a entrega."; arquivada → parada "A dona foi arquivada sem gravar a entrega."; sem sessão → parada "A sessão dona não está aberta no app."; não rodando e quieta há mais de 30 min → parada "Sem movimento: a dona terminou o turno sem entregar."; depois etapa `pr` → noPR, `revisao` → revisando, senão trabalhando.
  - `struct CartaoDeSessao: Sendable, Equatable, Identifiable { id: String /* item.id */; item: ItemDoKit; estado: EstadoDaSessao; motivo: String?; rodando: Bool; pr: Int?; prEstado: String?; ultimaAtividade: Date?; link: URL?; perguntas: [PerguntaDoKit]; esteira: [EtapaNaEsteira]; tempos: TemposDoItem; custo: CustoDoItem? }`
  - `struct GrupoDeSessoes: Sendable, Equatable, Identifiable { id: String /* projeto */; projeto: String; sigla: String; sessoes: [CartaoDeSessao]; fila: [ItemDoKit]; outras: [SessaoDoApp] }`
  - `struct PainelDeSessoes: Sendable, Equatable { grupos: [GrupoDeSessoes]; entregues: [ItemDoKit]; emAndamento: Int; fresca: Bool; lidoEm: Date?; ausente: ModoAusente?; static let vazio }`
  - `func montarPainel(_ leitura: LeituraDoKit, agora: Date) -> PainelDeSessoes`
  - `func abreviarTokens(_ n: Double) -> String` — ≥ 1 M: "50,5 M" (1 casa, vírgula); senão "850k" (arredonda, separador de milhar com ponto).
  - `func textoDoCusto(_ c: CustoDoItem) -> String` — "926k tokens-equivalentes · 48 chamadas · 0 compactações · contexto máx. 156k".
- Regras de `montarPainel`: fresca = `lidoEm` até 180 s antes de `agora`. Entregue = item com `entrega` cuja data (`entrega.em ?? atualizadoEm`) está nos últimos 30 dias → `entregues`, do mais recente; senão, item com etapa fora de `feito|parado|descartado` → vivo. Sessão do item: a do id gravado se não arquivada; senão a sessão não arquivada do mesmo projeto cujo título começa por `<SIGLA>-<numero>` seguido de não-dígito (sem diferença de caixa); senão a gravada. Perguntas do item: abertas do mesmo projeto com `item` igual ao número (aceita `F60` e `INA-F60`) ou `sessao` igual à do item. `rodando = fresca && sessao.rodando`. `pr = item.pr ?? sessao.pr`; `prEstado` só se `sessao.pr == pr`. Sem dona → `fila`. `outras` = sessões do app não arquivadas, de projeto conhecido, que não são dona de nenhum item vivo. Ordem: cartões por urgência e depois número; fila por número; outras por última atividade desc; grupos pelo cartão mais urgente (grupo só com outras/fila vai para o fim), empate pelo nome. `emAndamento` = cartões fora de `faltaFechar`.

- [ ] **Passo 1: testes que falham:**
  - `esteiraMarcaFeitoAgoraFalta`: `esteira("revisao").map(\.passo) == [.feito,.feito,.agora,.falta,.falta]`.
  - `duracaoLegivelArredondaParaBaixo`: 30 s → "menos de 1 min"; 3900 s → "1 h 5 min"; 93600 s → "1 d 2 h".
  - `etapaQueVoltaSoma`: marcos execucao 0, revisao +10 min, execucao +15 min, agora +20 min → execução 15 min (`atual`), revisão 5 min.
  - `perguntaAbertaVenceTudo`: item com sessão parada e pergunta do item → `.esperando`.
  - `donaArquivadaComPRMergeadoFaltaFechar`.
  - `semStatusFrescoNaoPara`: sessão ausente, `lidoEm` há 10 min, etapa `pr` → `.noPR`.
  - `quietaHaMaisDe30MinPara`: fresca, não rodando, última atividade há 31 min → `.parada`.
  - `achaDonaPeloTitulo`: `item.sessao` desconhecido; sessão do app `INA-F60 · x` do projeto inari → cartão usa o `link` dela e `INA-F600 · y` não casa.
  - `entreguesDosUltimos30DiasDoMaisRecente`: entregas há 1 d, 3 d e 40 d → `entregues` com as duas primeiras, a de 1 d primeiro; nenhuma vira cartão.
  - `semDonaVaiParaFila` e `grupoMaisUrgenteSobe` (grupo B com esperando acima do grupo A só com trabalhando).
  - `custoAbreviado`: `abreviarTokens(50_500_000) == "50,5 M"`, `abreviarTokens(926_667.9) == "927k"`, `abreviarTokens(850_000) == "850k"`.
- [ ] **Passo 2: ver falhar** — `swift test --filter PainelDeSessoesTests` → FAIL.
- [ ] **Passo 3: implementar** `PainelDeSessoes.swift`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: monta sessões com etapa, entregues e custo (INA-F60)`

### Tarefa 3: uso do computador (regra de `uso.mjs`)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/UsoDoComputador.swift`
- Teste: `Tests/InariNucleoTests/UsoDoComputadorTests.swift`

**Interfaces:**
- Consome: `executarComPrazo` (`Processo.swift`).
- Produz (`public`, `Sendable, Equatable`):
  - `struct ProcessoLido { pid: Int32; ppid: Int32; cpu: Double; rssKb: Int; segundos: Int; args: String }` (args cortado em 400 caracteres)
  - `func segundosDoEtime(_ s: String) -> Int` — `[[dd-]hh:]mm:ss`; inválido → 0.
  - `func lerTabelaDoPS(_ saida: String) -> [ProcessoLido]` — saída de `ps -A -o pid=,ppid=,pcpu=,rss=,etime=,args=`; regex `^\s*(\d+)\s+(\d+)\s+([\d.,]+)\s+(\d+)\s+(\S+)\s(.*)$`; CPU aceita vírgula.
  - `func lerSessoesDoAmbiente(_ saida: String) -> [Int32: String]` — saída de `ps -E -o pid=,command= -p …`; só guarda o valor de `CLAUDE_CODE_HOST_SESSION_ID=(local_[0-9a-f-]{8,64})` delimitado por espaço; pid sem a variável não entra.
  - `func raizesParaLer(_ linhas: [ProcessoLido], pidProprio: Int32?) -> [Int32]`
  - `enum TipoDeGrupoDeUso: String { case sessao, app, docker, sistema, outro, inari }`
  - `struct TrabalhoNoGrupo { tipo: String; cpu: Double; segundos: Int }`
  - `struct GrupoDeUso: Identifiable { id: String /* chave */; tipo: TipoDeGrupoDeUso; nome: String; sessao: String?; codigo: String?; cpu: Double; memoria: Int64; processos: Int; trabalhos: [TrabalhoNoGrupo]; principal: TrabalhoNoGrupo? /* tipo = nome do executável */ }`
  - `struct AmostraDeUso { em: Date; cpu: Double; memoria: Int64; memoriaTotal: Int64; grupos: [GrupoDeUso]; erro: String? }`
  - `func agruparUso(_ linhas: [ProcessoLido], ambiente: [Int32: String], titulos: [String: String], nucleos: Int, memoriaTotal: Int64, pidProprio: Int32?, em: Date) -> AmostraDeUso`
  - `actor ColetaDeUso { init(lerTitulos: @escaping @Sendable () -> [String: String]); func amostra() async -> AmostraDeUso }` — `ps` por `/bin/ps` com prazo de 5 s; amostra vale 4 s; uma só em voo; ambiente de cada raiz lido uma vez enquanto o pid tiver o mesmo `args`; erro vira `AmostraDeUso` com `erro` e `grupos` vazio.
  - `func textoDeBytes(_ b: Int64) -> String` ("21,3 GB" / "512 MB"); `func textoDePorcento(_ v: Double) -> String` ("4,2%" abaixo de 10, senão inteiro).
- Algoritmo: porte fiel de `agrupar`, `arvore`, `raizesParaLer`, `TIPOS`, `APP_CLAUDE`, `DOCKER`, `MAQUINA_VIRTUAL`, `SISTEMA`, `DAEMON`, `APP`, `CLAUDE_CLI` e `codigoDoTitulo` de `/Users/ichikawacraice/Developer/Projects/claude-plugins/ichikawa-plugins/plugins/orquestracao/lib/uso.mjs` (copie as regex). Troca: o grupo "Painel (esta página)" vira `inari` com nome "Inari" (rota passa pelo `pidProprio`), e o `ps` filho do Inari não conta. CPU de grupo e total divididos por `nucleos`; grupos por CPU desc, empate memória desc; `trabalhos` sem "sessão do Claude" quando há outro.

- [ ] **Passo 1: testes que falham:**
  - `leLinhaDoPS`: `"  412     1  12,5  20480  1-02:03:04 /usr/bin/node x"` → `pid 412, cpu 12.5, rssKb 20480, segundos 93784`.
  - `soOIdDaSessaoSaiDoAmbiente`: linha com `TOKEN=abc CLAUDE_CODE_HOST_SESSION_ID=local_0123abcd-ef SECRET=z` → `[pid: "local_0123abcd-ef"]`; o dicionário não contém "abc" nem "z" em nenhum valor.
  - `agrupaPorSessaoDockerSistemaEApp`: árvore com app Claude (`/Applications/Claude.app/Contents/MacOS/Claude`), um `zsh` filho do app com ambiente da sessão e um `swift test` filho dele, `com.docker.backend`, `/usr/libexec/x`, `/Applications/Safari.app/Contents/MacOS/Safari` → grupos `sessao:local_…` (nome = título, `codigo` "INA-F60", trabalhos contém "teste"), `docker`, `sistema`, `app:Safari`; `nucleos: 2` divide a CPU por 2; o primeiro é o de maior CPU.
  - `inariContaComoInari`: processo com `pid == pidProprio` e um filho → grupo `.inari`.
- [ ] **Passo 2: ver falhar** — `swift test --filter UsoDoComputadorTests` → FAIL.
- [ ] **Passo 3: implementar** `UsoDoComputador.swift`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: agrupa o uso do computador por sessão e app (INA-F60)`

### Tarefa 4: modelo, aba e ligação na ilha

**Risco:** não
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Criar: `Sources/Inari/ModeloDeSessoes.swift`
- Criar: `Sources/Inari/Telas/SessoesView.swift`
- Mudar: `Sources/Inari/Ilha/EstadoDaIlha.swift` (case `.sessoes` em `Aba`; sumir a aba sem `itens/` como faz com Perguntas)
- Mudar: `Sources/Inari/Ilha/IlhaView.swift` (ícone entre Perguntas e Música, `textoDoEstado`, `blocos` com véu da reunião como Perguntas)
- Mudar: `Sources/Inari/ModeloDoApp.swift` (`let sessoes = ModeloDeSessoes()`, `iniciar()`/`parar()` junto de `perguntas`)

**Interfaces:**
- Consome: `PastaDeItens`, `montarPainel`, `ColetaDeUso`, `textoDoCusto`, `duracaoLegivel`, `textoDeBytes`, `textoDePorcento`.
- Produz:
  - `@MainActor @Observable final class ModeloDeSessoes { private(set) var painel: PainelDeSessoes; private(set) var disponivel: Bool; private(set) var uso: AmostraDeUso?; var usoAberto: Bool; func iniciar(); func parar(); func abrirSessao(_ link: URL); func coletarUso(visivel: Bool) }`
  - Leitura como `ModeloDePerguntas`: `VigiaRecursiva` na raiz filtrando `/itens/`, `/custo/`, `/perguntas/`, `sessoes-do-app.json`, `ausente.json`; releitura a cada 60 s (também recalcula estados que dependem do relógio); leitura em `Task.detached(priority: .utility)` com geração; só publica `painel` se mudou.
  - Uso: enquanto `coletarUso(visivel: true)` e `usoAberto`, uma `Task` pede `ColetaDeUso.amostra()` a cada 5 s; `visivel: false` ou `usoAberto = false` cancela. Títulos para o uso vêm de `painel` + `LeituraDoKit.app` (id → título).
  - `struct SessoesView: View { let modelo: ModeloDeSessoes; let modo: ModoDaIlha }` — o desenho do topo deste plano. Estilo de `PerguntasView`: `Paleta.cartao`, cantos 12, fonte 13/12/11, rótulos de grupo pela sigla. Esteira com `checkmark` / `circle.fill` / `circle` e `accessibilityLabel` "feito: planejamento" etc. Toque no cartão alterna o detalhe (`@State` por id). "Abrir sessão" chama `NSWorkspace.shared.open(link)`. `onAppear`/`onDisappear` da view chamam `coletarUso(visivel:)`.
  - `IlhaView.textoDoEstado` para `.sessoes`: "ausente" se ligado, senão "\(n) em andamento" (0 → "nada em andamento").

- [ ] **Passo 1:** implementar os cinco arquivos (a tela não tem teste de unidade; a regra já foi testada em T1–T3).
- [ ] **Passo 2: ver compilar e a suíte afetada passar** — `swift build` e `swift test --filter "ItensDoKitTests|PainelDeSessoesTests|UsoDoComputadorTests|CoordenadorTests"` → 0 erros, PASS.
- [ ] **Passo 3: commit** — `feat: aba Sessões na ilha (INA-F60)`

### Tarefa 5: documentação

**Risco:** não
**Depende de:** nenhuma (texto do plano)
**Arquivos:**
- Mudar: `docs/contratos.md` (seção "Sessões do kit" depois de "Perguntas do kit": arquivos lidos e campos, frescor de 3 min, parada após 30 min, 30 dias de entregues, coleta do uso só com a seção aberta, nada gravado)
- Criar: `docs/adr/2026-12-05-sessoes-e-uso-portados-do-painel.md` (orquestracao:adr: por que a regra de `sessoes.mjs` e `uso.mjs` foi portada e não chamada pelo CLI; alternativa: pedir `perguntas sessoes --json` e `perguntas uso --json` ao kit)

- [ ] **Passo 1:** escrever os dois textos.
- [ ] **Passo 2: commit** — `docs: contrato e ADR da aba Sessões (INA-F60)`

## Ondas

- Onda 1: Tarefas 1, 3, 5
- Onda 2: Tarefa 2
- Onda 3: Tarefa 4

## Andamento

- Pré-voo: T2 e T4 consomem os tipos de T1 e T3 pelos blocos Interfaces; batem.
- Tarefa 5: feita (onda 1, commit 8913abf, só texto)
- Tarefa 1: feita (onda 1, commit bd460f3, `swift test --filter ItensDoKitTests` → 9 passando)
- Tarefa 3: feita (onda 1, commit 367eab0, `swift test --filter UsoDoComputadorTests` → 8 passando)
- Decisão: helpers de `PerguntasDoKit.swift` passam de `private` a `internal` para T1 reaproveitar — evita cópia — custo: nenhum fora do módulo.
- Decisão: `principal.cpu` do uso também dividido pelos núcleos (o original não dividia) — coerência na tela — custo: nenhum, o campo não aparece como número.
- Tarefa 2: feita (onda 2, commit 43d92c8, `swift test --filter PainelDeSessoesTests` → 18 passando)
- Tarefa 4: feita (onda 3, commit 0e1d75c, swift build 0 erros; 113 testes filtrados passando)
- Decisão: `ModeloDeSessoes` expõe `custo(de:)` para o detalhe das entregues — o painel só leva o custo dos vivos — custo: nenhum.
- Medição com o kit real (1242 itens): releitura completa 0,12 s (debug); `sessoes-do-app.json` muda a cada poucos segundos.
- Decisão: segundo vigia só para `sessoes-do-app.json` e `ausente.json`, que relê os dois e reaproveita itens/custos/perguntas (`relerAppEAusente`) — cache por data da pasta foi descartado porque perderia edição no lugar — custo se errado: nenhum, a releitura completa de 60 s continua.
- Prova sem interface (ImageRenderer com o kit real, teste temporário apagado): 6 grupos, 1.201 entregues, 34 grupos de uso; imagem em `side-session-notes/…/INA-F60-prova/aba-sessoes.png`.
- Revisão final (orquestracao:revisor): 0 crítico, 3 importantes corrigidos (commit cb498ed) —
  coleta do uso seguia com a ilha fechada (a coluna não desmonta: `SessoesView` recebe `aberta`);
  sessões sem item mostravam "rodando agora" com status velho (`outras` levam `fresca && rodando`, teste `outraSoRodaComStatusFresco`);
  "Ver mais" montava 1.191 cartões de uma vez (agora blocos de 10, formatadores de hora estáticos).
  `swift test` → 1007 passando; `swift build` 0 erros.
- Menor (adiado): código do item duplicado no rótulo do uso ("INA-F60 · INA-F60 · …").
- Menor (adiado): grupo só com sessões sem item usa a sigla derivada, não a configurada.
- Menor (adiado): projetos só de `perguntas/` (sem `itens/`) somem das "outras"; o original usa a união.
- Menor (adiado): desempate de grupos por ordem binária; o original usa `localeCompare`.
- Menor (adiado): o `Data` do `ps -E` não é zerado depois do parse.
- Menor (adiado): falha do `ps -E` guarda a raiz como "sem dona" até o `args` mudar (vem do original).
- Menor (adiado): ~1.000 `attributesOfItem` de custo inexistente por releitura; listar `custo/<projeto>/` uma vez.
- Menor (adiado): releituras completas não se fundem (mesmo padrão do `ModeloDePerguntas`).
- Menor (adiado): o rótulo do uso recolhido mostra a última amostra, que pode ser velha.
- Menor (adiado): hashes das tarefas acima são de antes do rebase.
