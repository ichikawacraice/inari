# Raposinha · arte v1.6, fone v2 e peças das datas (INA-F54) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — o brief e "Depois de importar" em `docs/raposinha/pedidos-de-arte.md` decidem o que entra; segue o padrão da F38 v1.5.

**Objetivo:** ligar no app a arte nova do Codex: perfil e costas dos 10 acessórios do P2 (P5), os laços da brava e da
triste em repouso (P6), o fone v2 e as 7 peças das datas (P7).
**Arquitetura:** os PNG já entraram em `Sources/Inari/Recursos/raposinha/kit/` pelos scripts de importação (T0, feita
pela dona). O núcleo passa os dez do P2 para `temTodasAsVistas`; a brava e a triste trocam o laço montado sobre o quadro
04 por um laço do kit que, a cada `RitmoDoApp.lacosEntreAcoes` voltas, toca a ação antiga (bufo / lágrima) e volta. O P7
já estava ligado no código pela F44 (entra no sorteio quando o PNG existe); aqui só ganha teste com a arte real.
**Stack:** Swift 6, SwiftPM, Swift Testing, CoreGraphics/ImageIO.
**Branch:** `f54-arte-v16` a partir de `origin/develop`.
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`.

**Kit (fonte, só leitura):** `K=~/Documents/Codex/2026-12-04/referenced-chatgpt-conversation-this-is-an/work/kit/inari`
(`entrega-v1.6.md`, `entrega-fone-v2.md`, `entrega-p7.md`).

## Restrições globais
- Textos em PT-BR; identificadores em português sem acento.
- Nada de Xcode: só `swift build`, `swift test`, scripts de shell.
- Rawvalues de `Acessorio` não mudam (estão gravados em `raposinha.json`).
- Não mexer em `TocandoAgora.swift`/roteiros de música (área da INA-F53).

## Foco de revisão
- Laço novo sem a pasta da ação (ou catálogo sem a ação): cai no sustentado antigo e depois no WebP, sem travar. → teste em T2 (`repousoSemAcaoCaiNoSustentado`).
- Reduzir Movimento na brava: a imagem parada é o quadro 01 do laço novo (a cara brava), não o quadro 04 do laço (que é a piscada). → teste em T2.
- Voltinha com peça do P7 no look (só frente): continua proibida. → teste em T1 (Diretor, com `.chapeuDePalha`).
- Peça do P7 + peça de outro encaixe que a regra permite: sem pixel em comum, salvo com o fone (desenhado por cima, a haste/máscara passa por baixo da concha). → teste em T1 (`ArteDoLookTests.semColisaoForaDoFone`).
- Cada data comemorativa, com a arte real presente, gera a peça da data. → teste em T1.

## Decisões assumidas
- *Assumida, a confirmar:* o fone v2 sobrepõe máscara (≈17 mil px a 1024), óculos e laço mais que o antigo, mas composto
  na ordem de desenho fica natural (máscara e hastes por baixo da concha, laço por cima do arco; conferido em prévia).
  `RegrasDeEncaixe` não muda. Custo se errado: um par feio até virar incompatível.
- *Assumida, a confirmar:* a ação (bufo / lágrima) volta a cada 3 laços (`lacosEntreAcoes = 3`: ≈ 6 s de laço na brava,
  ≈ 8 s na triste, mais ≈ 2 s de ação). Custo: ritmo errado, ajuste de uma constante.
- *Assumida, a confirmar:* liga as 30 vistas do P5 inclusive as 3 com ressalva leve do Codex (laço de perfil esquerdo e
  de costas mostra só parte; flor de perfil direito encoberta pela orelha; curva da tiara mais longa no perfil direito).

### Tarefa 0: importar (feita pela dona, antes do plano)
`scripts/importar-modelo-do-kit.sh "$K"` → "ok: 15 de modelo, 88 acessórios" (51 + 30 do P5 + 7 do P7; `_antigos/` e
`provas/` não entram: o script só lê `acessorios/*.png` sem descer); `scripts/importar-sequencias-do-kit.sh "$K"
brava-em-repouso triste-em-repouso` (laço `true`, durações do manifesto). Mudaram só os 4 PNG do fone; modelo intacto.

### Tarefa 1: P5 e P7 — vistas e looks com a arte real

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GuardaRoupa.swift` (`temTodasAsVistas` e doc-comentário)
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift` (`arquivoPorVista`), `Tests/InariNucleoTests/DiretorDaRaposinhaTests.swift` (`voltinhaSoComArteEmTodasAsVistas`, `voltinhaSoComTodasAsVistas`)
- Criar: `Tests/InariNucleoTests/ArteDoLookTests.swift`

**Interfaces:**
- Produz: `Acessorio.temTodasAsVistas` = true para todos, menos `.oculosDeAnoNovo`, `.mascaraDeCarnaval`, `.serpentina`, `.orelhasDeCoelho`, `.chapeuDePalha`, `.lencoXadrez`, `.oculosDeCoracao`.

- [x] **Passo 1: testes que falham**
  - `arquivoPorVista`: troque as linhas do boné por `.bone.arquivo(em: .perfilDir) == "bone-perfil-dir.png"`, acrescente `.chapeuDePalha.arquivo(em: .costas) == nil`, `.chapeuDePalha.arquivo(em: .tresQuartosDir) == "chapeu-de-palha.png"`, `Acessorio.foneDeGatinho.temTodasAsVistas`.
  - Diretor: nos dois testes de voltinha, `.bone` → `.chapeuDePalha` e `[.oculos, .cachecol]` → `[.oculos, .lencoXadrez]`; no lado positivo do segundo, acrescente um caso com `[.bone, .cachecol]` que alguma vez escolhe `voltinha`.
  - `ArteDoLookTests` (suite nova; pasta = `#filePath` → `Sources/Inari/Recursos/raposinha/kit/acessorios`, como em `SequenciasDoKitTests`; `disponiveis` = casos de `Acessorio` cujo `arquivo` existe na pasta):
    - `todosOsArquivosExistem`: `disponiveis == Set(Acessorio.allCases)`.
    - `vistasDeQuemTemTodas`: para todo acessório com `temTodasAsVistas`, os arquivos `arquivo(em: .perfilEsq/.perfilDir/.costas)` existem.
    - `cadaDataVesteAPecaDaData` (parametrizado por data): dias — natal 15/12/2026, halloween 15/10/2026, ano-novo 03/01/2027, carnaval 08/02/2027, páscoa 25/03/2027, festa-junina 20/06/2027, dia-dos-namorados 12/06/2027, todos 12 h, calendário gregoriano `America/Sao_Paulo`. `CalendarioDeDatas.ativa(..., disponiveis:)?.id` é o id; 200 sorteios de `GuardaRoupa.sortear` (gerador semeado, `atual: nil`, fator 1) têm sempre uma peça de `data.pecas` e `RegrasDeEncaixe.valido(look.pecas)`.
    - `paresDasDatasAparecem`: em 08/02/2027, algum dos 500 sorteios é `[.serpentina, .mascaraDeCarnaval]` (ordenado por encaixe); em 20/06/2027, algum é `[.lencoXadrez, .chapeuDePalha]`.
    - `semColisaoForaDoFone`: para todo par (a, b) com a ou b do P7, `RegrasDeEncaixe.combinam(a, b)` e nenhum dos dois com encaixe `.ouvidos`: nenhum pixel com alfa > 25 nos dois PNG de 320 px (desenhe cada um num `CGContext` só-alfa do tamanho da imagem).
- [x] **Passo 2: ver falhar** — `swift test --filter "GuardaRoupaTests|DiretorDaRaposinhaTests|ArteDoLookTests"` → FAIL (`bone-perfil-dir`, `foneDeGatinho.temTodasAsVistas`; confira que esses falham).
- [x] **Passo 3: implementar** `temTodasAsVistas` conforme Interfaces; doc-comentário: "Só as peças das datas (P7) não têm arte de perfil e de costas."
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: acessórios novos de perfil e de costas e looks das datas com a arte real (INA-F54)` (inclui os PNG do kit e o `sequencias.json` da T0).

### Tarefa 2: P6 — brava e triste em repouso vivo, com a ação de vez em quando

**Risco:** não
**Depende de:** nenhuma (arquivos disjuntos da T1)
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (`FonteDeReacao`, `fontes` de `.brava`/`.triste`, doc de `poseSustentada`), `Sources/InariNucleo/SequenciasDoKit.swift` (`RitmoDoApp`), `Sources/InariNucleo/TocadorDeReacao.swift` (`abrir`)
- Teste: `Tests/InariNucleoTests/TocadorDeReacaoTests.swift`, `Tests/InariNucleoTests/ReacaoTests.swift` (`bravaUsaAPoseDoResmungo`)

**Interfaces:**
- Produz:
  - `FonteDeReacao`: novos campos `public let acaoDe: String?` e `public let poseDaAcao: Int?` (nil nos inits existentes); init novo `public init(sequencia: String, acaoDe: String, poseDaAcao: Int)` (`pose` e `duracaoAlvo` nil).
  - `RitmoDoApp.lacosEntreAcoes = 3` (public static let).
  - `RitmoDoApp.repousoComAcao(laco: SequenciaDoKit, nomeDoLaco: String, acao: SequenciaDoKit, nomeDaAcao: String, pose: Int) -> (ida: [(arquivo: String, duracao: TimeInterval)], ciclo: [(arquivo: String, duracao: TimeInterval)])?` — nil se `!laco.laco` ou `sustentado(acao, pose:)` é nil. `ida` = `sustentado.ida` da ação; `ciclo` = `roteiro(laco)` repetido `lacosEntreAcoes` vezes + `sustentado.ciclo.dropFirst()` (a ação sem a pausa na pose). Arquivos com prefixo da pasta: `"\(nomeDoLaco)/01.png"`, `"\(nomeDaAcao)/05.png"`.
  - `TocadorDeReacao.abrir`: fonte com `acaoDe` → exige `catalogo[sequencia]`, `catalogo[acaoDe]` e `url("kit")`; `QuadrosPNG(pasta: url("kit"), roteiro: ida + ciclo)`, `Aberta(laco: true, suave: false, reabrir: ciclo)`; faltou algo → `continue` (próxima fonte).
  - `Reacao.brava.fontes` = `[FonteDeReacao(sequencia: "brava-em-repouso", acaoDe: "resmungo", poseDaAcao: 3), FonteDeReacao(sequencia: "resmungo", pose: 3), FonteDeReacao("07-resmungo.webp")]`; `.triste` igual com `"triste-em-repouso"`, `"triste"`, `"04-triste.webp"`.
  - `TocadorDeReacao.parada` não muda: com `pose` nil e o laço, `quadroParado` dá 0 (quadro 01 do laço).

- [x] **Passo 1: testes que falham**
  - `ReacaoTests.bravaUsaAPoseDoResmungo` → renomeie `bravaETristeUsamOLacoDoKit`: `fontes` de `.brava` e `.triste` iguais às da Interface.
  - `TocadorDeReacaoTests.estadosSustentadosFicamVivosEmLaco` → com o catálogo real, para (brava, "brava-em-repouso", "resmungo") e (triste, "triste-em-repouso", "triste"): `aberta.fonte.sequencia` é o laço, `aberta.laco`; `repousoComAcao` não é nil; `ida` são os quadros 01–03 da ação; os primeiros `8 × lacosEntreAcoes` passos do ciclo são do laço, na ordem 01…08, com as durações do kit; o ciclo contém `"<acao>/08.png"` e termina em `"<acao>/05.png"`; `aberta.quadros.quantidade == ida.count + ciclo.count`.
  - `repousoSemAcaoCaiNoSustentado`: catálogo só com `resmungo` (o real, sem `brava-em-repouso`) → `aberta.fonte == FonteDeReacao(sequencia: "resmungo", pose: 3)`; catálogo real com url que devolve nil para `"kit"` e `"kit/resmungo"` → cai no WebP `07-resmungo.webp`.
  - `paradaDoSustentadoEhAPose` → compara com `kit/brava-em-repouso/01.png`.
- [x] **Passo 2: ver falhar** — `swift test --filter "TocadorDeReacaoTests|ReacaoTests"` → FAIL (`no member 'repousoComAcao'` / init ausente).
- [x] **Passo 3: implementar** conforme Interfaces; atualize o doc-comentário de `FonteDeReacao.pose` e de `poseSustentada` (agora reserva).
- [x] **Passo 4: ver passar** — mesmo comando + `swift test --filter "SequenciasDoKitTests|HumorComRoteiroTests"` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: brava e triste em repouso vivo com o laço do kit (INA-F54)`

### Tarefa 3: docs

**Risco:** não
**Depende de:** Tarefas 1, 2
**Arquivos:**
- Mudar: `docs/raposinha/biblia.md`, `docs/raposinha/pedidos-de-arte.md`

- [x] **Passo 1:** bíblia — "Tem limite" (linha 16) e onde fala da triste: laço do kit com o bufo/lágrima a cada 3 voltas; "Acessório em cada vista" (97–99): todos têm perfil e costas, menos as 7 peças das datas; roteiro `voltinha` (132): "sem nada ou sem peça de data"; fone v2 (conchas grandes) e a nota de que o fone se desenha por cima de óculos/máscara. Pedidos — P5, P6 e P7 entregues (04/12/2026) com as ressalvas do Codex resumidas, e o fone v2; texto de abertura atualizado; "Depois de importar" P5/P6 marcados como feitos.
- [x] **Passo 2: commit** — `docs: bíblia e pedidos de arte com a arte v1.6 (INA-F54)`

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3

## Prova (gate do item)
`swift test` + `swift build` + `scripts/montar-app.sh`; com a vez da orquestradora, app do worktree com
`INARI_RELOGIO_DA_RAPOSINHA=20`: brava em repouso viva (clicar até a birra), o fone nas vistas (look forçado a fone,
voltinha), Festa Junina (`INARI_DATA_DA_RAPOSINHA=2027-06-20`) e um acessório novo de perfil. Gravações em
`side-session-notes/…/INA-F54-prova/`; `scripts/voltar-para-develop.sh` ao fim.

## Andamento
- Tarefa 0: feita (importação; 88 acessórios, laços com `laco: true`).
- Tarefa 1: feita (dona, commit 185b345, `swift test --filter "GuardaRoupaTests|DiretorDaRaposinhaTests|DiretorComVariasPecasTests|ArteDoLookTests"` → 43/43; vermelho visto: `bone.arquivo(em: .perfilDir) → nil`, `foneDeGatinho.temTodasAsVistas → false`, voltinha com boné+cachecol nunca saía). Os testes de data e de colisão passaram já no vermelho: o P7 estava ligado desde a F44.
- Decisão: T1 feita pela dona e T2 depois, em vez de onda, porque as duas compilam o mesmo módulo e uma veria o código pela metade da outra — custo: nenhum.
- Tarefa 2: feita (executor, commit 3fd740d, `swift test --filter "TocadorDeReacaoTests|ReacaoTests|SequenciasDoKitTests|HumorComRoteiroTests"` → 99/99; vermelho visto: `RitmoDoApp has no member 'repousoComAcao'`)
- Decisão (executor): `.triste` saiu de `reacoesDoAppUsamOKit` (exigia 2 fontes); `bravaETristeUsamOLacoDoKit` cobre — custo: nenhum.
- Decisão (executor): `repousoComAcao` também devolve nil com índice fora do catálogo — custo: nenhum.
- Tarefa 3: feita (dona, docs).
