# Raposinha viva: auditoria, humor sem motivo, encaixe boca, 0–3 peças, coração no clique e movimento (INA-F78) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — o brief do item já decide o quê (encaixe boca, limite 0–3 favorecendo poucas, clique toca o
coração, movimentos de vida no diretor, humor só com motivo); as escolhas finas estão em "Decisões assumidas".

**Objetivo:** a raposinha fica triste só com a cota perto de verdade, veste de 0 a 3 peças (mais vezes poucas), tem o
encaixe boca, abraça o coração no clique e se mexe mais (passinhos para o lado, olhar em volta).
**Arquitetura:** tudo no núcleo puro (`InariNucleo`): `GuardaRoupa`, `ApresentacaoDeContas`, `Reacao`, `Roteiro`;
no app só a troca de uma linha em `ModeloDeContas.cotaPerto`. Bíblia e ADR de encaixes atualizados.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f78-raposinha-viva` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Pedido (do brief)

Rever se usamos todas as poses, acessórios e sequências do kit; dar vida (ir para o lado, olhar, orelhas); pegar o
coração quando clica; ela fica triste ou brava sem motivo; look com 0, 1, 2 ou 3 peças, não sempre várias.

## Auditoria (medida em 05/12/2026, 23:20)

Kit: 35 sequências, 9 olhares, 6 vistas, 88 PNGs em `kit/acessorios/`.

- **Sequências:** as 35 têm `Reacao` que as toca (`Reacao.sequenciaDoKit`/`fontes`). Nenhuma sobra.
- **Reações sem gatilho:** `.falando` (fala antiga de 10 s; os avisos usam `.avisando`/`.respondeu`), `.olharDeLado` e
  `.olharPraCima` (gestos por código da F17, trocados pelas batidas `olhar`). Ficam (reserva), fora do escopo.
- **Olhares sem roteiro:** `baixo`, `baixoEsquerda` (e `centro`, que é o próprio repouso). → Tarefa 4 usa os dois.
- **Efeito sem roteiro:** `nuvem` (`nuvem-de-pensamento.png`). → Tarefa 4 usa.
- **PNGs que não são acessório nem efeito** (11): `ampulheta`, `batidas-na-borda`, `copo-dagua`, `fumacinha-de-bufar`,
  `gota-de-suor`, `gotinha-dagua`, `lagrima`, `marca-de-raiva`, `notinha-de-lembrete`, `teclado`, `trofeu`. São os
  objetos já desenhados dentro das sequências (ampulheta, bebendo-agua, brava/triste em repouso, cansada, digitando,
  lendo-a-notinha, comemorando-com-trofeu): peças de referência do kit, sem uso solto. Ficam.
- **Acessórios:** os 21 do `Acessorio` têm PNG; todos sorteáveis (comum, noite, inverno ou data).
- **Roteiros sem gatilho:** nenhum. Os 31 do catálogo têm condição alcançável (`neve` pede peça de frio: gorro à noite,
  gorro de Natal em dezembro, cachecol de junho a agosto ou no Natal).
- **Orelhas:** só `cocando-a-orelha` mexe nelas; não há quadro de orelha que mexe sozinha. → pedido de arte (F77).
- **Movimento para o lado:** só `passeio` (rara, 1 a cada ≥ 6 min dividida com 15 raras) e `voltinha` (épica).

## Humor sem motivo — causa medida

- Base `.triste` liga com `ModeloDeContas.cotaPerto`, que hoje é `aviso != nil || precisaPermitir || ativa.semLeitura`.
- Medido agora: a conta ativa (`lastKnownAccountUuid` = `d72ba426…`) está em `cotas.json` com `"erro": "limite"` e
  semana em **61 %**. `leituraDe` devolve `semLeitura = true` para qualquer erro → `cotaPerto = true` → triste.
- O próprio código registra que a conta em uso "leva 429 com frequência (INA-F68)" (`ApresentacaoDeContas.swift:142`):
  a cada minuto a leitura pode falhar e a raposinha fica triste com a cota longe do fim. O mesmo vale para "nunca
  lida" (início do app) e para `precisaPermitir` (chave do cofre).
- O quadro do laço `triste-em-repouso` (olhos semicerrados, boca torta) lê como "brava/emburrada": é a "triste ou
  brava sem motivo" do pedido. A birra de verdade (`.brava`) só sai com 6 cliques em 1 min (F28) e não foi medida
  como causa.
- **Conserto:** triste só quando o último uso bom da conta ativa do Claude está em `VigiaDeCotas.limiar` (90 %) ou
  mais. Erro de leitura e falta de chave não entristecem (a pílula cinza e o cartão de permissão já dizem isso).

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode: `swift build`, `swift test`.
- Não mexer na ordem de desenho acessório × objetos de pose (`FrenteDaPose`, F75).

## Foco de revisão
- Look anterior vazio → o novo nunca vem vazio (regra da F44 continua). Teste na Tarefa 1.
- Data comemorativa → a peça da data sempre vai, mesmo com 3 peças. Teste na Tarefa 1.
- Conta ativa com erro de leitura mas último uso ≥ 90 % → continua triste (motivo real). Teste na Tarefa 2.
- Muitos cliques de carinho → a birra (6 em 1 min) continua valendo com o coração. Teste existente em `ReacaoTests`.

## Decisões assumidas
- *Assumida, a confirmar:* pesos da quantidade de peças num dia comum 0:3 · 1:4 · 2:2 · 3:1 (30/40/20/10 %); numa data
  1:10 · 2:7 · 3:3 (50/35/15 %). Custo se errado: trocar quatro números.
- *Assumida, a confirmar:* o encaixe **boca** é desenhado logo acima do pescoço (pescoço, boca, olhos, ouvidos, topo,
  orelha). Sem peça de boca ainda: entra quando a arte da F77 chegar. Boca combina com tudo até a arte dizer o contrário.
- *Assumida, a confirmar:* no clique, abraçar o coração tem peso 3 contra 1 de cada outro gesto (≈ 43 % sem repetir em
  seguida) e solta o efeito coração. Custo: um número.
- *Assumida, a confirmar:* triste sem leitura deixa de existir; erro de leitura fica só na pílula e na aba Contas.

---

### Tarefa 1: guarda-roupa com boca e 0–3 peças

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GuardaRoupa.swift`
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift`

**Interfaces:**
- Produz: `Encaixe` com `case boca` entre `pescoco` e `olhos`; `RegrasDeEncaixe.maximoDePecas = 3`;
  `GuardaRoupa.pesosDaQuantidade: [(Int, Int)] = [(0, 3), (1, 4), (2, 2), (3, 1)]`;
  `GuardaRoupa.pesosDaQuantidadeNaData: [(Int, Int)] = [(1, 10), (2, 7), (3, 3)]`. Somem `chanceDeSegundaPeca` e
  `chanceDeSegundaPecaNaData`.

- [x] **Passo 1: testes que falham**
  - `encaixeDeCadaAcessorio`: `Encaixe.allCases == [.pescoco, .boca, .olhos, .ouvidos, .topo, .orelha]`.
  - `regrasDeEncaixe` (linha ~264): `valido([.oculos, .coroa, .laco])` agora **true**; `!valido([.oculos, .coroa, .laco, .cachecol])`.
  - `quantidadeFavorecePoucas`: 3000 sorteios em 2026-03-10 14:00 (sem data), `atual: nil`, todas disponíveis, fator 1,
    `GeradorFixo`: fração de 0 peças em 0,20...0,40; de 1 em 0,30...0,50; de 2 em 0,12...0,28; de 3 em 0,04...0,16;
    nenhum look com mais de 3; todos `valido`.
  - `lookVazioNaoRepeteVazio`: com `atual` de peças vazias, 500 sorteios nunca vazios.
  - `naDataAte3ComAPecaDaData`: 1000 sorteios em 2026-12-15 (Natal): todo look tem `.gorroDeNatal`, contagem 1...3, e
    aparecem looks de 1, 2 e 3.
  - Ajuste os testes antigos que contavam "duas peças" (linhas ~149 e ~182) para "mais de uma".
- [x] **Passo 2: ver falhar** — `swift test --filter GuardaRoupaTests` → FAIL (`boca` não existe).
- [x] **Passo 3: implementar**
  - `Encaixe`: `case pescoco, boca, olhos, ouvidos, topo, orelha` (doc: a ordem é a de desenho).
  - `valido`: `pecas.count <= maximoDePecas`.
  - `sortear`: sorteia a quantidade `n` por peso; sem data, tira o 0 se `atual` existe e está vazio; com data, tira o 1
    se `atual?.pecas == [principal]`. Depois enche até `n` peças: a primeira (sem data) por peso do pool sem as peças
    de `atual`; cada seguinte por peso entre as do pool (com os extras da data a peso 4, como hoje) que combinam com
    **todas** as já escolhidas e não estão em `atual`. Faltou candidata: para com menos peças. A peça da data é a
    principal, como hoje. Atualize o comentário de doc do `sortear`.
- [x] **Passo 4: ver passar** — `swift test --filter "GuardaRoupaTests|ArteDoLookTests|CalendarioDeDatasTests"` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: encaixe boca e look de 0 a 3 peças, mais vezes poucas (INA-F78)`

### Tarefa 2: triste só com a cota perto de verdade

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/ApresentacaoDeContas.swift` (função nova perto de `VigiaDeCotas`)
- Mudar: `Sources/Inari/ModeloDeContas.swift:142-145` (`cotaPerto`)
- Mudar: `Sources/Inari/ModeloDoApp.swift:511` (só o comentário de `atualizarTristeza`)
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`

**Interfaces:**
- Produz: `public func cotaPertoDoFim(_ linhas: [LinhaDeConta]) -> Bool` — a linha ativa do produto `.claude` tem
  `maiorCota.uso >= VigiaDeCotas.limiar`; sem linha ativa ou sem uso, `false`.

- [x] **Passo 1: testes que falham** (suite `ApresentacaoDeContasTests`, monte `LinhaDeConta` direto)
  - `erroDeLeituraNaoEntristece`: ativa com `semLeitura: true`, `usoSemana: 61` → `false` (o caso medido).
  - `semLeituraNenhumaNaoEntristece`: ativa `semLeitura: true`, usos nil → `false`.
  - `ativaEm90Entristece`: ativa `usoSemana: 90` → `true`; `usoCincoHoras: 95` → `true`; com `semLeitura: true` e
    `usoSemana: 95` → `true`.
  - `outraContaCheiaNaoEntristece`: inativa `usoSemana: 100`, ativa `usoSemana: 10` → `false`.
  - `codexNaoConta`: ativa do `.codex` com 100 e ativa do Claude com 10 → `false`.
- [x] **Passo 2: ver falhar** — `swift test --filter ApresentacaoDeContasTests` → FAIL (função não existe).
- [x] **Passo 3: implementar** `cotaPertoDoFim`; `ModeloDeContas.cotaPerto` passa a ser `cotaPertoDoFim(linhas)`, com doc
  "Conta ativa do Claude com o último uso bom em 90 % ou mais; erro de leitura não conta (INA-F78)".
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.
- [x] **Passo 5: commit** — `fix: raposinha fica triste só com a cota perto do fim, não com leitura falhando (INA-F78)`

### Tarefa 3: o clique abraça o coração

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (`gestosDeCarinho`, `HumorDaRaposinha.clique`)
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Produz: `Reacao.gestosDeCarinho == [.abracarCoracao, .carinho, .comemoracao, .acenarOi, .comemorarComTrofeu]`;
  `Reacao.pesoDoAbracoNoClique = 3`.

- [x] **Passo 1: testes que falham**
  - `gestosDeCarinhoSaoOsProntos`: a lista acima.
  - `cliqueAbracaOCoracaoNaMaiorParte`: 200 cliques espaçados 13 s (sem birra), `GeradorFixo`: `.abracarCoracao` em
    ≥ 30 % e nunca dois gestos iguais seguidos.
  - `abracoSoltaCoracao`: depois de um clique que tocou `.abracarCoracao`, `h.efeito?.efeito == .coracao`; o número do
    efeito sobe a cada abraço.
  - O teste existente que exige `Set(gestos) == Set(gestosDeCarinho)` continua passando.
- [x] **Passo 2: ver falhar** — `swift test --filter ReacaoTests` → FAIL.
- [x] **Passo 3: implementar** — sorteio por peso (abraço 3, os outros 1) sem o último gesto; se saiu o abraço,
  `dispararEfeito(.coracao)` depois de `tocar`.
- [x] **Passo 4: ver passar** — `swift test --filter "ReacaoTests|HumorComMusicaTests|HumorComRoteiroTests"` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: clique na raposinha abraça o coração (INA-F78)`

### Tarefa 4: roteiros de vida

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Roteiro.swift` (`CatalogoDeRoteiros.todos`)
- Teste: `Tests/InariNucleoTests/DiretorDaRaposinhaTests.swift`

**Interfaces:**
- Produz (roteiros novos, todos comuns):
  - `olhar-em-volta`: `.olhar(.esquerda, 0.9)`, `.olhar(.baixoEsquerda, 0.7)`, `.olhar(.direita, 0.9)`, `.olhar(.baixo, 0.6)`; peso 3, cooldown 90.
  - `passinho-dir`: `.vista(.tresQuartosDir, 0.9, passo: 0.18)`, `.olhar(.baixoDireita, 1.2)`, `.olhar(.esquerda, 0.8)`, `.vista(.tresQuartosEsq, 0.8, passo: 0)`; peso 2, cooldown 180.
  - `passinho-esq`: espelho (`tresQuartosEsq` com passo −0.18, `baixoEsquerda`, `direita`, `tresQuartosDir` passo 0); peso 2, cooldown 180.
  - `pensativa`: `.efeito(.nuvem)`, `.olhar(.cimaEsquerda, 1.4)`, `.pose(.piscada)`; peso 1, cooldown 600.
  - `coceira`: peso 1 → 2 (a única pose que mexe nas orelhas).

- [x] **Passo 1: testes que falham**
  - `todoEfeitoTemRoteiro`: cada `Efeito.allCases` aparece em alguma batida `.efeito` do catálogo.
  - `todoOlharDeLadoTemRoteiro`: cada `Olhar.allCases` menos `.centro` aparece em alguma batida `.olhar`.
  - `seMexeParaOLadoTodaHora`: diretor com `GeradorFixo(semente: 7)`, contexto a cada 12 s por 1 h (300 escolhas, hora 14,
    sem peças): ao menos 4 roteiros com alguma batida `.vista` de `passo != 0`.
- [x] **Passo 2: ver falhar** — `swift test --filter DiretorDaRaposinhaTests` → FAIL.
- [x] **Passo 3: implementar** os roteiros acima no catálogo.
- [x] **Passo 4: ver passar** — `swift test --filter "DiretorDaRaposinhaTests|HumorComRoteiroTests"` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: raposinha olha em volta e dá passinhos para o lado (INA-F78)`

### Tarefa 5: bíblia e ADR

**Risco:** não
**Depende de:** Tarefas 1–4
**Arquivos:**
- Mudar: `docs/raposinha/biblia.md` (Look do dia: encaixes com boca, 0–3 e pesos; "Tem limite": triste só com cota
  ≥ 90 %; Roteiros: tabela com os novos e coceira; clique abraça o coração; ordem de desenho com boca)
- Mudar: `docs/adr/2026-12-04-encaixes-e-datas-da-raposinha.md` (seção "Atualização (INA-F78)": boca e até 3 peças)

- [x] **Passo 1:** editar os dois textos.
- [x] **Passo 2: commit** — `docs: bíblia e ADR com boca, 0–3 peças e humor (INA-F78)`

## Ondas

- Onda 1: Tarefas 1, 2, 3, 4 (arquivos distintos)
- Onda 2: Tarefa 5

## Fora do escopo (seguimento)
- Arte de orelhas que mexem sozinhas e peças de boca: pedido à F77.
- Tirar as reações sem gatilho (`.falando`, `.olharDeLado`, `.olharPraCima`).

## Andamento

- Pré-voo: sem interfaces compartilhadas entre as tarefas 1–4.
- Tarefa 1: feita (onda 1, commit 007ff50, filtro GuardaRoupa/ArteDoLook/Calendario → verde; frações medidas 0,30/0,40/0,23/0,08)
- Tarefa 2: feita (onda 1, commit 5221c01, CotaPertoDoFimTests → verde; vermelho visto: `cotaPertoDoFim` não existia)
- Tarefa 3: feita (onda 1, commit 9bbb150, Reacao/HumorCom* → verde; abraço em 31 % dos cliques)
- Tarefa 4: feita (onda 1, commit 6172514, Diretor/HumorComRoteiro → verde; catálogo 33 → 37)
- Decisão: abraço no clique sai em ~1/3, não ~43 % — o sorteio exclui o último gesto (cadeia: após outro gesto 3/6, após abraço 0) — custo: nenhum, piso do teste 30 %.
- Decisão: o teste de movimento conta as vezes que ela anda (≥ 8 por hora), não ids distintos — o plano dizia "4 roteiros", ambíguo — custo: nenhum.
- Decisão: no dia comum, nenhuma das peças (não só a primeira) repete o look que sai — coerente com a bíblia — custo: looks de 3 um pouco mais raros logo após um look de 3.
- Tarefa 5: feita (onda 2, ver commit de docs)
- Verificação da onda: 241 testes (12 suítes da raposinha, contas e kit) verdes; `swift build` → Build complete.
