# Looks com encaixes e datas comemorativas (INA-F44) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da INA-F44 decide encaixes, regra de um por encaixe, calendário e prioridade; o que
ficou aberto está em "Decisões assumidas".

**Objetivo:** o acessório do dia vira um look do dia de até duas peças de encaixes compatíveis, e nas datas
comemorativas ela veste a peça da data.
**Arquitetura:** cada `Acessorio` declara um `Encaixe`; `RegrasDeEncaixe` diz o que combina. `CalendarioDeDatas`
(tabela em código, datas móveis pela Páscoa) diz que data vale num dia. `GuardaRoupa.sortear` monta o look com a peça
da data e, às vezes, uma segunda peça. O humor expõe `pecasVisiveis: [Acessorio]`; a tela compõe as peças numa imagem
só, e o corpo vivo continua com uma camada de acessório.
**Stack:** Swift 6, SwiftPM, Swift Testing, Core Animation.
**Branch:** `f44-looks-e-datas` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais

- Identificadores em português sem acento; textos da interface em PT-BR.
- Nada exige Xcode.
- Peça sem arte no bundle nunca entra no look (o núcleo recebe `disponiveis: Set<Acessorio>`).
- Um look nunca tem duas peças no mesmo encaixe nem um par incompatível; no máximo duas peças.

## Foco de revisão

- `raposinha.json` gravado pela versão anterior (`{"acessorio":"fone","ate":…}`) precisa abrir como `[.fone]`, e sem a
  chave, como `[]` (Tarefa 1).
- Em dezembro, todo look sorteado tem o gorro de Natal, inclusive quando o look atual já era só o gorro (Tarefa 3).
- Peça da data sem arte: a data é ignorada e cai no sorteio comum, sem travar (Tarefa 3).
- A música e a rainha não podem tirar a peça da data: só saem sem nada no topo e nos ouvidos (Tarefa 4).
- Prova com data forçada: o `ate` do look conta a partir da hora real, senão o look só vence em dias (Tarefa 5).

## Decisões assumidas (*assumidas, a confirmar*)

- **Ordem de desenho** (de baixo para cima): pescoço, olhos, ouvidos, topo, orelha. Conferida compondo a arte atual.
- **Incompatíveis:** ouvidos × topo (o arco passa por cima da cabeça); `gorroDeNatal` × `flor` e `gorro` × `flor` (o
  pompom cai em cima da flor); `foneDeGatinho` × `laco` e × `flor` (as orelhinhas de gato ocupam o lugar). Conferido
  na composição de todas as combinações de topo, olhos, orelha e pescoço da arte atual.
- **Chance da segunda peça:** 25 % num dia comum, 50 % numa data. Peso dos extras da data na segunda peça: 4.
- **Look só com a peça da data não repete:** se o look atual é só a peça da data, o novo leva uma segunda peça
  (quando houver alguma compatível).
- **Chapéu de bruxa e gorro de Natal** saem do sorteio comum: só aparecem nas datas (antes já eram só em outubro e
  dezembro). Gorro de dormir à noite e cachecol de junho a agosto ficam no sorteio comum.
- **Ano-Novo** usa `chapeuDeAniversario` (já existe) ou `oculosDeAnoNovo` (P7); os dois podem sair juntos.
- **Prioridade:** maior vence; empate, a primeira da tabela. Dia dos Namorados 3; Ano-Novo, Carnaval e Páscoa 2;
  Natal, Halloween e Festa Junina 1.
- **Música e rainha** passam a exigir nada no topo nem nos ouvidos (`semAcessorioNaCabeca`), em vez de "sem fone"
  (música) e "sem nada" (rainha): a rainha com óculos agora vale.
- **Dormindo** continua só com o gorro de dormir.
- **Prova:** `INARI_DATA_DA_RAPOSINHA=AAAA-MM-DD` troca o dia do calendário (a hora segue a real) e ignora o look
  gravado.

## Tarefa 1: encaixes, peças novas e o look de várias peças

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GuardaRoupa.swift`, `Sources/InariNucleo/Reacao.swift` (só o provisório do passo 3)
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift`

**Interfaces:**
- Produz:
  - `public enum Encaixe: String, Codable, Sendable, CaseIterable { case pescoco, olhos, ouvidos, topo, orelha }`
    (a ordem dos casos é a ordem de desenho).
  - Casos novos em `Acessorio`: `oculosDeAnoNovo` (`oculos-de-ano-novo.png`), `mascaraDeCarnaval`
    (`mascara-de-carnaval.png`), `serpentina` (`serpentina.png`), `orelhasDeCoelho` (`orelhas-de-coelho.png`),
    `chapeuDePalha` (`chapeu-de-palha.png`), `lencoXadrez` (`lenco-xadrez.png`), `oculosDeCoracao`
    (`oculos-de-coracao.png`). Total 21 casos.
  - `Acessorio.encaixe: Encaixe` — topo: coroa, gorro, gorroDeNatal, bone, tiara, chapeuDeBruxa,
    chapeuDeAniversario, orelhasDeCoelho, chapeuDePalha; olhos: oculos, oculosEscuros, oculosDeAnoNovo,
    mascaraDeCarnaval, oculosDeCoracao; orelha: laco, flor; pescoço: cachecol, serpentina, lencoXadrez; ouvidos:
    fone, foneDeGatinho.
  - `public enum RegrasDeEncaixe`:
    - `static let incompativeis: [(Acessorio, Acessorio)]` = `[(.gorroDeNatal, .flor), (.gorro, .flor), (.foneDeGatinho, .laco), (.foneDeGatinho, .flor)]`
    - `static func combinam(_ a: Acessorio, _ b: Acessorio) -> Bool` — falso se mesmo encaixe, se {encaixes} ==
      {topo, ouvidos} ou se o par (em qualquer ordem) está em `incompativeis`.
    - `static func valido(_ pecas: [Acessorio]) -> Bool` — no máximo 2 e todos os pares combinam.
    - `static func ordenado(_ pecas: [Acessorio]) -> [Acessorio]` — pela ordem de `Encaixe.allCases`.
    - `static func vestindo(_ peca: Acessorio, sobre pecas: [Acessorio]) -> [Acessorio]` — tira as que não
      combinam com `peca`, acrescenta `peca`, ordena.
  - `LookDoDia`: `public let pecas: [Acessorio]`, `init(pecas: [Acessorio], ate: Date)` (guarda ordenado) e o de
    conveniência `init(acessorio: Acessorio?, ate: Date)`. Codable com chaves `pecas` e `ate`; ao decodificar sem
    `pecas`, lê a chave antiga `acessorio` (opcional) → `[a]` ou `[]`. A propriedade `acessorio` some.

- [x] **Passo 1: testes que falham** em `GuardaRoupaTests`:
  - `encaixeDeCadaAcessorio`: a tabela acima, caso a caso; `Acessorio.allCases.count == 21`; ajustar
    `arquivosDosAcessorios` com os sete arquivos novos.
  - `regrasDeEncaixe`: `combinam(.gorroDeNatal, .oculos)`, `combinam(.chapeuDeBruxa, .cachecol)`,
    `combinam(.fone, .laco)` verdadeiros; `combinam(.oculos, .oculosEscuros)`, `combinam(.fone, .bone)`,
    `combinam(.gorroDeNatal, .flor)`, `combinam(.flor, .gorro)`, `combinam(.laco, .foneDeGatinho)` falsos; para todo
    par, `combinam(a, b) == combinam(b, a)` e `!combinam(a, a)`.
  - `vestindoTiraOQueNaoCombina`: `vestindo(.fone, sobre: [.gorroDeNatal, .oculos]) == [.oculos, .fone]`;
    `vestindo(.coroa, sobre: [.cachecol, .oculos]) == [.cachecol, .oculos, .coroa]`.
  - `lookAntigoAbre`: JSON `{"acessorio":"fone","ate":"2027-01-01T00:00:00Z"}` → `pecas == [.fone]`;
    `{"ate":"2027-01-01T00:00:00Z"}` → `[]`; `gravarECarregarIdaEVolta` com
    `LookDoDia(pecas: [.gorroDeNatal, .oculos], …)` volta igual, ordenado `[.oculos, .gorroDeNatal]`.
- [x] **Passo 2: ver falhar** — `swift test --filter GuardaRoupaTests` → não compila (`Encaixe` não existe).
- [x] **Passo 3: implementar** o que está em Interfaces. Onde `Reacao.swift` lê `look?.acessorio`, passa a ler
  `look?.pecas.first` provisoriamente (a Tarefa 4 troca).
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: encaixes de acessório e look de várias peças (INA-F44)`

## Tarefa 2: calendário de datas comemorativas

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/CalendarioDeDatas.swift`
- Teste: `Tests/InariNucleoTests/CalendarioDeDatasTests.swift`

**Interfaces:**
- Produz:
  ```swift
  public enum PeriodoDaData: Sendable, Equatable {
      case mes(Int)                          // o mês inteiro
      case dias(mes: Int, de: Int, ate: Int) // dias do mês, inclusive
      case pascoa(de: Int, ate: Int)         // dias relativos ao Domingo de Páscoa, inclusive
  }
  public struct DataComemorativa: Sendable {
      public let id: String; public let nome: String; public let prioridade: Int
      public let periodo: PeriodoDaData
      public let pecas: [Acessorio]   // a peça da data: uma delas, sempre
      public let extras: [Acessorio]  // favoritas para a segunda peça
  }
  public enum CalendarioDeDatas {
      public static let todas: [DataComemorativa]
      /// Domingo de Páscoa (gregoriano, algoritmo de Meeus/Jones/Butcher).
      public static func pascoa(ano: Int) -> (mes: Int, dia: Int)
      public static func contem(_ periodo: PeriodoDaData, _ dia: Date, calendario: Calendar) -> Bool
      /// A de maior prioridade que vale no dia e tem ao menos uma peça em `disponiveis`; empate, a primeira da tabela.
      public static func ativa(em dia: Date, calendario: Calendar, disponiveis: Set<Acessorio>,
                               datas: [DataComemorativa] = todas) -> DataComemorativa?
  }
  ```
- Tabela `todas` (nesta ordem): natal (`.mes(12)`, 1, `[.gorroDeNatal]`, extras `[.cachecol]`); halloween
  (`.mes(10)`, 1, `[.chapeuDeBruxa]`, `[]`); ano-novo (`.dias(mes: 1, de: 1, ate: 7)`, 2,
  `[.oculosDeAnoNovo, .chapeuDeAniversario]`, extras `[.oculosDeAnoNovo, .chapeuDeAniversario]`); carnaval
  (`.pascoa(de: -50, ate: -46)`, 2, `[.mascaraDeCarnaval]`, `[.serpentina]`); pascoa (`.pascoa(de: -7, ate: 0)`, 2,
  `[.orelhasDeCoelho]`, `[]`); festa-junina (`.mes(6)`, 1, `[.chapeuDePalha]`, `[.lencoXadrez]`); dia-dos-namorados
  (`.dias(mes: 6, de: 12, ate: 12)`, 3, `[.oculosDeCoracao]`, `[.chapeuDePalha, .lencoXadrez]`). Nomes em PT-BR com
  acento ("Natal", "Dia dos Namorados"…).
- `contem` compara dias do calendário dado (ano, mês, dia de `dia`), nunca instantes: 31/12 às 23h59 em São Paulo é
  Natal.

- [x] **Passo 1: testes que falham** (calendário gregoriano em `America/Sao_Paulo`, todas as peças disponíveis salvo
  dito):
  - `pascoa`: 2024 → (3, 31); 2025 → (4, 20); 2026 → (4, 5); 2027 → (3, 28); 2038 → (4, 25).
  - `natalODezembroInteiro`: 1/12/2026 0h e 31/12/2026 23h59 → id `natal`; 30/11/2026 → nil.
  - `anoNovo`: 1/1/2027 e 7/1/2027 → `ano-novo`; 8/1/2027 → nil. Só com `.chapeuDeAniversario` disponível ainda vale.
  - `carnavalPelaPascoa`: 2027 → 6/2 e 10/2 `carnaval`, 5/2 e 11/2 nil. 2026: 14/2 e 18/2 `carnaval`.
  - `pascoaSemana`: 2027 → 21/3 e 28/3 `pascoa`, 29/3 nil.
  - `namoradosVenceJunina`: 12/6/2027 → `dia-dos-namorados`; 11/6 → `festa-junina`; 12/6 sem `.oculosDeCoracao`
    disponível → `festa-junina`.
  - `dataSemArteEhIgnorada`: dezembro sem `.gorroDeNatal` em `disponiveis` → nil.
  - `halloween`: 31/10/2026 → `halloween`.
- [x] **Passo 2: ver falhar** — `swift test --filter CalendarioDeDatasTests` → não compila.
- [x] **Passo 3: implementar** `CalendarioDeDatas.swift`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: calendário de datas comemorativas da raposinha (INA-F44)`

## Tarefa 3: sorteio do look com datas e segunda peça

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:**
- Mudar: `Sources/InariNucleo/GuardaRoupa.swift` (`sortear`), `Sources/Inari/ModeloDoApp.swift` (`sortearLook`)
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift`

**Interfaces:**
- Produz: `GuardaRoupa.sortear<G>(em agora: Date, atual: LookDoDia?, calendario: Calendar, disponiveis: Set<Acessorio>, fator: Double, usando gerador: inout G) -> LookDoDia`;
  `static let chanceDeSegundaPeca = 0.25`, `chanceDeSegundaPecaNaData = 0.5`, `pesoDoExtraDaData = 4`.
- Algoritmo:
  1. `pool` comum (filtrado por `disponiveis`): fone 3, oculos 3, coroa 1, oculosEscuros 2, bone 2, laco 2, flor 2,
     tiara 1, foneDeGatinho 2, chapeuDeAniversario 1; gorro 3 se hora ≥ 22 ou < 6; cachecol 2 nos meses 6–8.
  2. `data = CalendarioDeDatas.ativa(em: agora, …)`.
  3. Sem data: principal sorteada por peso entre `nil` (2) e o `pool`, tirando toda peça de `atual` e, se `atual`
     está vazio, tirando o `nil`. Com principal e `Double.random < chanceDeSegundaPeca`: segunda por peso entre o
     `pool` que `combinam` com a principal.
  4. Com data: principal sorteada por igual entre `data.pecas ∩ disponiveis`. Candidatas à segunda: `pool` +
     `data.extras ∩ disponiveis` com peso `pesoDoExtraDaData` (o maior, se a peça já está no pool), que combinam com
     a principal e não estão em `atual`. Se `atual.pecas == [principal]` e há candidata, a segunda é obrigatória;
     senão, com `chanceDeSegundaPecaNaData`.
  5. `LookDoDia(pecas:, ate: agora + duração)` — duração como hoje.

- [x] **Passo 1: testes que falham** (substituem `sazonais`; os outros testes de `sortear` ganham
  `disponiveis: Set(Acessorio.allCases)`):
  - `lookSempreValido`: dia 15 de cada mês de 2027, horas 3 e 14, 300 sorteios encadeados (`atual` = o anterior) →
    `RegrasDeEncaixe.valido(l.pecas)`, todas as peças em `disponiveis`, `l.pecas != atual.pecas`.
  - `dezembroSempreComGorroDeNatal`: 10/12/2026 14h, 500 sorteios encadeados → todo look contém `.gorroDeNatal`;
    algum tem 2 peças; algum tem `.cachecol`; algum tem `.oculos`; nenhum repete o anterior.
  - `dataSemArteCaiNoComum`: dezembro com `disponiveis` sem `.gorroDeNatal` → nenhum look tem `.gorroDeNatal`.
  - `foraDeDataSemPecasDeData`: 15/3/2027 14h → nunca `.gorroDeNatal`, `.chapeuDeBruxa`, `.cachecol`, `.gorro`, nem
    as sete peças do P7; aparece `.bone`; aparece algum look de 2 peças.
  - `soComArte`: `disponiveis = [.fone, .oculos, .bone]` em março → peças só desse conjunto.
  - `sorteioEstavel`: mesma semente, mesmos argumentos → mesmo `LookDoDia`.
  - `namoradosComPecaDaData`: 12/6/2027 com tudo disponível → todo look contém `.oculosDeCoracao`.
- [x] **Passo 2: ver falhar** — `swift test --filter GuardaRoupaTests`.
- [x] **Passo 3: implementar**; o `sortearLook` do `ModeloDoApp` passa `disponiveis: Set(Acessorio.allCases)`
  provisoriamente (a Tarefa 5 troca).
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: look do dia com peça da data e segunda peça (INA-F44)`

## Tarefa 4: humor e diretor com várias peças

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`, `Sources/InariNucleo/DiretorDaRaposinha.swift`,
  `Sources/InariNucleo/Roteiro.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift` (só para compilar)
- Teste: `Tests/InariNucleoTests/HumorComRoteiroTests.swift`, `Tests/InariNucleoTests/DiretorDaRaposinhaTests.swift`

**Interfaces:**
- Produz:
  - `HumorDaRaposinha.pecasVisiveis: [Acessorio]` no lugar de `acessorioVisivel`: dormindo → `[.gorro]`;
    `atual == .trocarChapeu` → `[]`; acessório da cena → `RegrasDeEncaixe.vestindo(cena, sobre: look?.pecas ?? [])`;
    senão `look?.pecas ?? []`.
  - `ContextoDoDiretor(agora:hora:pecas:trocaPendente:)`, propriedade `pecas: [Acessorio]` no lugar de `acessorio`.
  - Condições: `comAcessorio` = não vazio; `semAcessorioNaCabeca` = nenhuma peça com encaixe topo ou ouvidos;
    `semFone`/`deFone` = alguma `ehFone`; `deFrio` = alguma entre gorro, gorroDeNatal, cachecol; `todasAsVistas` =
    todas `temTodasAsVistas` (vazio vale).
  - Catálogo: `musica` passa de `requer: [.semFone]` para `[.semAcessorioNaCabeca]`.
- [x] **Passo 1: testes que falham:**
  - Humor: trocar `acessorioVisivel == x` por `pecasVisiveis == [x]` (e `nil` por `[]`); novo
    `cenaVesteSobreOLook`: look `[.oculos]` e roteiro com `.vestir(.coroa)` → `[.oculos, .coroa]`; look
    `[.gorroDeNatal, .oculos]` e `.vestir(.fone)` → `[.oculos, .fone]`.
  - Diretor: helper `contexto(… pecas: [Acessorio] = [] …)`; novos `musicaERainhaNuncaComPecaNaCabeca` (com
    `[.gorroDeNatal, .oculos]` em 2000 escolhas, nunca `musica` nem `rainha`) e `voltinhaSoComTodasAsVistas` (com
    `[.coroa, .oculos]` aparece; com `[.oculos, .cachecol]` nunca).
- [x] **Passo 2: ver falhar** — `swift test --filter "HumorComRoteiroTests|DiretorDaRaposinhaTests"`.
- [x] **Passo 3: implementar.** Em `RaposinhaView`, o mínimo para compilar: `humor.pecasVisiveis.first` onde hoje lê
  `acessorioVisivel` e `pecas:` no `ContextoDoDiretor` (a Tarefa 5 completa a tela).
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: humor e diretor da raposinha com várias peças (INA-F44)`

## Tarefa 5: a tela compõe o look e a prova força a data

**Risco:** não
**Depende de:** Tarefas 3 e 4
**Arquivos:**
- Criar: `Sources/Inari/Raposinha/CompositorDeLook.swift`
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`, `Sources/Inari/Raposinha/CorpoVivoView.swift`,
  `Sources/Inari/ModeloDoApp.swift`
- Teste: nenhum automatizado (alvo de app); prova na ilha.

**Interfaces:**
- `CompositorDeLook` (`@MainActor final class`): `func imagem(_ camadas: [CGImage], chave: String) -> CGImage?` —
  uma camada devolve ela mesma; várias desenha em ordem num `CGContext` do tamanho da primeira; guarda por `chave`.
- `RaposinhaView.acessoriosComArte: Set<Acessorio>` (estático): casos cujo `arquivo` existe em
  `Recursos/raposinha/kit/acessorios/`.
- `RaposinhaView.acessorioDaCena -> (imagem: CGImage, pecas: [Acessorio])?`: peças visíveis com arte na vista atual;
  se nenhuma tem, as da frente (escondidas pela âncora nula, como hoje). Chave = arquivos unidos por `+`.
- `mostrar` mede a âncora quando `pecasVisiveis` não está vazio; `mostrarVista` usa âncora neutra se alguma peça tem
  arte na vista.
- `CorpoVivoView.acessorio: (imagem: CGImage, pecas: [Acessorio])?`; `VistaDoCorpo.vestir(_:pecas:ancora:)`, puf
  quando o conjunto de peças muda.
- `ModeloDoApp`: `sortearLook` passa `RaposinhaView.acessoriosComArte`; com `INARI_DATA_DA_RAPOSINHA=AAAA-MM-DD`
  (fuso do `Calendar.current`), o `agora` do sorteio é esse dia com a hora real, o `ate` é recalculado a partir do
  instante real, e o look gravado é ignorado no início.
- [x] **Passo 1: implementar.**
- [x] **Passo 2: `swift build` e `swift test`** → 0 erros, suíte verde.
- [x] **Passo 3: commit** — `feat: ilha mostra o look de várias peças e aceita data forçada (INA-F44)`

## Tarefa 6: documentação (sessão que coordena)

**Risco:** não
**Depende de:** Tarefa 5
**Arquivos:** `docs/raposinha/biblia.md`, `docs/adr/2026-12-04-encaixes-e-datas-da-raposinha.md`
- [x] Bíblia: "Acessório do dia" vira "Look do dia" (encaixes, incompatíveis, segunda peça), seção "Calendário" com a
  tabela e "Acrescentar uma data"; "Acrescentar um acessório" ganha o encaixe.
- [x] ADR da decisão.

## Ondas

Onda 1: Tarefa 1 · Onda 2: Tarefas 2, 4 · Onda 3: Tarefa 3 · Onda 4: Tarefa 5 · Onda 5: Tarefa 6

## Critério de pronto

PR mergeado na `develop`, gate verde (`swift test` + `swift build` + `scripts/montar-app.sh`) e prova gravada no app
com `INARI_DATA_DA_RAPOSINHA` num dia de dezembro mostrando o gorro de Natal (e, numa das capturas, gorro + óculos).

## Andamento

Pré-voo: interfaces conferidas entre as tarefas; Tarefa 1 isolada na onda 1.
Tarefa 1: feita (onda 1, commit ed0e6e8, `swift test --filter GuardaRoupaTests` → 15 testes passaram; `swift build` ok)
Decisão: `ordenado` é estável (desempate pela posição original) — não muda nada para looks válidos — nenhum.
Tarefa 2: feita (onda 2, commit 11bfeb1, `swift test --filter CalendarioDeDatasTests` → 8 testes passaram)
Tarefa 4: feita (onda 2, commit 6419dd8, `swift test --filter "HumorComRoteiroTests|DiretorDaRaposinhaTests|DiretorComVariasPecasTests"` → 32 passaram)
Decisão: no teste do evento que interrompe o roteiro, look de óculos + fone da música dá `[.oculos, .fone]` (não `[.fone]`) — é a regra de vestir por cima — nenhum.
Tarefa 3: feita (onda 3, commit 7e79bc7, `swift test --filter GuardaRoupaTests` → 22 passaram)
Decisão: testes antigos de `sortear` passam a usar 15/3/2027 (dezembro agora é Natal e tiraria o gorro de dormir) — nenhum.
Tarefa 5: feita (onda 4, commit e486437, `swift build` ok; `swift test` → 803 passaram)
Decisão: a composição mora no `CacheDeImagens.composta` + `CompositorDeLook.compor` (função), não numa classe com cache próprio — o cache por nome já existia — nenhum.
Tarefa 6: feita (bíblia, ADR, P7)
