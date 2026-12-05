# Sessões por projeto, sem depender do kit (INA-F72) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — o pedido do operador (brief `2026-12-05-INA-F72.md`) já fixa a ordem da aba, o agrupamento por projeto e a independência do kit; o que sobrou de escolha está em "Decisões assumidas".

**Objetivo:** a aba Sessões mostra, nesta ordem, **Ativas** (todas as sessões vivas do app Claude, com ou sem item do kit, agrupadas por projeto), **Na fila sem dona** (itens de todos os projetos numa lista só) e **Entregues**, e funciona sem o kit instalado.
**Arquitetura:** o Inari passa a ler as sessões direto do app Claude (`~/Library/Application Support/Claude/claude-code-sessions/<conta>/<org>/local_*.json`) em vez de depender de `sessoes-do-app.json` do kit; quando esse arquivo do kit existe e está fresco, ele só corrige `rodando`/PR das sessões que traz. O painel (`montarPainel`) deixa a sigla e a fila por grupo: grupo = projeto (cartões do kit + sessões sem item), fila vira lista única.
**Stack:** Swift 6, SwiftPM, SwiftUI, Swift Testing.
**Branch:** `f72-sessoes-por-projeto` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos da interface em PT-BR com o par em inglês por `tr(pt, en)`; identificadores em português sem acento.
- O Inari só lê: nada é gravado em `claude-code-sessions/` nem em `~/.claude/ichikawa/`.
- Não mexer no trecho `// MARK: - Uso do computador` de `SessoesView.swift` (é da INA-F73) nem em `UsoDoComputador.swift`.
- Leitura de disco fora da thread principal (já é assim em `ModeloDeSessoes`).

## Foco de revisão
- A mesma sessão aparece em várias pastas de organização (a troca de conta copia a entrada): tem de sair uma vez só, a versão mais recente (inclusive a arquivada mais nova que a cópia viva). → teste na Tarefa 1.
- Sem `~/.claude/ichikawa/` (kit ausente): a aba aparece e mostra as sessões vivas por projeto. → teste na Tarefa 2 (`montarPainel` com leitura sem itens) e na Tarefa 1 (`unirSessoes` sem kit).
- Item do kit e sessão do app com o projeto em caixa diferente (`Izanagi` × `izanagi`) caem no mesmo grupo. → teste na Tarefa 2.
- Sessão sem pasta (`originCwd` e `cwd` ausentes) não derruba nada: vai para o grupo "Sem pasta". → teste na Tarefa 2.

## Decisões assumidas
- *Assumida, a confirmar:* lê só a conta ativa do app (`PastaDoApp.contaAtiva()`); sem conta ativa, todas as contas. Ler as ~21 mil entradas de todas as contas a cada releitura custaria segundos na primeira passada. Custo se errado: sessão aberta noutra conta não aparece até trocar de conta.
- *Assumida, a confirmar:* "rodando" sem o kit = turno aberto no transcrito (`ListaDeConversas.emAndamento`, a mesma regra da retomada). Com o arquivo do kit fresco, vale o `isRunning` dele.
- *Assumida, a confirmar:* dentro de Ativas, um subcabeçalho por projeto (nome da pasta, maiúsculas, com a contagem); a sigla só aparece no código do item na linha (`INA-F7`).
- *Assumida, a confirmar:* sessão sem item mostra título, PR e "agora"/"há X" (sem esteira, que é etapa do kit) e, aberta, o botão "Abrir sessão".
- *Assumida, a confirmar:* o chip "Ausente" só aparece quando o kit tem `ausente.json`.
- A aba passa a existir quando há kit **ou** a pasta `claude-code-sessions/` do app.

---

### Tarefa 1: leitura própria das sessões do app Claude

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/SessoesDoAppClaude.swift`
- Teste: `Tests/InariNucleoTests/SessoesDoAppClaudeTests.swift`

**Interfaces:**
- Consome: `SessaoDoApp`, `SessoesDoApp`, `projetoDaPasta(_:)`, `CacheDeArquivos`, `PastaDePerguntas.lerJSON(_:)` (ItensDoKit/PerguntasDoKit), `ListaDeConversas.emAndamento`, `leituraFrescaSegundos`.
- Produz:
  - `public struct LeitorDeSessoesDoAppClaude: Sendable` com `public init(raiz: URL, transcritos: URL)` (`raiz` = `claude-code-sessions`, `transcritos` = `~/.claude/projects`), `public var existe: Bool` (raiz é pasta) e `public func ler(conta: String?, agora: Date) -> SessoesDoApp`.
  - `public func unirSessoes(proprias: SessoesDoApp, doKit: SessoesDoApp, agora: Date) -> SessoesDoApp`.

Regras de `ler`:
- Pastas lidas: `raiz/<conta>/*/` quando `conta != nil` e a pasta existe; senão `raiz/*/*/`. Arquivos `local_*.json`.
- Cada arquivo por cache de data+tamanho (`CacheDeArquivos`, como `PastaDeItens.comCache`); arquivo ilegível é pulado.
- Campos: `sessionId` (obrigatório), `title` (vazio → id), projeto = `projetoDaPasta(originCwd ?? cwd)`, `isArchived`, `lastActivityAt` (número em **ms** desde 1970), PR = último elemento de `prs[]` com `prNumber` inteiro positivo → `pr`, e seu `state` → `prEstado`; `link` = `claude://claude.ai/epitaxy/<sessionId>` só se o id casar `^local_[A-Za-z0-9-]+$`.
- Mesmo `sessionId` em várias pastas: fica a entrada de maior `max(lastActivityAt, archiveSetAtMs)`.
- `rodando` = `cliSessionId` ∈ `ListaDeConversas(raiz: raiz, projetos: transcritos, dados: raiz).emAndamento(agora:)` e não arquivada.
- `lidoEm` = `agora` quando `existe`; `nil` e lista vazia quando não.

Regras de `unirSessoes`:
- `doKit` fresco = `lidoEm` a até `leituraFrescaSegundos` de `agora`.
- Fresco: para cada sessão do kit, se o id existe nas próprias, a do kit substitui; se não, entra. Velho: ignora o kit.
- `lidoEm` = `proprias.lidoEm ?? doKit.lidoEm` (sem pasta do app, o kit velho deixa a leitura velha e a aba avisa).

- [x] **Passo 1: testes que falham** (pasta temporária com `local_*.json` escritos no teste):
  - `leCamposDaEntrada`: título, projeto `inari` a partir de `originCwd` `/x/Projects/inari`, `pr == 12`, `prEstado == "OPEN"` (último de `prs`), `link == "claude://claude.ai/epitaxy/local_abc"`, `ultimaAtividade` = `Date(timeIntervalSince1970: 1_796_486_213.107)`.
  - `mesmaSessaoEmDuasOrgsFicaAMaisNova`: org A viva com `lastActivityAt` 1000, org B arquivada com `archiveSetAtMs` 2000 → 1 sessão, `arquivada == true`.
  - `soAContaPedida`: conta `c1` e `c2` com sessões diferentes, `ler(conta: "c1")` só traz a de `c1`; `ler(conta: nil)` traz as duas.
  - `semPastaNaoExiste`: raiz inexistente → `existe == false`, `lidoEm == nil`, lista vazia.
  - `rodandoPeloTranscrito`: `transcritos/p/<cli>.jsonl` com uma linha `{"type":"assistant","message":{"stop_reason":null}}` → `rodando == true`; com `"stop_reason":"end_turn"` → `false`.
  - `unirComKitFrescoCorrigeEAcrescenta` e `unirComKitVelhoIgnora` (ids, `rodando`, `lidoEm`).
- [x] **Passo 2: ver falhar** — `swift test --filter SessoesDoAppClaudeTests` → FAIL, `cannot find 'LeitorDeSessoesDoAppClaude'`.
- [x] **Passo 3: implementar** em `SessoesDoAppClaude.swift`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build --target InariNucleo` → PASS, 0 erros.

### Tarefa 2: painel por projeto, fila única

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/PainelDeSessoes.swift` (structs `GrupoDeSessoes`, `PainelDeSessoes`, `montarPainel`)
- Teste: `Tests/InariNucleoTests/PainelDeSessoesTests.swift`

**Interfaces:**
- Produz:
  - `GrupoDeSessoes { id: String; projeto: String; sessoes: [CartaoDeSessao]; outras: [SessaoDoApp] }` — sem `sigla`, sem `fila`. `id` = projeto em minúsculas.
  - `PainelDeSessoes { grupos; fila: [ItemDoKit]; entregues; emAndamento; fresca; lidoEm; ausente }`; `vazio` com `fila: []`.

Regras:
- Chave do grupo = projeto em minúsculas; nome exibido = o primeiro visto (item do kit antes da sessão).
- `outras` = toda sessão não arquivada que não é dona de item vivo, **de qualquer projeto** (sai o filtro `leitura.projetos`); sessão sem projeto vai para o grupo `tr("Sem pasta", "No folder")`.
- Grupo só existe com `sessoes` ou `outras` não vazios.
- Ordem dos grupos: mais urgente primeiro (como hoje); sem cartão, depois; empate pelo nome do projeto sem caixa.
- `fila` = itens sem dona de todos os projetos, por projeto (sem caixa) e depois número.

- [x] **Passo 1: ajustar e acrescentar testes:**
  - Testes que liam `grupos[0].fila`/`sigla` passam a ler `p.fila` (e sem `sigla`).
  - `outrasDeQualquerProjeto` (substitui `outrasSoDeProjetoConhecidoENaoArquivada`): sessão de projeto sem item → grupo `"site"` com `outras.map(\.id) == ["S1"]`; arquivada fora.
  - `semKitMostraSessoesPorProjeto`: leitura sem itens, sessões `inari` (2) e `Izanagi` (1) → `grupos.map(\.projeto) == ["inari", "Izanagi"]` (ordem sem caixa), `fila.isEmpty`.
  - `projetoSemCaixaJunta`: item em `izanagi` com dona `D1` + sessão `O1` de `Izanagi` → 1 grupo, 1 cartão, `outras == ["O1"]`.
  - `filaUnicaDeTodosOsProjetos`: itens sem dona `beta/F2`, `alfa/F9`, `alfa/F3` → `fila.map(\.id) == ["alfa/F3", "alfa/F9", "beta/F2"]`, e nenhum grupo criado só por fila.
  - `sessaoSemPastaVaiParaSemPasta`.
- [x] **Passo 2: ver falhar** — `swift test --filter PainelDeSessoesTests` → FAIL de compilação/afirmação.
- [x] **Passo 3: implementar** em `montarPainel`.
- [x] **Passo 4: ver passar** — `swift build --target InariNucleo` + o teste (o app só compila de novo depois da Tarefa 3).

### Tarefa 3: modelo e tela

**Risco:** não
**Depende de:** Tarefa 1, Tarefa 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeSessoes.swift`
- Mudar: `Sources/Inari/Telas/SessoesView.swift` (tudo antes de `// MARK: - Uso do computador`)
- Mudar: `docs/contratos.md` (seção "Sessões do kit (INA-F60)")
- Mudar: `docs/adr/2026-12-05-sessoes-e-uso-portados-do-painel.md` (uma linha em Consequências: a INA-F72 tirou a dependência de `sessoes-do-app.json`)

**Modelo:**
- `init(pasta: PastaDeItens = …, leitor: LeitorDeSessoesDoAppClaude = LeitorDeSessoesDoAppClaude(raiz: PastaDoApp(raiz: PastaDoApp.padrao).sessoes, transcritos: ~/.claude/projects), conta: @escaping @Sendable () -> String? = { try? PastaDoApp(raiz: PastaDoApp.padrao).contaAtiva() ?? nil })`.
- `disponivel = pasta.existe || leitor.existe`.
- `recarregar()` lê sempre (`pasta.ler()` mesmo sem `itens/`, que já devolve vazio) e troca o `app` da leitura por `unirSessoes(proprias: leitor.ler(conta: conta(), agora:), doKit: leitura.app, agora:)`. `recarregarApp()` faz o mesmo sobre `relerAppEAusente`. Guarde em `ultimaLeitura` a leitura **do kit** (com o `app` do kit), para a união seguinte não confundir as próprias com as do kit.
- Releitura sem evento: a cada 15 s `recarregarApp()`; a cada 4ª, `recarregar()` (o completo segue a cada 60 s).
- `aplicar`: caminho do `nil` só quando nem kit nem app existem.

**Tela (ordem do `body`):** topo → bloco **Ativas** (`ForEach(painel.grupos)`) → **Na fila sem dona** (se `!painel.fila.isEmpty`) → **Entregues** → `UsoDoComputadorView` (inalterado).
- Sem grupos: texto `tr("Nenhuma sessão ativa", "No active sessions")` no lugar do bloco.
- Cabeçalho do grupo: `"\(grupo.projeto) · \(grupo.sessoes.count + grupo.outras.count)"`, mesmo estilo atual (11 pt semibold, maiúsculas, tracking 0.8).
- Cartão do grupo: um só fundo `Paleta.cartao` com as linhas dos cartões do kit (`linhaDeSessao`, inalterada) e, depois, as linhas das `outras` (`linhaDeOutra(_ s: SessaoDoApp)`), com o divisor de 1 pt entre todas.
- `linhaDeOutra`: botão que abre/fecha (id `"outra:\(s.id)"`), altura mínima 32: título 12 pt `Paleta.texto` truncado, `Spacer`, `tr("agora", "now")` se rodando senão `atividade(...)` 11 pt `Paleta.secundario`. Aberta: `textoDoPR(s.pr, s.prEstado)` e botão "Abrir sessão" se `link`.
- Fila: mesma `linhaRecolhida` de hoje com `tr("Na fila sem dona · \(n)", "Queued, unassigned · \(n)")`; aberta, cada linha `"\(i.rotulo) · \(i.titulo)"` com o projeto à direita (11 pt, `Paleta.secundario`).
- Saem as funções `outras(_:)` e `fila(_:)` por grupo.
- Topo: chip do ausente só com `painel.ausente != nil`; o aviso "Sem o status do app…" fica.

- [x] **Passo 1:** implementar modelo e tela.
- [x] **Passo 2:** `swift build` → 0 erros; `swift test --filter "PainelDeSessoesTests|SessoesDoAppClaudeTests"` → PASS.
- [x] **Passo 3:** docs (`contratos.md`: fonte própria, regra de união, a aba existe com kit ou app; ADR: uma linha).
- [x] **Passo 4: commit único das três tarefas** (pela sessão que coordena) — `feat: aba Sessões por projeto, sem depender do kit (INA-F72)`

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3

## Andamento
- Tarefa 1: feita (onda 1, executora; `swift test --filter SessoesDoAppClaudeTests` → 7/7; mutação no desempate da dedup derruba `mesmaSessaoEmDuasOrgsFicaAMaisNova`).
- Tarefa 2: feita (onda 1, executora; `PainelDeSessoesTests` → 20/20).
- Tarefa 3: feita pela coordenadora (onda 2; `swift build` 0 erros, `swift test` 1113/1113, `scripts/montar-app.sh` ok).
- Decisão: a dona achada pelo título compara o projeto sem caixa — o grupo já é sem caixa; senão `Izanagi`×`izanagi` não acharia a dona — custo se errado: nenhum visível.
- Decisão: leitura das entradas por `JSONSerialization` com limite de 16 MiB, não `PastaDePerguntas.lerJSON` — o limite de 256 KiB dele pulava a maioria das entradas reais (mediana 165 KiB, maior 1,5 MiB) e o `JSONOrdenado` levava 30 s na primeira leitura — custo se errado: nenhum (só leitura).
- Decisão: na união com o kit fresco, o projeto fica o lido do app — o kit só traz a pasta do worktree (`clever-herschel-82365a` virava projeto) — custo se errado: nenhum.
- Decisão: `projetoDaPasta` reconhece `…/worktrees/<repo>/<n>` como `<repo>` (sessões só do kit, de outra conta) — custo se errado: pasta comum chamada `worktrees/x/y` seria agrupada em `x`.
- Decisão: "rodando" só abre o transcrito das sessões vivas (não varre todos) e data/tamanho vêm da listagem da pasta — releitura de 1,4 s para 0,4 s (depuração, 4.912 entradas na conta).
- Medido com os dados reais: primeira leitura ~13 s (uma vez, em segundo plano; a aba fica vazia até lá), releitura ~0,4 s a cada 15 s; 13 sessões vivas em 6 projetos; sem o kit, as mesmas 13 aparecem por projeto.
